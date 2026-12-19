import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';

/// Hiển thị phản hồi của YIDOAN AI sạch đẹp: tự bỏ ký tự thô (`**`, `*`, `` ` ``),
/// bôi đậm đề mục và tô màu trực quan các kết luận Khớp / Lệch / Trạng thái máy.
class AiResponseView extends StatelessWidget {
  final String text;
  final bool isError;

  const AiResponseView({
    super.key,
    required this.text,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseStyle = (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 14,
      height: 1.48,
      color: isError
          ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))
          : (isDark ? const Color(0xFFE5EAF4) : const Color(0xFF1E2430)),
    );

    if (isError) {
      return SelectableText(text, style: baseStyle);
    }

    final lines = text.split(RegExp(r'\r?\n'));
    final spans = <InlineSpan>[];

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trimRight();
      if (line.trim().isEmpty) {
        if (i < lines.length - 1 && spans.isNotEmpty) {
          spans.add(const TextSpan(text: '\n'));
        }
        continue;
      }

      // Chuẩn hóa đầu dòng Markdown (`###`, `- `, `* `)
      var isHeading = false;
      var isBullet = false;
      if (line.startsWith('### ') || line.startsWith('## ')) {
        line = line.replaceFirst(RegExp(r'^#+\s*'), '');
        isHeading = true;
      } else if (RegExp(r'^\s*[-*]\s+').hasMatch(line)) {
        line = line.replaceFirst(RegExp(r'^\s*[-*]\s+'), '');
        isBullet = true;
      }

      final normLine = VietnameseSearch.normalize(line);
      final isAdjustSection = normLine.startsWith('can chinh lai');
      final isQuickVerdict = normLine.startsWith('ket luan nhanh');

      final lineBase = isHeading || isQuickVerdict || isAdjustSection
          ? baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: isAdjustSection
                  ? (isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFFB45309))
                  : baseStyle.color,
            )
          : baseStyle;

      if (isBullet) {
        spans.add(
          TextSpan(
            text: '• ',
            style: lineBase.copyWith(
              fontWeight: FontWeight.w800,
              color: isDark
                  ? const Color(0xFF7CA7E8)
                  : const Color(0xFF4A7FD4),
            ),
          ),
        );
      }

      spans.addAll(_parseInlineSpans(line, lineBase, isDark));

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }

  List<InlineSpan> _parseInlineSpans(
    String input,
    TextStyle baseStyle,
    bool isDark,
  ) {
    final result = <InlineSpan>[];
    final tokenRegex = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    var cursor = 0;

    for (final match in tokenRegex.allMatches(input)) {
      if (match.start > cursor) {
        final plain = input.substring(cursor, match.start);
        result.add(_styledSemanticPlainSpan(plain, baseStyle, isDark));
      }

      final boldText = match.group(1);
      final codeText = match.group(2);
      if (boldText != null) {
        result.add(
          TextSpan(
            text: boldText,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: _semanticHighlightColor(boldText, isDark) ?? baseStyle.color,
            ),
          ),
        );
      } else if (codeText != null) {
        final semanticColor = _semanticHighlightColor(codeText, isDark);
        result.add(
          TextSpan(
            text: codeText,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: semanticColor ??
                  (isDark ? AppTheme.spec.primaryDark : AppTheme.primaryBlue),
              backgroundColor: semanticColor != null
                  ? semanticColor.withAlpha(isDark ? 36 : 22)
                  : (isDark
                        ? AppTheme.spec.darkTintSurface
                        : AppTheme.spec.lightTintSurface),
            ),
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < input.length) {
      result.add(
        _styledSemanticPlainSpan(input.substring(cursor), baseStyle, isDark),
      );
    }
    return result;
  }

  TextSpan _styledSemanticPlainSpan(
    String segment,
    TextStyle baseStyle,
    bool isDark,
  ) {
    final arrowMatch = RegExp(
      r'^(.*?)(->\s*(?:Khớp|Lệch|Hợp lệ|Cần kiểm tra|Xác định).*)$',
      caseSensitive: false,
    ).firstMatch(segment);

    if (arrowMatch == null) {
      return TextSpan(text: segment, style: baseStyle);
    }

    final prefix = arrowMatch.group(1) ?? '';
    final verdictPart = arrowMatch.group(2) ?? '';
    final color = _semanticHighlightColor(verdictPart, isDark);
    return TextSpan(
      children: [
        if (prefix.isNotEmpty) TextSpan(text: prefix, style: baseStyle),
        TextSpan(
          text: verdictPart,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            color: color ?? baseStyle.color,
          ),
        ),
      ],
    );
  }

  Color? _semanticHighlightColor(String raw, bool isDark) {
    final norm = VietnameseSearch.normalize(raw);
    if (norm.contains('sai lech') ||
        norm.contains('khong khop') ||
        norm == 'lech' ||
        norm.contains('-> lech') ||
        norm.contains('xac dinh') ||
        norm.contains('nham may')) {
      return isDark ? const Color(0xFFF87171) : const Color(0xFFCC4B37);
    }
    if (norm.contains('chua du ro') || norm.contains('thieu du lieu')) {
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFB4781E);
    }
    if (norm == 'khop' ||
        norm.contains('-> khop') ||
        norm.contains('hop le') ||
        norm.contains('san xuat') ||
        norm.contains('mui ten xanh')) {
      return isDark ? const Color(0xFF34D399) : const Color(0xFF238568);
    }
    return null;
  }
}
