part of '../formula_screen.dart';

extension _FormulaMechanicalCardBuilders on FormulaScreenState {
  Widget _buildCvbCard(ThemeData theme, ColorScheme colorScheme) {
    final cvbGradient = AppTheme.cvbGradient;
    final rawAccent = cvbGradient.colors.first;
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
                  icon: Icons.analytics_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính CVb (%) — 10 mẫu',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'CVb = (Độ lệch chuẩn S ÷ Trung bình) × 100',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Chọn chuẩn chia n-1 (mẫu KCS) hay chia n (tổng thể)
            IosSegmentedSwitch<CvbStdDevMode>(
              options: const [
                IosSegmentOption(
                  value: CvbStdDevMode.sample,
                  label: 'Chuẩn KCS (n - 1)',
                ),
                IosSegmentOption(
                  value: CvbStdDevMode.population,
                  label: 'Tổng thể (n)',
                ),
              ],
              selectedValue: _cvbMode,
              activeGradient: cvbGradient,
              onChanged: (value) {
                _updateUi(() {
                  _cvbMode = value;
                });
                _recalculateCvb();
              },
            ),
            const SizedBox(height: 14),

            // Thanh trạng thái số ô đã nhập + nút xóa nhanh 10 ô
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cvbGradient.colors.first.withAlpha(34),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Đã nhập: $_cvbFilledCount / 10 mẫu',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.pinkAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (_cvbFilledCount > 0 || _cvbErrorText != null)
                  TextButton.icon(
                    onPressed: _clearAllCvbInputs,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Xóa 10 ô'),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Lưới 10 ô nhập liệu (5 hàng x 2 cột)
            for (var row = 0; row < 5; row++) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildCvbSampleField(row * 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildCvbSampleField(row * 2 + 1),
                  ),
                ],
              ),
              if (row < 4) const SizedBox(height: 10),
            ],

            if (_cvbErrorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _cvbErrorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Khung kết quả CVb (%)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _cvbResult != null,
              ),
              child: _cvbResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.analytics_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập tối thiểu 2 ô (chuẩn là đủ 10 ô) để tự động tính CVb (%)',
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
                              child: Text(
                                'HỆ SỐ BIẾN THIÊN CVb (%)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: rawAccent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${_cvbResult!.count} mẫu',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_cvbResult!.formattedCvb}%',
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Trung bình',
                                value: _cvbResult!.formattedMean,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Độ lệch (S)',
                                value: _cvbResult!.formattedStdDev,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Lớn nhất (Max)',
                                value: FormulaCalculator.formatClean(
                                  _cvbResult!.maxValue,
                                  maxDecimals: 4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'Nhỏ nhất (Min)',
                                value: FormulaCalculator.formatClean(
                                  _cvbResult!.minValue,
                                  maxDecimals: 4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _cvbResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () => _copyText(
                            'CVb=${_cvbResult!.formattedCvb}% | TB=${_cvbResult!.formattedMean} | S=${_cvbResult!.formattedStdDev}',
                          ),
                          onSave: _saveCvbHistory,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCvbSampleField(int index) {
    final controller = _cvbControllers[index];
    return TextField(
      key: ValueKey('cvb_sample_$index'),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: index < 9 ? TextInputAction.next : TextInputAction.done,
      style: const TextStyle(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: 'Mẫu ${index + 1}',
        isDense: true,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _buildFlatPulleyCard(ThemeData theme, ColorScheme colorScheme) {
    final pulleyGradient = AppTheme.pulleyGradient;
    final rawAccent = pulleyGradient.colors.first;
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
                  icon: Icons.settings_suggest_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính Curoa dẹt',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tốc độ ÷ 3.15 ÷ (25 hoặc 27) ÷ Xoắn',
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

            // Chọn hệ số chia 25 hoặc 27
            IosSegmentedSwitch<FlatPulleyFactor>(
              options: const [
                IosSegmentOption(
                  value: FlatPulleyFactor.factor25,
                  label: 'Hệ số 25 (÷ 25)',
                ),
                IosSegmentOption(
                  value: FlatPulleyFactor.factor27,
                  label: 'Hệ số 27 (÷ 27)',
                ),
              ],
              selectedValue: _pulleyFactor,
              activeGradient: pulleyGradient,
              onChanged: (value) {
                _updateUi(() {
                  _pulleyFactor = value;
                });
                _recalculatePulley();
              },
            ),
            const SizedBox(height: 16),

            // Ô nhập Tốc độ
            TextField(
              controller: _pulleySpeedController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Nhập Tốc độ',
                hintText: 'Ví dụ: 15000',
                prefixIcon: const Icon(Icons.speed_rounded),
                suffixIcon: _pulleySpeedController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _pulleySpeedController.clear(),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            // Ô nhập Xoắn
            TextField(
              controller: _pulleyTwistController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Nhập Xoắn',
                hintText: 'Ví dụ: 24.5',
                prefixIcon: const Icon(Icons.rotate_right_rounded),
                errorText: _pulleyErrorText,
                suffixIcon: _pulleyTwistController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _pulleyTwistController.clear(),
                      )
                    : null,
              ),
            ),

            if (_pulleySpeedController.text.isNotEmpty ||
                _pulleyTwistController.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    _pulleySpeedController.clear();
                    _pulleyTwistController.clear();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Nhập lại'),
                ),
              ),
            ] else
              const SizedBox(height: 18),

            // Khung kết quả Colua dẹt
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _pulleyResult != null,
              ),
              child: _pulleyResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.settings_suggest_outlined,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập Tốc độ và Xoắn để tính Curoa dẹt (đang chọn ÷ ${_pulleyFactor.divisor})',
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
                          'CUROA DẸT (HỆ SỐ ${_pulleyResult!.factor.divisor})',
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
                              _pulleyResult!.formattedMain,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(gốc: ${FormulaCalculator.formatClean(_pulleyResult!.rawValue, maxDecimals: 4)})',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _PrecisionPillTag(
                              text:
                                  '1 số lẻ: ${_pulleyResult!.formattedOneDecimal}',
                            ),
                            _PrecisionPillTag(
                              text:
                                  'Số nguyên: ${_pulleyResult!.roundedInteger}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _pulleyResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () =>
                              _copyText(_pulleyResult!.formattedMain),
                          onSave: _savePulleyHistory,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightDeviationCard(ThemeData theme, ColorScheme colorScheme) {
    final devGradient = AppTheme.deviationGradient;
    final rawAccent = devGradient.colors.first;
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
                  icon: Icons.compare_arrows_rounded,
                  accent: rawAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trọng lượng chênh lệch (%)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '((Quay $_devSpindleCount cọc 100m ÷ $_devSpindleCount ÷ 1.064) − TL khô chuẩn) ÷ TL khô chuẩn × 100',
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

            // Ô 1: Chỉ số sợi
            TextField(
              controller: _devCountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Nhập Chỉ số sợi (vd: 39.2 hoặc 30)',
                hintText: 'Ví dụ: 39.2',
                prefixIcon: const Icon(Icons.tag_rounded),
                suffixIcon: _devCountController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _devCountController.clear(),
                      )
                    : null,
              ),
            ),

            // Phím chọn nhanh chỉ số sợi
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: FormulaScreenState._quickCounts.map((count) {
                final selected = _devCountController.text.trim() == count;
                return QuickValuePill(
                  label: count,
                  selected: selected,
                  activeGradient: devGradient,
                  onTap: () {
                    _devCountController.text = count;
                    _devCountController.selection = TextSelection.fromPosition(
                      TextPosition(offset: count.length),
                    );
                    _recalculateWeightDeviation();
                  },
                );
              }).toList(),
            ),

            // Dải xem nhanh Hiệu số sợi & TL khô tiêu chuẩn ngay khi nhập Chỉ số
            if (_devPreviewStd != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(196, 109, 126, 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Hiệu số sợi: ${_devPreviewStd!.yarnFactorUsed.toStringAsFixed(1)}   •   TL khô chuẩn: ${_devPreviewStd!.formattedThreeDecimals}',
                  style: const TextStyle(
                    color: Color(0xFFB3586A),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Chọn số cọc quay mẫu 100m (từ 1 đến tối đa 8 cọc)
            Text(
              'Chọn số cọc quay 100m (tối đa 8 cọc):',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: List.generate(kMaxSpindlesCount, (idx) {
                final count = idx + 1;
                final selected = _devSpindleCount == count;
                return QuickValuePill(
                  key: ValueKey('spindle_pill_$count'),
                  label: '$count cọc',
                  selected: selected,
                  activeGradient: devGradient,
                  onTap: () {
                    _updateUi(() {
                      _devSpindleCount = count;
                    });
                    _recalculateWeightDeviation();
                  },
                );
              }),
            ),
            const SizedBox(height: 14),

            // Ô 2: Trọng lượng quay N cọc 100m
            TextField(
              controller: _devSixSpindlesController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Trọng lượng quay $_devSpindleCount cọc 100m',
                hintText: 'Ví dụ: 8.85',
                prefixIcon: const Icon(Icons.scale_rounded),
                errorText: _devErrorText,
                suffixIcon: _devSixSpindlesController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _devSixSpindlesController.clear(),
                      )
                    : null,
              ),
            ),

            if (_devCountController.text.isNotEmpty ||
                _devSixSpindlesController.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    _devCountController.clear();
                    _devSixSpindlesController.clear();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Nhập lại'),
                ),
              ),
            ] else
              const SizedBox(height: 18),

            // Khung kết quả Trọng lượng chênh lệch (%)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: _precisionResultDecoration(
                theme: theme,
                accent: rawAccent,
                hasResult: _devResult != null,
              ),
              child: _devResult == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.compare_arrows_rounded,
                          size: 28,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Nhập Chỉ số sợi và trọng lượng quay $_devSpindleCount cọc 100m để tính % chênh lệch',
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
                          'TRỌNG LƯỢNG CHÊNH LỆCH (${_devResult!.spindleCount} CỌC)',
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
                              '${_devResult!.formatSignedPercent(decimals: 2)}%',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '(1 số lẻ: ${_devResult!.formatSignedPercent(decimals: 1)}%)',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'TL khô thực tế',
                                value: _devResult!.formattedActualDry3,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CvbMiniStat(
                                label: 'TL khô chuẩn',
                                value: _devResult!.formattedStandardDry3,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _devResult!.expression,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        _PrecisionResultActions(
                          accent: rawAccent,
                          onCopy: () => _copyText(
                            '${_devResult!.formatSignedPercent(decimals: 2)}%',
                          ),
                          onSave: _saveWeightDeviationHistory,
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

