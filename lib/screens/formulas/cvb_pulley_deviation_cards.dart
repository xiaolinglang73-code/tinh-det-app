part of '../formula_screen.dart';

extension _FormulaMechanicalCardBuilders on FormulaScreenState {
  Widget _buildCvbCard(ThemeData theme, ColorScheme colorScheme) {
    final cvbGradient = SectionStyle.of(context).gradient;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.fillOf(
                    theme.brightness == Brightness.dark,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Đã nhập: $_cvbFilledCount / 10 mẫu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.primaryOf(
                      theme.brightness == Brightness.dark,
                    ),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ),
            ),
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
        if (_cvbResult != null)
          _FormulaDetails(
            stats: [
              ('Trung bình', _cvbResult!.formattedMean),
              ('Độ lệch (S)', _cvbResult!.formattedStdDev),
              (
                'Lớn nhất (Max)',
                FormulaCalculator.formatClean(
                  _cvbResult!.maxValue,
                  maxDecimals: 4,
                ),
              ),
              (
                'Nhỏ nhất (Min)',
                FormulaCalculator.formatClean(
                  _cvbResult!.minValue,
                  maxDecimals: 4,
                ),
              ),
            ],
            lines: [_cvbResult!.expression],
            onCopy: () => _copyText(
              'CVb=${_cvbResult!.formattedCvb}% | TB=${_cvbResult!.formattedMean} | S=${_cvbResult!.formattedStdDev}',
            ),
            onSave: _saveCvbHistory,
          ),
      ],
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _buildFlatPulleyCard(ThemeData theme, ColorScheme colorScheme) {
    final pulleyGradient = SectionStyle.of(context).gradient;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
        if (_pulleyResult != null)
          _FormulaDetails(
            stats: [
              ('1 số lẻ', _pulleyResult!.formattedOneDecimal),
              ('Số nguyên', '${_pulleyResult!.roundedInteger}'),
            ],
            lines: [_pulleyResult!.expression],
            onCopy: () => _copyText(_pulleyResult!.formattedMain),
            onSave: _savePulleyHistory,
          ),
      ],
    );
  }

  List<TextEditingController> get _devBasisControllers => switch (_devBasis) {
        WeightDeviationBasis.yarnCount => [_devCountController],
        WeightDeviationBasis.standardDryWeight => [_devStdDryController],
        WeightDeviationBasis.coreYarnFactor => [
            _coreCountController,
            _coreDenierController,
            _coreDraftController,
          ],
      };

  String _devBasisInputLabel() => switch (_devBasis) {
        WeightDeviationBasis.yarnCount => 'Chỉ số sợi',
        WeightDeviationBasis.standardDryWeight => 'TL khô tiêu chuẩn',
        WeightDeviationBasis.coreYarnFactor =>
          'Chỉ số sợi, Trọng lượng lõi (D), Bội số lõi',
      };

  Widget _buildDevNumberField(
    ThemeData theme, {
    required String key,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextField(
      key: ValueKey(key),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded),
                onPressed: () => controller.clear(),
              )
            : null,
      ),
    );
  }

  List<Widget> _buildDevCountInputs(
    ThemeData theme,
    LinearGradient devGradient,
  ) {
    return [
      _buildDevNumberField(
        theme,
        key: 'dev_count_field',
        controller: _devCountController,
        label: 'Nhập Chỉ số sợi (vd: 39.2 hoặc 30)',
        hint: 'Ví dụ: 39.2',
        icon: Icons.tag_rounded,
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
    ];
  }

  /// Dùng chung ô nhập với thẻ Hiệu số sợi lõi nên số liệu đã nhập bên đó hiện sẵn ở đây.
  List<Widget> _buildDevCoreInputs(ThemeData theme) {
    return [
      _buildDevNumberField(
        theme,
        key: 'dev_core_count_field',
        controller: _coreCountController,
        label: 'Chỉ số sợi (vd: 12)',
        hint: 'Ví dụ: 12',
        icon: Icons.tag_rounded,
      ),
      const SizedBox(height: 12),
      _buildDevNumberField(
        theme,
        key: 'dev_core_denier_field',
        controller: _coreDenierController,
        label: 'Trọng lượng lõi D (vd: 40 hoặc 70)',
        hint: 'Ví dụ: 40',
        icon: Icons.layers_outlined,
      ),
      const SizedBox(height: 12),
      _buildDevNumberField(
        theme,
        key: 'dev_core_draft_field',
        controller: _coreDraftController,
        label: 'Bội số lõi (vd: 2.5)',
        hint: 'Ví dụ: 2.5',
        icon: Icons.linear_scale_rounded,
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _openCoreDraftLookupSheet,
          icon: const Icon(Icons.table_view_rounded, size: 18),
          label: const Text('Bảng 40D / 70D'),
        ),
      ),
    ];
  }

  Widget _buildWeightDeviationCard(ThemeData theme, ColorScheme colorScheme) {
    final devGradient = SectionStyle.of(context).gradient;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Chọn cách lấy TL khô tiêu chuẩn
        SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Tính TL khô chuẩn theo',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (_devBasisControllers.any((c) => c.text.isNotEmpty) ||
                  _devSixSpindlesController.text.isNotEmpty)
                TextButton(
                  onPressed: () {
                    for (final c in _devBasisControllers) {
                      c.clear();
                    }
                    _devSixSpindlesController.clear();
                  },
                  child: const Text('Nhập lại'),
                ),
            ],
          ),
        ),
        IosSegmentedSwitch<WeightDeviationBasis>(
          options: const [
            IosSegmentOption(
              value: WeightDeviationBasis.yarnCount,
              label: 'Chỉ số',
            ),
            IosSegmentOption(
              value: WeightDeviationBasis.standardDryWeight,
              label: 'TL khô',
            ),
            IosSegmentOption(
              value: WeightDeviationBasis.coreYarnFactor,
              label: 'HS sợi lõi',
            ),
          ],
          selectedValue: _devBasis,
          activeGradient: devGradient,
          onChanged: (value) {
            _updateUi(() => _devBasis = value);
            _recalculateWeightDeviation();
          },
        ),
        const SizedBox(height: 16),

        // Ô 1: dữ liệu để xác định TL khô tiêu chuẩn
        ...switch (_devBasis) {
          WeightDeviationBasis.yarnCount =>
            _buildDevCountInputs(theme, devGradient),
          WeightDeviationBasis.standardDryWeight => [
              _buildDevNumberField(
                theme,
                key: 'dev_std_dry_field',
                controller: _devStdDryController,
                label: 'Trọng lượng khô tiêu chuẩn (vd: 1.373)',
                hint: 'Ví dụ: 1.373',
                icon: Icons.verified_outlined,
              ),
            ],
          WeightDeviationBasis.coreYarnFactor => _buildDevCoreInputs(theme),
        },

        // Dải xem nhanh hiệu số & TL khô tiêu chuẩn ngay khi nhập đủ
        if (_devPreviewText != null && _devResult == null) ...[
          const SizedBox(height: 12),
          Text(_devPreviewText!, style: theme.textTheme.bodySmall),
        ],

        const SizedBox(height: 14),

        // Ô 2: Trọng lượng quay N cọc 100m
        TextField(
          key: const ValueKey('dev_weight_field'),
          controller: _devSixSpindlesController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
        const SizedBox(height: 12),

        // Số cọc quay mẫu 100m (từ 1 đến tối đa 8 cọc)
        Text('Số cọc quay', style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var count = 1; count <= kMaxSpindlesCount; count++) ...[
              if (count > 1) const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  label: '$count cọc',
                  excludeSemantics: true,
                  child: QuickValuePill(
                    key: ValueKey('spindle_pill_$count'),
                    label: '$count',
                    selected: _devSpindleCount == count,
                    onTap: () {
                      _updateUi(() => _devSpindleCount = count);
                      _recalculateWeightDeviation();
                    },
                  ),
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 14),

        // Khung kết quả Trọng lượng chênh lệch (%)
        if (_devResult != null)
          _FormulaDetails(
            lines: [_devResult!.expression],
            onCopy: () => _copyText('${_devResult!.formatSignedPercent()}%'),
            onSave: _saveWeightDeviationHistory,
          ),
      ],
    );
  }
}
