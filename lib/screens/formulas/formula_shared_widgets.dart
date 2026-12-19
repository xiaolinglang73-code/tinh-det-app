part of '../formula_screen.dart';

class _CvbMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _CvbMiniStat({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? const Color.fromRGBO(255, 255, 255, 0.06)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? const Color.fromRGBO(255, 255, 255, 0.08)
              : const Color.fromRGBO(15, 23, 42, 0.06),
          width: 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormulaHeaderIcon extends StatelessWidget {
  final IconData icon;
  final Color accent;

  const _FormulaHeaderIcon({
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final second = Color.lerp(accent, const Color(0xFF32ADE6), 0.35)!;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent, second],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.34),
          width: 0.85,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.30 : 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

class _PrecisionPillTag extends StatelessWidget {
  final String text;

  const _PrecisionPillTag({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? const Color.fromRGBO(255, 255, 255, 0.06)
            : Colors.white.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? const Color.fromRGBO(255, 255, 255, 0.08)
              : const Color.fromRGBO(15, 23, 42, 0.06),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: theme.colorScheme.onSurface,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

BoxDecoration _precisionResultDecoration({
  required ThemeData theme,
  required Color accent,
  required bool hasResult,
}) {
  final isDark = theme.brightness == Brightness.dark;
  if (!hasResult) {
    return BoxDecoration(
      color: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.05)
          : const Color.fromRGBO(255, 255, 255, 0.56),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark
            ? const Color.fromRGBO(255, 255, 255, 0.10)
            : const Color.fromRGBO(255, 255, 255, 0.85),
        width: 0.85,
      ),
    );
  }
  return BoxDecoration(
    gradient: LinearGradient(
      colors: isDark
          ? [
              accent.withValues(alpha: 0.24),
              accent.withValues(alpha: 0.10),
            ]
          : [
              Colors.white.withValues(alpha: 0.85),
              accent.withValues(alpha: 0.12),
            ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: accent.withValues(alpha: isDark ? 0.38 : 0.28),
      width: 1.0,
    ),
    boxShadow: [
      BoxShadow(
        color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

class _PrecisionResultActions extends StatelessWidget {
  final Color accent;
  final VoidCallback onCopy;
  final VoidCallback onSave;

  const _PrecisionResultActions({
    required this.accent,
    required this.onCopy,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          onPressed: onCopy,
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Sao chép'),
        ),
        OutlinedButton.icon(
          onPressed: onSave,
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurface,
            side: BorderSide(
              color: isDark
                  ? const Color.fromRGBO(255, 255, 255, 0.20)
                  : const Color.fromRGBO(15, 23, 42, 0.14),
            ),
          ),
          icon: const Icon(Icons.bookmark_add_outlined, size: 17),
          label: const Text('Lưu lịch sử'),
        ),
      ],
    );
  }
}

