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

/// Bố cục một màn hình máy khi xem ngang: hàng > cột > các khung xếp chồng.
class MachineLayout {
  final String name;
  final List<List<List<MachinePanel>>> rows;

  const MachineLayout(this.name, this.rows);
}

/// Các khung thông số của một công nghệ, tên gọi và thứ tự theo màn hình máy:
/// - USTER: Giới hạn cắt lọc > Tổng quan > Trang 1.
/// - Loepfe: Nhóm mẫu > Tổng quan, và Cài đặt cắt lọc của đời Zenit.
class MachinePanels {
  /// Các khung ở trang tổng quan, xếp từng cặp trái - phải.
  final List<MachinePanel> overview;
  final List<MachinePanel> others;

  /// Rỗng khi không biết màn hình máy của bảng này.
  final List<MachineLayout> layouts;

  const MachinePanels({
    required this.overview,
    required this.others,
    this.layouts = const [],
  });

  Iterable<MachinePanel> get all => overview.followedBy(others);

  /// Mọi dòng theo khóa (khung, tên dòng).
  Map<(String, String), MachineRow> get rows => {
        for (final p in all)
          for (final r in p.rows) (p.title, r.label): r,
      };

  factory MachinePanels.of(ClearerSheet sheet, ClearerTech tech) {
    final groups = {
      for (final g in sheet.groupsOf(tech))
        g.group: {for (final (name, values) in g.rows) name: values},
    };
    if (sheet.columns.any((c) => c.group == 'NSL')) return _uster(groups);
    if (sheet.columns.any((c) => c.group == 'Cài đặt kênh')) {
      return _loepfe(groups, tech.count);
    }
    return MachinePanels(
      overview: const [],
      others: [for (final e in groups.entries) _generic(e.key, e.value)],
    );
  }

  static MachinePanels _uster(Map<String, Map<String, List<String>>> groups) {
    Map<String, List<String>> take(String name) => groups.remove(name) ?? {};
    final thin = take('T');
    final pf = take('PF - lỗi chu kỳ');
    final splice = take('Mối nối (J)');
    final veg = take('VEG');
    final jm = splice['JM'];
    // Ô CY có thể kèm dòng MC / OC, máy chỉ hiện số phần trăm ở trang này.
    final cy = [
      for (final v in thin.remove('CY') ?? const <String>[]) ...v.split('\n'),
    ];
    final cyValue = cy.where((v) => double.tryParse(v) != null).firstOrNull;
    final cyRest = [
      for (final v in cy)
        if (v != cyValue) v
    ];

    String splitAdjust(String v) => _isPercent(v) ? 'đóng $v' : v;

    final nslPanel =
        MachinePanel('Điểm dày NSL', _limits(take('NSL'), 'NSL', max: 8));
    final thinPanel =
        MachinePanel('T - Điểm mỏng', _limits(thin, 'T', max: 5, sign: '-'));
    final pfPanel = MachinePanel('PF/CY', [
      if (pf['Độ nhạy'] case final v?)
        MachineRow('PF Độ nhạy', [_percent(v.first)]),
      if (pf['Số chu kỳ'] case final v?)
        MachineRow('PF Số lỗi của chu kỳ', [v.first]),
      if (cyValue != null)
        MachineRow('CY', ['${double.parse(cyValue).toStringAsFixed(1)}%']),
    ]);
    final countPanel = MachinePanel('C/CC', _countRows(take('C'), take('CC')));
    final jpPanel = MachinePanel('Mối nối Jp', [
      if (splice['JP'] case final v?)
        MachineRow('Điều chỉnh Jp theo NSL', [splitAdjust(v.first)]),
    ]);
    final fdPanel = MachinePanel(
      'Xơ ngoại lai FD',
      _limits(take('FD'), 'FD', max: 5, decimals: 1),
    );
    final vegPanel = MachinePanel('VEG', [
      if (veg['VEG'] case final v?)
        MachineRow('Phương thức', [v.first.toLowerCase()]),
    ]);
    final ppPanel =
        MachinePanel('PP', _limits(take('PP'), 'PP', max: 4, decimals: 1));

    return MachinePanels(
      overview: [
        nslPanel, thinPanel, //
        pfPanel, countPanel,
        jpPanel, fdPanel,
        vegPanel, ppPanel,
      ],
      others: [
        if (jm != null)
          MachinePanel('Mối nối Jm', [
            MachineRow('Điều chỉnh Jm theo T', [splitAdjust(jm.first)]),
          ]),
        if (cyRest.isNotEmpty)
          MachinePanel('CY', [
            MachineRow('Báo động', [cyRest.join('\n')]),
          ]),
        for (final e in groups.entries) _generic(e.key, e.value),
      ],
      layouts: [
        MachineLayout('USTER', [
          [
            [nslPanel],
            [thinPanel],
            [pfPanel],
            [countPanel],
          ],
          [
            [jpPanel],
            [fdPanel],
            [vegPanel],
            [ppPanel],
          ],
        ]),
      ],
    );
  }

