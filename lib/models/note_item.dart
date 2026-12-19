import '../utils/vietnamese_search.dart';

class NoteItem {
  final String id;
  final String title;
  final String content;
  final int colorIndex;
  final bool isPinned;

  /// Danh sách tên file ảnh đính kèm trong thư mục note_images/
  /// (lưu tên tương đối để không mất ảnh khi iOS đổi đường dẫn sandbox).
  final List<String> imageFileNames;
  final DateTime createdAt;
  final DateTime updatedAt;

  NoteItem({
    required this.id,
    required this.title,
    required this.content,
    this.colorIndex = 0,
    this.isPinned = false,
    this.imageFileNames = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  late final String normalizedTitle = VietnameseSearch.normalize(title);
  late final String normalizedContent = VietnameseSearch.normalize(content);

  NoteItem copyWith({
    String? id,
    String? title,
    String? content,
    int? colorIndex,
    bool? isPinned,
    List<String>? imageFileNames,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NoteItem(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      colorIndex: colorIndex ?? this.colorIndex,
      isPinned: isPinned ?? this.isPinned,
      imageFileNames: imageFileNames ?? this.imageFileNames,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'colorIndex': colorIndex,
      'isPinned': isPinned,
      'imageFileNames': imageFileNames,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory NoteItem.fromJson(Map<String, dynamic> json) {
    final rawImages = json['imageFileNames'];
    final imageList = rawImages is List
        ? rawImages.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    return NoteItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      colorIndex: (json['colorIndex'] is int) ? json['colorIndex'] as int : 0,
      isPinned: json['isPinned'] == true,
      imageFileNames: imageList,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
