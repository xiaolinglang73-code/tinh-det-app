part of '../formula_screen.dart';

extension _CoreYarnFormulaBuilder on FormulaScreenState {
  static const List<String> _coreQuickCounts = [
    '10',
    '12',
    '16',
    '20',
    '30',
    '32',
    '40',
  ];
  static const List<String> _coreQuickDeniers = ['20', '40', '70'];
  static const List<String> _coreQuickDrafts = [
    '2.0',
    '2.5',
    '2.7',
    '3.0',
    '3.27',
    '3.5',
  ];

  void _setCoreFieldText(TextEditingController ctrl, String val) {
    ctrl.text = val;
    ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: val.length),
    );
  }

  Widget _buildCoreYarnFactorCard(ThemeData theme, ColorScheme colorScheme) {
    final coreGradient = AppTheme.formulaGradientById(
      FormulaDefinition.coreYarnFactorId,
    );
    final rawAccent = coreGradient.colors.first;
    final accent = theme.brightness == Brightness.dark
        ? Color.lerp(rawAccent, Colors.white, 0.35)!
        : rawAccent;
    final res = _coreResult;

    return LiquidGlassSurface(
      borderRadius: 24,
      tintColor: rawAccent,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _FormulaHeaderIcon(
                  icon: Icons.donut_large_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính hiệu số sợi lõi',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hiệu số BQ • Hồi ẩm BQ • TT trọng lượng khô TN',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Chỉ số sợi
            TextField(
              key: const ValueKey('core_count_field'),
              controller: _coreCountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: 'Chỉ số sợi (vd: 12)',
                hintText: 'Ví dụ: 12',
                prefixIcon: const Icon(Icons.tag_rounded, size: 19),
                suffixIcon: _coreCountController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _coreCountController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _coreQuickCounts.map((c) {
                return QuickValuePill(
                  label: c,
                  selected: _coreCountController.text.trim() == c,
                  activeGradient: coreGradient,
                  onTap: () => _setCoreFieldText(_coreCountController, c),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // 2. Trọng lượng lõi (D)
            TextField(
              key: const ValueKey('core_denier_field'),
              controller: _coreDenierController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: 'Trọng lượng lõi D (vd: 40 hoặc 70)',
                hintText: 'Ví dụ: 40',
                prefixIcon: const Icon(Icons.layers_outlined, size: 19),
                suffixIcon: _coreDenierController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _coreDenierController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _coreQuickDeniers.map((d) {
                return QuickValuePill(
                  label: '${d}D',
                  selected: _coreDenierController.text.trim() == d,
                  activeGradient: coreGradient,
                  onTap: () => _setCoreFieldText(_coreDenierController, d),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // 3. Bội số lõi + Nút mở Bảng tra 40D/70D (Sheet2)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Bội số lõi (kéo giãn):',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                LiquidGlassPressable(
                  onTap: _openCoreDraftLookupSheet,
                  child: Container(
                    key: const ValueKey('core_draft_table_button'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.table_view_rounded,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Bảng 40D / 70D',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('core_draft_field'),
              controller: _coreDraftController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: 'Bội số lõi (vd: 2.5)',
                hintText: 'Ví dụ: 2.5',
                errorText: _coreErrorText,
                prefixIcon: const Icon(Icons.linear_scale_rounded, size: 19),
                suffixIcon: _coreDraftController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _coreDraftController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _coreQuickDrafts.map((r) {
                return QuickValuePill(
                  label: r,
                  selected: _coreDraftController.text.trim() == r,
                  activeGradient: coreGradient,
                  onTap: () => _setCoreFieldText(_coreDraftController, r),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),

            // Khu vực hiển thị kết quả tổng hợp
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: res != null,
              ),
              child: res == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.donut_large_rounded,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập đủ Chỉ số sợi, Trọng lượng lõi (D) và Bội số lõi để tính',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'HIỆU SỐ BÌNH QUÂN',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    res.formattedAverageFactor,
                                    style:
                                        theme.textTheme.displaySmall?.copyWith(
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 30,
                                    ),
                                  ),
                                  Text(
                                    '${res.formattedCoreFactor} + ${res.formattedFiberFactor}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 54,
                              margin: const EdgeInsets.symmetric(horizontal: 10),
                              color: colorScheme.outlineVariant,
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TT TRỌNG LƯỢNG KHÔ TN',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    res.formattedStandardDryWeight,
                                    style:
                                        theme.textTheme.displaySmall?.copyWith(
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 30,
                                    ),
                                  ),
                                  Text(
                                    '÷ hệ số ${res.formattedMoistureDivisor}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hiệu số lõi (D÷9÷BS)',
                                value: res.formattedCoreFactor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hiệu số sợi (583.1÷CS)',
                                value: res.formattedFiberFactor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Tỉ lệ sợi lõi',
                                value:
                                    '${res.formattedCoreRatio} (${res.formattedCorePercent}%)',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Tỉ lệ sợi bông',
                                value:
                                    '${res.formattedCottonRatio} (${res.formattedCottonPercent}%)',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hồi ẩm lõi (×1.3%)',
                                value: res.formattedCoreMoisture,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hồi ẩm bông (×8.5%)',
                                value: res.formattedCottonMoisture,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hồi ẩm bình quân',
                                value: '${res.formattedAverageMoisture}%',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CoreStatBox(
                                label: 'Hệ số chia (HÂ÷10+10)',
                                value: res.formattedMoistureDivisor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () => _copyText(
                            'HS BQ: ${res.formattedAverageFactor} | TT TL khô TN: ${res.formattedStandardDryWeight} | Hồi ẩm BQ: ${res.formattedAverageMoisture}%',
                          ),
                          onSave: _saveCoreYarnHistory,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoreStatBox extends StatelessWidget {
  final String label;
  final String value;

  const _CoreStatBox({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return _CvbMiniStat(label: label, value: value);
  }
}

/// Modal tra nhanh Bội số lõi từ bảng 40D & 70D (theo Sheet2 Excel).
class _CoreDraftLookupModal extends StatefulWidget {
  final int initialDenier;

  const _CoreDraftLookupModal({this.initialDenier = 40});

  @override
  State<_CoreDraftLookupModal> createState() => _CoreDraftLookupModalState();
}

class _CoreDraftLookupModalState extends State<_CoreDraftLookupModal> {
  late int _denier;
  late final TextEditingController _searchCtrl;
  late List<CoreDraftTableRow> _rows;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _denier = widget.initialDenier == 70 ? 70 : 40;
    _searchCtrl = TextEditingController();
    _rows = FormulaCalculator.buildCoreDraftRows(denier: _denier);
    _searchCtrl.addListener(() {
      setState(() {
        _query = _searchCtrl.text.trim().replaceAll(',', '.');
      });
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _switchDenier(int nextDenier) {
    if (_denier == nextDenier) return;
    setState(() {
      _denier = nextDenier;
      _rows = FormulaCalculator.buildCoreDraftRows(denier: _denier);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final coreGrad = AppTheme.formulaGradientById(
      FormulaDefinition.coreYarnFactorId,
    );
    final accent = coreGrad.colors.first;
    final filtered = _query.isEmpty
        ? _rows
        : _rows.where((r) {
            return r.formattedReading.contains(_query) ||
                r.formattedDividedByThree.contains(_query) ||
                r.formattedDraftRatio.contains(_query);
          }).toList();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      child: LiquidGlassSheetFrame(
        borderRadius: 26,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(100),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    gradient: coreGrad,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.table_view_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bảng tra Bội số lõi (40D & 70D)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Chạm vào 1 dòng để điền thẳng vào công thức',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            IosSegmentedSwitch<int>(
              options: const [
                IosSegmentOption(value: 40, label: 'Lõi 40D (Hệ số 12)'),
                IosSegmentOption(value: 70, label: 'Lõi 70D (Hệ số 21)'),
              ],
              selectedValue: _denier,
              activeGradient: coreGrad,
              onChanged: _switchDenier,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Lọc theo thông số đo hoặc bội số (vd: 14.4 hoặc 2.50)...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () => _searchCtrl.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.14)
                      : theme.colorScheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Container(
                color: isDark
                    ? AppTheme.spec.darkTintSurface
                    : AppTheme.spec.lightTintSurface,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _denier == 40 ? 'Đo E (11–18.3)' : 'Đo L (18–25.3)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Chia 3 (÷3)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Bội số lõi',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Không có dòng khớp "$_query"',
                        style: theme.textTheme.bodySmall,
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 0.6,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      itemBuilder: (context, index) {
                        final row = filtered[index];
                        return InkWell(
                          onTap: () => Navigator.of(context).pop(row),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    row.formattedReading,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    row.formattedDividedByThree,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    row.formattedDraftRatio,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
