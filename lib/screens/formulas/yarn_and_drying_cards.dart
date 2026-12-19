part of '../formula_screen.dart';

extension _FormulaCardBuilders on FormulaScreenState {
  Widget _buildYarnFactorCard(ThemeData theme, ColorScheme colorScheme) {
    final isCountToFactor = _direction == YarnFactorDirection.countToFactor;
    final rawAccent = AppTheme.formulaGradient.colors.first;
    final accent = theme.brightness == Brightness.dark
        ? Color.lerp(rawAccent, Colors.white, 0.35)!
        : rawAccent;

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
                  icon: Icons.calculate_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính hiệu số sợi',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '583.1 ÷ Chỉ số (làm tròn 1 số lẻ: ≥5 lên, <5 giữ)',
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

            IosSegmentedSwitch<YarnFactorDirection>(
              options: const [
                IosSegmentOption(
                  value: YarnFactorDirection.countToFactor,
                  label: 'Chỉ số → Hiệu số',
                ),
                IosSegmentOption(
                  value: YarnFactorDirection.factorToCount,
                  label: 'Hiệu số → Chỉ số',
                ),
              ],
              selectedValue: _direction,
              activeGradient: AppTheme.formulaGradient,
              onChanged: (value) {
                _updateUi(() {
                  _direction = value;
                });
                _recalculateYarnFactor();
              },
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _yarnInputController,
              focusNode: _yarnFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: isCountToFactor
                    ? 'Nhập chỉ số sợi (vd: 39.2 hoặc 40/2)'
                    : 'Nhập hiệu số sợi (vd: 14.9)',
                hintText: isCountToFactor ? 'Ví dụ: 39.2' : 'Ví dụ: 14.9',
                errorText: _yarnErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCountToFactor &&
                        _yarnInputController.text.isNotEmpty &&
                        !_yarnInputController.text.contains('/'))
                      TextButton(
                        onPressed: _insertSlashForPlyYarn,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(36, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          '/',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (_yarnInputController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        tooltip: 'Xóa',
                        onPressed: () => _yarnInputController.clear(),
                      ),
                  ],
                ),
              ),
            ),

            if (isCountToFactor) ...[
              const SizedBox(height: 12),
              Text(
                'Chọn nhanh chỉ số phổ biến:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: FormulaScreenState._quickCounts.map((count) {
                  final isSelected = _yarnInputController.text.trim() == count;
                  return QuickValuePill(
                    label: count,
                    selected: isSelected,
                    activeGradient: AppTheme.formulaGradient,
                    onTap: () => _applyQuickCount(count),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 18),

            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _yarnResult != null,
              ),
              child: _yarnResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.functions_rounded,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập số ở trên để tính tự động',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCountToFactor
                              ? 'HIỆU SỐ SỢI'
                              : 'CHỈ SỐ SỢI TƯƠNG ĐƯƠNG',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              _yarnResult!.formattedRounded,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(gốc: ${FormulaCalculator.formatClean(_yarnResult!.value, maxDecimals: 4)})',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _yarnResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () =>
                              _copyText(_yarnResult!.formattedRounded),
                          onSave: _saveYarnHistory,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDryingMoistureCard(ThemeData theme, ColorScheme colorScheme) {
    final moistureGradient = AppTheme.moistureGradient;
    final rawAccent = moistureGradient.colors.first;
    final accent = theme.brightness == Brightness.dark
        ? Color.lerp(rawAccent, Colors.white, 0.35)!
        : rawAccent;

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
                  icon: Icons.water_drop_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính độ ẩm sấy',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '(Trước sấy − Sau sấy) ÷ Sau sấy × 100',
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

            // Ô nhập Trước sấy
            TextField(
              controller: _beforeDryController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Khối lượng trước sấy',
                hintText: 'Ví dụ: 108.5',
                prefixIcon: const Icon(Icons.scale_outlined),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: _beforeDryController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _beforeDryController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            // Ô nhập Sau sấy
            TextField(
              controller: _afterDryController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Khối lượng sau sấy',
                hintText: 'Ví dụ: 100',
                prefixIcon: const Icon(Icons.local_fire_department_outlined),
                errorText: _moistureErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: _afterDryController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _afterDryController.clear(),
                      )
                    : null,
              ),
            ),

            if (_beforeDryController.text.isNotEmpty ||
                _afterDryController.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    _beforeDryController.clear();
                    _afterDryController.clear();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Nhập lại'),
                ),
              ),
            ] else
              const SizedBox(height: 18),

            // Kết quả độ ẩm sấy
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _moistureResult != null,
              ),
              child: _moistureResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.water_drop_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập khối lượng trước sấy và sau sấy để tính % độ ẩm',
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
                        Text(
                          'ĐỘ ẨM SẤY (%)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              '${_moistureResult!.formattedPercent}%',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(làm tròn 1 số lẻ: ${_moistureResult!.formattedOneDecimal}%)',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Lượng ẩm bay hơi: ${FormulaCalculator.formatClean(_moistureResult!.waterLoss, maxDecimals: 4)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _moistureResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () => _copyText(
                            '${_moistureResult!.formattedPercent}%',
                          ),
                          onSave: _saveMoistureHistory,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStandardDryWeightCard(ThemeData theme, ColorScheme colorScheme) {
    final dryWeightGradient = AppTheme.dryWeightGradient;
    final rawAccent = dryWeightGradient.colors.first;
    final accent = theme.brightness == Brightness.dark
        ? Color.lerp(rawAccent, Colors.white, 0.35)!
        : rawAccent;
    final isFromCount =
        _dryWeightMode == StandardDryWeightInputMode.fromYarnCount;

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
                  icon: Icons.balance_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trọng lượng khô tiêu chuẩn',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '(583.1 ÷ Chỉ số) ÷ 10.85 = Hiệu số sợi ÷ 10.85 (làm tròn 3 số lẻ)',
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

            // Chọn nhập từ Chỉ số hay trực tiếp Hiệu số sợi
            IosSegmentedSwitch<StandardDryWeightInputMode>(
              options: const [
                IosSegmentOption(
                  value: StandardDryWeightInputMode.fromYarnCount,
                  label: 'Từ Chỉ số',
                ),
                IosSegmentOption(
                  value: StandardDryWeightInputMode.fromYarnFactor,
                  label: 'Từ Hiệu số sợi',
                ),
              ],
              selectedValue: _dryWeightMode,
              activeGradient: dryWeightGradient,
              onChanged: (value) {
                _updateUi(() {
                  _dryWeightMode = value;
                });
                _recalculateDryWeight();
              },
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _dryWeightInputController,
              focusNode: _dryWeightFocusNode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: isFromCount
                    ? 'Nhập chỉ số sợi (vd: 39.2 hoặc 40/2)'
                    : 'Nhập hiệu số sợi (vd: 14.9)',
                hintText: isFromCount ? 'Ví dụ: 39.2' : 'Ví dụ: 14.9',
                errorText: _dryWeightErrorText,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isFromCount &&
                        _dryWeightInputController.text.isNotEmpty &&
                        !_dryWeightInputController.text.contains('/'))
                      TextButton(
                        onPressed: _insertSlashForDryWeightPly,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(36, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          '/',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (_dryWeightInputController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        tooltip: 'Xóa',
                        onPressed: () => _dryWeightInputController.clear(),
                      ),
                  ],
                ),
              ),
            ),

            if (isFromCount) ...[
              const SizedBox(height: 12),
              Text(
                'Chọn nhanh chỉ số phổ biến:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: FormulaScreenState._quickCounts.map((count) {
                  final isSelected =
                      _dryWeightInputController.text.trim() == count;
                  return QuickValuePill(
                    label: count,
                    selected: isSelected,
                    activeGradient: dryWeightGradient,
                    onTap: () {
                      _dryWeightInputController.text = count;
                      _dryWeightInputController.selection =
                          TextSelection.fromPosition(
                        TextPosition(offset: count.length),
                      );
                      _recalculateDryWeight();
                    },
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 18),

            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _dryWeightResult != null,
              ),
              child: _dryWeightResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.balance_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isFromCount
                              ? 'Nhập chỉ số sợi để tính trọng lượng khô tiêu chuẩn'
                              : 'Nhập hiệu số sợi để tính trọng lượng khô tiêu chuẩn',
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
                        Text(
                          'TRỌNG LƯỢNG KHÔ TIÊU CHUẨN',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 10,
                          children: [
                            Text(
                              _dryWeightResult!.formattedThreeDecimals,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(gốc: ${FormulaCalculator.formatClean(_dryWeightResult!.rawDryWeight, maxDecimals: 5)})',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (isFromCount) ...[
                          Text(
                            'Hiệu số sợi: ${_dryWeightResult!.yarnFactorUsed.toStringAsFixed(1)} (gốc: ${FormulaCalculator.formatClean(_dryWeightResult!.rawYarnFactor, maxDecimals: 4)})',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          _dryWeightResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (isFromCount &&
                            _dryWeightResult!.formattedUnroundedIntermediate !=
                                _dryWeightResult!.formattedThreeDecimals) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Nếu chia thẳng hiệu số gốc chưa làm tròn: ${_dryWeightResult!.formattedUnroundedIntermediate}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () => _copyText(
                            _dryWeightResult!.formattedThreeDecimals,
                          ),
                          onSave: _saveDryWeightHistory,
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
