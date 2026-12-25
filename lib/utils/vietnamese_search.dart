/// Tiện ích chuẩn hóa và tìm kiếm tiếng Việt không phân biệt dấu, hoa/thường.
class VietnameseSearch {
  static const Map<String, String> _diacriticMap = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };

  /// Chuyển chuỗi sang chữ thường, bỏ dấu tiếng Việt và gom khoảng trắng.
  static String normalize(String input) {
    final lower = input.toLowerCase().trim();
    if (lower.isEmpty) return '';

    final buffer = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      // Dấu viết tách rời (file từ máy Mac, một số bộ gõ): bỏ dấu, giữ chữ.
      final unit = lower.codeUnitAt(i);
      if (unit >= 0x0300 && unit <= 0x036F) continue;
      final char = lower[i];
      buffer.write(_diacriticMap[char] ?? char);
    }

    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Trả về điểm khớp để sắp xếp kết quả tìm kiếm (cao hơn = liên quan hơn).
  /// Trả về 0 nếu không khớp.
  static int matchScore({
    required String query,
    required String name,
    String note = '',
  }) {
    final normalizedQuery = normalize(query);
    if (normalizedQuery.isEmpty) return 1;

    final normalizedName = normalize(name);
    final normalizedNote = normalize(note);

    // Khớp chính xác hoàn toàn tên công nghệ
    if (normalizedName == normalizedQuery) return 100;

    // Bắt đầu bằng từ khóa
    if (normalizedName.startsWith(normalizedQuery)) return 80;

    // Chứa nguyên cụm từ khóa trong tên
    if (normalizedName.contains(normalizedQuery)) return 60;

    // Khớp khi bỏ ký tự phân cách (-, _, /, khoảng trắng)
    final compactQuery = normalizedQuery.replaceAll(RegExp(r'[\s\-_/]+'), '');
    final compactName = normalizedName.replaceAll(RegExp(r'[\s\-_/]+'), '');
    if (compactQuery.isNotEmpty && compactName.contains(compactQuery)) {
      return 50;
    }

    // Khớp từng từ rời trong tên
    final tokens = normalizedQuery.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isNotEmpty && tokens.every(normalizedName.contains)) {
      return 40;
    }

    // Khớp trong ghi chú
    if (normalizedNote.contains(normalizedQuery)) return 25;
    if (tokens.isNotEmpty &&
        tokens.every((t) => normalizedName.contains(t) || normalizedNote.contains(t))) {
      return 15;
    }

    return 0;
  }

  static final RegExp _separatorRegex = RegExp(r'[\s\-_/]+');

  /// Tính điểm khớp khi tên và ghi chú đã được chuẩn hóa sẵn trên model (`O(1)` không cấp phát lại).
  static int scorePrepared({
    required String normalizedQuery,
    String? compactQuery,
    List<String>? tokens,
    required String normalizedName,
    String normalizedNote = '',
  }) {
    if (normalizedQuery.isEmpty) return 1;
    if (normalizedName == normalizedQuery) return 100;
    if (normalizedName.startsWith(normalizedQuery)) return 80;
    if (normalizedName.contains(normalizedQuery)) return 60;

    final cq = compactQuery ?? normalizedQuery.replaceAll(_separatorRegex, '');
    if (cq.isNotEmpty &&
        normalizedName.replaceAll(_separatorRegex, '').contains(cq)) {
      return 50;
    }

    final tok =
        tokens ?? normalizedQuery.split(' ').where((t) => t.isNotEmpty).toList();
    if (tok.isNotEmpty && tok.every(normalizedName.contains)) {
      return 40;
    }
    if (normalizedNote.contains(normalizedQuery)) return 25;
    if (tok.isNotEmpty &&
        tok.every(
          (t) => normalizedName.contains(t) || normalizedNote.contains(t),
        )) {
      return 15;
    }
    return 0;
  }

  /// So sánh 2 chuỗi tiếng Việt theo thứ tự tự nhiên A → Z (không phân biệt dấu,
  /// sắp số tự nhiên để `CN-2` đứng trước `CN-10`).
  static int compareNatural(String a, String b) {
    final normA = normalize(a);
    final normB = normalize(b);
    final chunkPattern = RegExp(r'(\d+|\D+)');
    final partsA = chunkPattern.allMatches(normA).map((m) => m.group(0)!).toList();
    final partsB = chunkPattern.allMatches(normB).map((m) => m.group(0)!).toList();

    final minLen = partsA.length < partsB.length ? partsA.length : partsB.length;
    for (var i = 0; i < minLen; i++) {
      final sa = partsA[i];
      final sb = partsB[i];
      final na = int.tryParse(sa);
      final nb = int.tryParse(sb);
      final cmp = (na != null && nb != null) ? na.compareTo(nb) : sa.compareTo(sb);
      if (cmp != 0) return cmp;
    }
    return partsA.length.compareTo(partsB.length);
  }
}