  static MachinePanels _loepfe(
    Map<String, Map<String, List<String>>> groups,
    String count,
  ) {
    Map<String, List<String>> take(String name) => groups.remove(name) ?? {};

    MachineRow? row(
      String label,
      Map<String, List<String>> from,
      String key, {
      String unit = '',
      int decimals = 0,
    }) {
      final value = from[key];
      return value == null
          ? null
          : MachineRow(label, [_padded(value.first, unit, decimals)]);
    }

    List<MachineRow> keep(List<MachineRow?> rows) => [...rows.nonNulls];

    List<MachineRow?> channel(Map<String, List<String>> v) => [
          row('N', v, 'N', decimals: 1),
          row('DS', v, 'DS', decimals: 2),
          row('LS', v, 'LS', unit: ' cm', decimals: 1),
          row('DL', v, 'DL', decimals: 2),
          row('LL', v, 'LL', unit: ' cm'),
          row('− D', v, 'D'),
          row('− L', v, 'L', unit: ' cm'),
        ];
    MachinePanel deviation(String title, Map<String, List<String>> v) =>
        MachinePanel(
            title,
            keep([
              row('+ Sai lệch', v, 'Đường kính +'),
              row('− Sai lệch', v, 'Đường kính −'),
              row('Chiều dài kiểm tra', v, 'Chiều dài', unit: ' m'),
            ]));
    MachinePanel limits(String title, Map<String, List<String>> v, String k) =>
        MachinePanel(
            title,
            keep([
              row('+ Giới hạn', v, 'Giới hạn +'),
              row('− Giới hạn', v, 'Giới hạn −'),
              row('Chiều dài kiểm tra', v, k, unit: ' m'),
            ]));
    MachinePanel period(
      String title,
      Map<String, List<String>> v, {
      int lengthDecimals = 0,
    }) =>
        MachinePanel(
            title,
            keep([
              row('Đường kính', v, 'Đường kính', decimals: 2),
              row(
                'Chiều dài',
                v,
                'Chiều dài',
                unit: ' cm',
                decimals: lengthDecimals,
              ),
            ]));
    MachineRow? watch(String label, Map<String, List<String>> v) {
      final length = v['Chiều dài theo dõi'];
      final faults = v['Số lỗi'];
      if (length == null && faults == null) return null;
      return MachineRow(label, [
        length == null ? '' : _padded(length.first, ' m', 0),
        faults == null ? '' : '${faults.first} lỗi',
      ]);
    }

    final splice = take('Mối nối');
    final shortPeriod = take('Cụm lỗi ngắn');
    final longPeriod = take('Cụm lỗi dài');
    final thinPeriod = take('Cụm lỗi mảnh');
    final classes = take('Phân cấp');

    final channelPanel =
        MachinePanel('Kênh D', keep(channel(take('Cài đặt kênh'))));
    final splicePanel = MachinePanel(
        'Mối nối kênh',
        keep([
          ...channel(splice),
          row('Sợi chập đôi', splice, 'Cắt sợi trên', decimals: 2),
        ]));
    final countPanel = deviation('Sai chỉ số', take('Sai chỉ số'));
    final shortCountPanel =
        deviation('Sai chỉ số ngắn', take('Sai chỉ số ngắn'));
    final sfiPanel = limits('SFI/D', take('SFI/D'), 'Tham chiếu');
    final vcvPanel = limits('VCV', take('VCV'), 'Chiều dài');
    final shortPanel = period(
      'Lỗi chu kỳ dày ngắn',
      shortPeriod,
      lengthDecimals: 1,
    );
    final longPanel = period('Lỗi chu kỳ dày dài', longPeriod);
    final thinPanel = period('Lỗi chu kỳ mỏng', thinPeriod);
    final yarnPanel = MachinePanel('Chỉ số sợi', [
      if (count.isNotEmpty) MachineRow('Chỉ số', [_padded(count, ' Ne', 0)]),
    ]);

    return MachinePanels(
      overview: [
        channelPanel, splicePanel, //
        countPanel, shortCountPanel,
        sfiPanel, vcvPanel,
        shortPanel, longPanel,
        thinPanel, yarnPanel,
      ],
      others: [
        if (classes.isNotEmpty)
          MachinePanel(
              'Cài đặt lớp',
              keep([
                row('Lớp D', classes, 'Phân cấp kênh'),
                row('Lớp mối nối', classes, 'Phân cấp mối nối'),
                row('Xơ màu F', classes, 'Phân cấp xơ ngoại lai'),
              ])),
        if (keep([
          watch('Dày ngắn', shortPeriod),
          watch('Dày dài', longPeriod),
          watch('Mỏng', thinPeriod),
        ])
            case final rows when rows.isNotEmpty)
          MachinePanel('Lỗi chu kỳ: theo dõi và số lỗi', rows),
        for (final e in groups.entries) _generic(e.key, e.value),
      ],
      layouts: [
        MachineLayout('Tổng quan', [
          [
            [channelPanel],
            [splicePanel],
            [countPanel, shortCountPanel, yarnPanel],
            [sfiPanel, vcvPanel],
            [shortPanel, longPanel, thinPanel],
          ],
        ]),
        MachineLayout('Zenit', [
          [
            [channelPanel],
            [countPanel, shortCountPanel, yarnPanel],
            [shortPanel, longPanel, thinPanel],
            [sfiPanel, vcvPanel],
            [splicePanel],
          ],
        ]),
      ],
    );
  }

  /// Viết số như máy: thêm số 0 cho đủ chữ số lẻ và đơn vị, không bỏ số lẻ có
  /// thật. Dấu âm đã nằm ở tên dòng nên bỏ khỏi giá trị phần trăm.
  static String _padded(String raw, String unit, int decimals) {
    if (_isPercent(raw)) return raw.replaceFirst('-', '');
    // Chuỗi phân lớp như 0000122423565431 là mã, không phải con số.
    if (RegExp(r'^\d{6,}$|^0\d').hasMatch(raw)) return raw;
    final number = double.tryParse(raw);
    if (number == null) return raw;
    final dot = raw.indexOf('.');
    final own = dot < 0 ? 0 : raw.length - dot - 1;
    return '${number.toStringAsFixed(own > decimals ? own : decimals)}$unit';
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
}
