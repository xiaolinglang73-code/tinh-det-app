import '../utils/vietnamese_search.dart';

class TechnologyItem {
  final String id;
  final String name;
  final String note;
  final String tag;
  final bool isPinned;

  /// Lưu tên file ảnh (không lưu đường dẫn tuyệt đối) để tránh hỏng ảnh
  /// khi iOS thay đổi UUID thư mục sandbox sau mỗi lần cập nhật/cài lại app.
  final List<String> imageFileNames;
  final DateTime createdAt;
  final DateTime updatedAt;

  TechnologyItem({
    required this.id,
    required this.name,
    required this.note,
    this.tag = '',
    this.isPinned = false,
    required this.imageFileNames,
    required this.createdAt,
    required this.updatedAt,
  });

  late final String normalizedName = VietnameseSearch.normalize(name);
  late final String normalizedMeta = VietnameseSearch.normalize('$tag $note');

  TechnologyItem copyWith({
    String? id,
    String? name,
    String? note,
    String? tag,
    bool? isPinned,
    List<String>? imageFileNames,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TechnologyItem(
      id: id ?? this.id,
      name: name ?? this.name,
      note: note ?? this.note,
      tag: tag ?? this.tag,
      isPinned: isPinned ?? this.isPinned,
      imageFileNames: imageFileNames ?? this.imageFileNames,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'note': note,
      'tag': tag,
      'isPinned': isPinned,
      'imageFileNames': imageFileNames,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory TechnologyItem.fromJson(Map<String, dynamic> json) {
    final rawImages = json['imageFileNames'];
    final imageList = rawImages is List
        ? rawImages.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    return TechnologyItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      tag: json['tag']?.toString() ?? '',
      isPinned: json['isPinned'] == true,
      imageFileNames: imageList,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
