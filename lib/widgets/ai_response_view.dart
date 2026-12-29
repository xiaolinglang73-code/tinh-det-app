import 'package:material_ui/material_ui.dart';

import '../models/ai_chat_message.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';

/// Hiển thị phản hồi của YIDOAN AI sạch đẹp: tự bỏ ký tự thô (`**`, `*`, `` ` ``),
/// bôi đậm đề mục và tô màu trực quan các kết luận Khớp / Lệch / Trạng thái máy.
///
/// Không dùng SelectableText: ngón tay đặt yên trên chữ rồi kéo sẽ thành chọn
/// chữ và khung chat đứng im. Muốn lấy chữ thì có nút sao chép ở mỗi câu trả lời.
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
          ? AppTone.bad(isDark).fg
          : AppTheme.inkOf(isDark),
    );

    if (isError) {
      return Text(text, style: baseStyle);
    }

    // Dòng so sánh từng dải cọc được vẽ thành hàng riêng, phần còn lại là chữ.
    final children = <Widget>[];
    final pending = <String>[];
    void flush() {
      while (pending.isNotEmpty && pending.first.trim().isEmpty) {
        pending.removeAt(0);
      }
      while (pending.isNotEmpty && pending.last.trim().isEmpty) {
        pending.removeLast();
      }
      if (pending.isEmpty) return;
      children.add(_buildText(List.of(pending), baseStyle, isDark));
      pending.clear();
    }

    for (final line in text.split(RegExp(r'\r?\n'))) {
      final row = SpindleRangeCheck.tryParse(line);
      if (row == null) {
        pending.add(line);
      } else {
        flush();
        children.add(_SpindleRangeTile(row));
      }
    }
    flush();

    if (children.length == 1) return children.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0 &&
              (children[i] is! _SpindleRangeTile ||
                  children[i - 1] is! _SpindleRangeTile))
            const SizedBox(height: 8),
          children[i],
        ],
      ],
    );
  }

  Widget _buildText(List<String> lines, TextStyle baseStyle, bool isDark) {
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

      // `*nghiêng*` không cần hiện dấu sao
      line = line.replaceAllMapped(
        RegExp(r'(?<!\*)\*(?![\s*])([^*]+)\*(?!\*)'),
        (m) => m[1]!,
      );

      final normLine = VietnameseSearch.normalize(line);
      final isAdjustSection = normLine.startsWith('can chinh lai');
      final isQuickVerdict = normLine.startsWith('ket luan nhanh');

      final lineBase = isHeading || isQuickVerdict || isAdjustSection
          ? baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: isAdjustSection
                  ? AppTone.warn(isDark).fg
                  : baseStyle.color,
            )
          : baseStyle;

      if (isBullet) {
        spans.add(
          TextSpan(
            text: '• ',
            style: lineBase.copyWith(
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryOf(isDark),
            ),
          ),
        );
      }

      spans.addAll(_parseInlineSpans(line, lineBase, isDark));

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return Text.rich(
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
                  (isDark ? AppTheme.spec.primaryDark : AppTheme.primaryOf(isDark)),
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
    final norm = AiSessionVerdict.withoutNegatedMismatch(
      VietnameseSearch.normalize(raw),
    );
    if (norm.contains('sai lech') ||
        norm.contains('khong khop') ||
        norm == 'lech' ||
        norm.contains('-> lech') ||
        norm.contains('xac dinh') ||
        norm.contains('nham may')) {
      return AppTone.bad(isDark).fg;
    }
    if (norm.contains('chua du ro') || norm.contains('thieu du lieu')) {
      return AppTone.warn(isDark).fg;
    }
    if (norm == 'khop' ||
        norm.contains('-> khop') ||
        norm.contains('hop le') ||
        norm.contains('san xuat') ||
        norm.contains('mui ten xanh')) {
      return AppTone.ok(isDark).fg;
    }
    return null;
  }
}

