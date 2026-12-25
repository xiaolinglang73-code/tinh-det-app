part of '../formula_screen.dart';

extension _FormulaCardBuilders on FormulaScreenState {
  Widget _buildYarnFactorCard(ThemeData theme, ColorScheme colorScheme) {
    final isCountToFactor = _direction == YarnFactorDirection.countToFactor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          activeGradient: SectionStyle.of(context).gradient,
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                activeGradient: SectionStyle.of(context).gradient,
                onTap: () => _applyQuickCount(count),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 18),
        if (_yarnResult != null)
          _FormulaDetails(
            lines: [_yarnResult!.expression],
            onCopy: () => _copyText(_yarnResult!.formattedRounded),
            onSave: _saveYarnHistory,
          ),
      ],
    );
  }

  Widget _buildDryingMoistureCard(ThemeData theme, ColorScheme colorScheme) {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ô nhập Trước sấy
        TextField(
          controller: _beforeDryController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            labelText: 'Khối lượng trước sấy',
            hintText: 'Ví dụ: 108.5',
            prefixIcon: const Icon(Icons.scale_outlined),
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            labelText: 'Khối lượng sau sấy',
            hintText: 'Ví dụ: 100',
            prefixIcon: const Icon(Icons.local_fire_department_outlined),
            errorText: _moistureErrorText,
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
        if (_moistureResult != null)
          _FormulaDetails(
            lines: [
              'Lượng ẩm bay hơi: ${FormulaCalculator.formatClean(_moistureResult!.waterLoss, maxDecimals: 4)}',
              _moistureResult!.expression,
            ],
            onCopy: () => _copyText('${_moistureResult!.formattedPercent}%'),
            onSave: _saveMoistureHistory,
          ),
      ],
    );
  }

  Widget _buildStandardDryWeightCard(ThemeData theme, ColorScheme colorScheme) {
    final dryWeightGradient = SectionStyle.of(context).gradient;
    final isFromCount =
        _dryWeightMode == StandardDryWeightInputMode.fromYarnCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
              final isSelected = _dryWeightInputController.text.trim() == count;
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

        if (_dryWeightResult != null)
          _FormulaDetails(
            lines: [
              if (isFromCount)
                'Hiệu số sợi: ${_dryWeightResult!.yarnFactorUsed.toStringAsFixed(1)} (gốc: ${FormulaCalculator.formatClean(_dryWeightResult!.rawYarnFactor, maxDecimals: 4)})',
              _dryWeightResult!.expression,
              if (isFromCount &&
                  _dryWeightResult!.formattedUnroundedIntermediate !=
                      _dryWeightResult!.formattedThreeDecimals)
                'Nếu chia thẳng hiệu số gốc chưa làm tròn: ${_dryWeightResult!.formattedUnroundedIntermediate}',
            ],
            onCopy: () => _copyText(_dryWeightResult!.formattedThreeDecimals),
            onSave: _saveDryWeightHistory,
          ),
      ],
    );
  }
}
