import 'clearer_tech.dart';

/// Một dòng trong khung thông số, viết đúng kiểu màn hình máy.
class MachineRow {
  final String label;

  /// Các cột giá trị, ví dụ `['165%', '0.4cm']`.
  final List<String> cells;

  /// Dòng Excel để trống, máy hiện số 0.
  final bool isUnset;

  /// Chỉ có trong Excel, màn hình máy không hiện nên không cần so.
  final bool isInfo;

  const MachineRow(
    this.label,
    this.cells, {
    this.isUnset = false,
    this.isInfo = false,
  });

  bool get isLong => cells.any((c) => c.length > 11 || c.contains('\n'));

  double get weight => cells.length == 1 && label.length > 12 ? 1.4 : 1;

  String get text => cells.where((c) => c.isNotEmpty).join('  ');
}

/// Một khung thông số, như "NSL Thick Places" trên máy USTER.
class MachinePanel {
  final String title;
  final List<MachineRow> rows;

  const MachinePanel(this.title, this.rows);

  bool get isLong => rows.any((r) => r.isLong || r.label.length > 22);

  /// Chiều cao ước lượng (tính theo dòng) để xếp cột cho cân.
  double get weight =>
      1.4 + (rows.isEmpty ? 1 : rows.fold(0.0, (n, r) => n + r.weight));
}

/// Các khung thông số của một công nghệ. [overview] theo đúng thứ tự trái sang
/// phải, trên xuống dưới của màn hình USTER > Clearing limits > Overview > Page 1.
class MachinePanels {
  final List<MachinePanel> overview;
  final List<MachinePanel> others;

  const MachinePanels({required this.overview, required this.others});

  Iterable<MachinePanel> get all => overview.followedBy(others);

  /// Mọi dòng theo khóa (khung, tên dòng), dùng để so hai lần ban hành.
  Map<(String, String), MachineRow> get rows => {
        for (final p in all)
          for (final r in p.rows) (p.title, r.label): r,
      };

  factory MachinePanels.of(ClearerSheet sheet, ClearerTech tech) {
    final groups = {
      for (final g in sheet.groupsOf(tech))
        g.group: {for (final (name, values) in g.rows) name: values},
    };
    if (!sheet.columns.any((c) => c.group == 'NSL')) {
      return MachinePanels(
        overview: const [],
        others: [for (final e in groups.entries) _generic(e.key, e.value)],
      );
    }

    Map<String, List<String>> take(String name) => groups.remove(name) ?? {};
    final nsl = take('NSL');
    final thin = take('T');
    final pf = take('PF - lỗi chu kỳ');
    final c = take('C');
    final cc = take('CC');
    final splice = take('Mối nối (J)');
    final fd = take('FD');
    final veg = take('VEG');
    final pp = take('PP');
    final cy = thin.remove('CY');
    final jm = splice['JM'];

    return MachinePanels(
      overview: [
        MachinePanel(
          'NSL Thick Places',
          _limits(nsl, 'NSL', max: 8),
        ),
        MachinePanel(
          'T Thin Places',
          _limits(thin, 'T', max: 5, sign: '-'),
        ),
        MachinePanel(
          'PF',
          [
            if (pf['Độ nhạy'] case final v?)
              MachineRow('PF Sensitivity', [_percent(v.first)]),
            if (pf['Số chu kỳ'] case final v?)
              MachineRow('PF Number of periods', [v.first]),
          ],
        ),
        MachinePanel('C/CC', _countRows(c, cc)),
        MachinePanel(
          'Jp Splice',
          [
            if (splice['JP'] case final v?)
              MachineRow('Jp adjust to NSL', [
                _isPercent(v.first) ? 'close ${v.first}' : v.first,
              ]),
          ],
        ),
        MachinePanel(
          'FD Foreign Matter',
          _limits(fd, 'FD', max: 5, decimals: 1),
        ),
        MachinePanel(
          'VEG',
          [
            if (veg['VEG'] case final v?) MachineRow('Mode', [_mode(v.first)]),
          ],
        ),
        MachinePanel(
          'PP',
          _limits(pp, 'PP', max: 4, decimals: 1),
        ),
      ],
      others: [
        if (jm != null)
          MachinePanel(
            'Jm Splice',
            [
              MachineRow('Jm adjust to T', [
                _isPercent(jm.first) ? 'close ${jm.first}' : jm.first,
              ]),
            ],
          ),
        if (cy != null) _generic('CY', {'CY': cy}),
        for (final e in groups.entries) _generic(e.key, e.value),
      ],
    );
  }