/// Một dòng AI so sánh dải cọc, dạng
/// `1-24: Đơn = A | Màn hình = B -> Khớp`, kể cả khi AI đánh số
/// `Dải 2 (25 - 28): Đơn = A | Thực tế máy = B -> Khớp`.
class SpindleRangeCheck {
  final String range;
  final String order;
  final String machine;
  final String verdict;

  /// Bên trái so với máy là gì: "Đơn" hay "Chuẩn" (công nghệ).
  final String sourceLabel;

  /// `true` khớp, `false` lệch, `null` cần xem lại.
  final bool? isMatch;

  const SpindleRangeCheck({
    required this.range,
    required this.order,
    required this.machine,
    required this.verdict,
    required this.isMatch,
    this.sourceLabel = 'Đơn',
  });

  static final RegExp _pattern = RegExp(
    r'^\s*(?:[-•]\s*)?(?:dải(?:\s+cọc)?\s*)?(?:(?:\d{1,2}\s*)?\(\s*)?'
    r'(\d{1,4}\s*[-–—]\s*\d{1,4})\s*\)?\s*:\s*'
    r'đơn[^=|]*=\s*(.+?)\s*\|\s*(?:thực tế\s+)?(?:trên\s+)?(?:màn hình|máy)[^=|]*=\s*(.+?)\s*(?:->|→)\s*(.+?)\s*$',
    caseSensitive: false,
    unicode: true,
  );

  /// `NSL1: Chuẩn = 180% 0.4cm | Máy = 175% 0.4cm -> Lệch`.
  static final RegExp _settingPattern = RegExp(
    r'^\s*(?:[-•]\s*)?([^:=|]{1,34}?)\s*:\s*'
    r'(?:chuẩn|công nghệ)[^=|]*=\s*(.+?)\s*\|\s*(?:màn hình|máy)[^=|]*=\s*(.+?)\s*(?:->|→)\s*(.+?)\s*$',
    caseSensitive: false,
    unicode: true,
  );

  static SpindleRangeCheck? tryParse(String line) {
    final clean = line.replaceAll(RegExp(r'[*`]'), '');
    final range = _pattern.firstMatch(clean);
    final match = range ?? _settingPattern.firstMatch(clean);
    if (match == null) return null;
    final verdict = match.group(4)!;
    final norm = AiSessionVerdict.withoutNegatedMismatch(
      VietnameseSearch.normalize(verdict),
    );
    final bool? isMatch;
    if (RegExp(r'\b(?:lech|sai|nham|khong khop|chua khop|khong hop le)\b')
        .hasMatch(norm)) {
      isMatch = false;
    } else if (RegExp(r'^\W*(?:khop|hop le)\b').hasMatch(norm)) {
      isMatch = true;
    } else {
      isMatch = null;
    }
    return SpindleRangeCheck(
      range: range == null
          ? match.group(1)!.trim()
          : match.group(1)!.replaceAll(RegExp(r'\s'), ''),
      sourceLabel: range == null ? 'Chuẩn' : 'Đơn',
      order: match.group(2)!,
      machine: match.group(3)!,
      verdict: verdict,
      isMatch: isMatch,
    );
  }
}

class _SpindleRangeTile extends StatelessWidget {
  final SpindleRangeCheck row;

  const _SpindleRangeTile(this.row);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final (tone, icon) = switch (row.isMatch) {
      true => (AppTone.ok(isDark), Icons.check_rounded),
      false => (AppTone.bad(isDark), Icons.close_rounded),
      null => (AppTone.warn(isDark), Icons.priority_high_rounded),
    };
    final muted = theme.textTheme.bodySmall;
    final value = theme.textTheme.bodyMedium;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              row.range,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${row.sourceLabel} ', style: muted),
                  TextSpan(text: row.order, style: value),
                  TextSpan(text: '\nMáy ', style: muted),
                  TextSpan(
                    text: row.machine,
                    style: row.isMatch == false
                        ? value?.copyWith(
                            color: tone.fg,
                            fontWeight: FontWeight.w700,
                          )
                        : value,
                  ),
                  TextSpan(
                    text: '\n${row.verdict}',
                    style: muted?.copyWith(color: tone.fg),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: tone.fg),
          ),
        ],
      ),
    );
  }
}