  static MachinePanel _generic(String title, Map<String, List<String>> rows) =>
      MachinePanel(
        title,
        [
          for (final e in rows.entries)
            MachineRow(
              e.key == title ? 'Giá trị' : e.key,
              e.value.length > 2 || e.value.any((v) => v.contains('\n'))
                  ? [e.value.join('\n')]
                  : [...e.value],
            ),
        ],
      );

  /// Các ngưỡng đánh số (NSL1, NSL2...). Sau ngưỡng cuối, máy hiện thêm một dòng 0.
  static List<MachineRow> _limits(
    Map<String, List<String>> values,
    String prefix, {
    required int max,
    String sign = '',
    int decimals = 0,
  }) {
    final rows = <MachineRow>[];
    for (var i = 1; i <= max; i++) {
      final value = values['$prefix$i'];
      if (value == null) {
        final isLast = [for (var j = i; j <= max; j++) '$prefix$j']
            .every((n) => !values.containsKey(n));
        rows.add(
          MachineRow(
            '$prefix$i',
            ['${0.toStringAsFixed(decimals)}%', '0.0cm'],
            isUnset: true,
          ),
        );
        if (isLast) break;
        continue;
      }
      rows.add(
        MachineRow('$prefix$i', [
          _percent(value.first, sign: sign, decimals: decimals),
          if (value.length > 1) _length(value[1], 'cm') else '',
        ]),
      );
    }
    return rows;
  }

  static List<MachineRow> _countRows(
    Map<String, List<String>> c,
    Map<String, List<String>> cc,
  ) {
    String limit(List<String>? v, String sign) =>
        v == null ? '' : _percent(v.first, sign: sign, decimals: 1);
    String length(List<String>? v) =>
        v == null || v.length < 2 ? '' : _length(v[1], 'm');

    final cp = c['CP'];
    final cm = c['CM'];
    final lengths = {
      for (final n in ['1', '2'])
        n: {
          for (final k in ['CCP$n', 'CCM$n'])
            if (length(cc[k]).isNotEmpty) length(cc[k]),
        }.join('/'),
    };
    return [
      if (cp != null) MachineRow('Cp', [limit(cp, '+'), length(cp)]),
      if (cm != null)
        MachineRow('Cm', [
          limit(cm, '-'),
          // Máy chỉ ghi chiều dài một lần ở dòng Cp.
          length(cm) == length(cp) ? '' : length(cm),
        ]),
      if (cc.containsKey('CCP1') || cc.containsKey('CCP2'))
        MachineRow('CCp', [limit(cc['CCP1'], '+'), limit(cc['CCP2'], '+')]),
      if (cc.containsKey('CCM1') || cc.containsKey('CCM2'))
        MachineRow('CCm', [limit(cc['CCM1'], '-'), limit(cc['CCM2'], '-')]),
      if (lengths.values.any((l) => l.isNotEmpty))
        MachineRow(
          'CC dài',
          [lengths['1']!, lengths['2']!],
          isInfo: true,
        ),
    ];
  }

  static bool _isPercent(String v) => RegExp(r'^-?[\d.]+%$').hasMatch(v);

  static String _percent(String raw, {String sign = '', int decimals = 0}) {
    if (!_isPercent(raw)) return raw;
    final value = double.parse(raw.substring(0, raw.length - 1)).abs();
    // Không làm tròn mất số lẻ có thật trong Excel.
    final hasFraction = (value - value.roundToDouble()).abs() > 1e-9;
    final text = hasFraction && decimals == 0
        ? value.toStringAsFixed(1)
        : value.toStringAsFixed(decimals);
    return '$sign$text%';
  }

  static String _length(String raw, String unit) {
    final number = double.tryParse(raw.replaceFirst(RegExp(r'\s*c?m$'), ''));
    return number == null ? raw : '${number.toStringAsFixed(1)}$unit';
  }

  static String _mode(String raw) =>
      raw.toLowerCase() == 'trung bình' ? 'medium' : raw;
}
