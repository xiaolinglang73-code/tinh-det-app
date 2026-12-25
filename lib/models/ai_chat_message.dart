import 'package:path/path.dart' as p;

import '../utils/vietnamese_search.dart';

/// Vai trò của từng ảnh trong phiên kiểm tra đối chiếu KCS.
enum AiAttachmentRole {
  referenceTech,
  orderSheet,
  topScreen,
  bottomScreen,
  machineSetup;

  String get shortBadge {
    switch (this) {
      case AiAttachmentRole.referenceTech:
        return 'Mẫu CN';
      case AiAttachmentRole.orderSheet:
        return 'Đơn';
      case AiAttachmentRole.topScreen:
        return 'Trên';
      case AiAttachmentRole.bottomScreen:
        return 'Dưới';
      case AiAttachmentRole.machineSetup:
        return 'Chụp';
    }
  }

  static AiAttachmentRole fromRaw(String? raw, {required bool isReference}) {
    for (final v in AiAttachmentRole.values) {
      if (v.name == raw) return v;
    }
    return isReference
        ? AiAttachmentRole.referenceTech
        : AiAttachmentRole.machineSetup;
  }
}

/// Tệp ảnh đính kèm trong một tin nhắn Chat AI (kèm nhãn & vai trò để AI phân biệt Đơn, Màn hình trên/dưới và Mẫu chuẩn).
class AiChatAttachment {
  final String filePath;
  final String fileName;
  final String label;
  final bool isReference;
  final AiAttachmentRole role;

  const AiChatAttachment({
    required this.filePath,
    this.fileName = '',
    required this.label,
    this.isReference = false,
    AiAttachmentRole? role,
  }) : role = role ??
            (isReference
                ? AiAttachmentRole.referenceTech
                : AiAttachmentRole.machineSetup);

  String get effectiveFileName =>
      fileName.trim().isNotEmpty
          ? p.basename(fileName.trim())
          : p.basename(filePath);

  AiChatAttachment copyWith({
    String? filePath,
    String? fileName,
    String? label,
    bool? isReference,
    AiAttachmentRole? role,
  }) {
    return AiChatAttachment(
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      label: label ?? this.label,
      isReference: isReference ?? this.isReference,
      role: role ?? this.role,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'filePath': filePath,
      'fileName': effectiveFileName,
      'label': label,
      'isReference': isReference,
      'role': role.name,
    };
  }

  factory AiChatAttachment.fromJson(Map<String, dynamic> json) {
    final pathRaw = (json['filePath'] as String?) ?? '';
    final nameRaw = (json['fileName'] as String?) ?? '';
    final isRef = (json['isReference'] as bool?) ?? false;
    return AiChatAttachment(
      filePath: pathRaw,
      fileName: nameRaw.trim().isNotEmpty
          ? p.basename(nameRaw.trim())
          : p.basename(pathRaw),
      label: (json['label'] as String?) ?? '',
      isReference: isRef,
      role: AiAttachmentRole.fromRaw(
        json['role'] as String?,
        isReference: isRef,
      ),
    );
  }
}

/// Một lượt hội thoại trong Chat AI đối chiếu công nghệ.
class AiChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final List<AiChatAttachment> attachments;
  final bool isError;
  final String? referenceTechName;

  const AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.attachments = const [],
    this.isError = false,
    this.referenceTechName,
  });

  AiChatMessage copyWith({
    String? id,
    bool? isUser,
    String? text,
    DateTime? timestamp,
    List<AiChatAttachment>? attachments,
    bool? isError,
    String? referenceTechName,
  }) {
    return AiChatMessage(
      id: id ?? this.id,
      isUser: isUser ?? this.isUser,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      attachments: attachments ?? this.attachments,
      isError: isError ?? this.isError,
      referenceTechName: referenceTechName ?? this.referenceTechName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'isUser': isUser,
      'text': text,
      'timestamp': timestamp.toIso8601String(),
      'attachments': attachments.map((a) => a.toJson()).toList(),
      'isError': isError,
      if (referenceTechName != null) 'referenceTechName': referenceTechName,
    };
  }

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    final rawAtts = json['attachments'];
    final atts = rawAtts is List
        ? rawAtts
              .whereType<Map>()
              .map(
                (m) => AiChatAttachment.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList()
        : const <AiChatAttachment>[];
    return AiChatMessage(
      id: (json['id'] as String?) ?? '',
      isUser: (json['isUser'] as bool?) ?? true,
      text: (json['text'] as String?) ?? '',
      timestamp:
          DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
      attachments: atts,
      isError: (json['isError'] as bool?) ?? false,
      referenceTechName: json['referenceTechName'] as String?,
    );
  }
}

/// Trạng thái kết luận của một phiên kiểm tra AI phục vụ rà soát chốt ca.
enum AiSessionVerdict {
  matched,
  mismatch,
  unclear,
  info;

  String get shortLabel {
    switch (this) {
      case AiSessionVerdict.matched:
        return 'KHỚP';
      case AiSessionVerdict.mismatch:
        return 'CÓ LỆCH';
      case AiSessionVerdict.unclear:
        return 'CHƯA RÕ';
      case AiSessionVerdict.info:
        return 'TRA CỨU';
    }
  }

  static final RegExp _markdownChars = RegExp(r'[*`#_]+');
  static final RegExp _negatedMismatch = RegExp(
    r'\b(?:khong|chua)(?:\s+(?:co|bi|phat|hien|thay|con|bat|ky|dau|hieu|gi|diem|su|nao))*'
    r'\s+(?:sai lech|lech|sai|nham)\b',
  );
  static final RegExp _mismatchWords = RegExp(
    r'\b(?:lech|sai|nham)\b|\b(?:khong|chua)(?:\s+\w+){0,2}\s+(?:khop|dat)\b',
  );
  static final RegExp _unclearWords = RegExp(
    r'\bthieu\b|\bmot phan\b|\b(?:khong|chua)\s+(?:du|ro|the|doc|xac dinh)\b',
  );
  static final RegExp _matchedWord = RegExp(r'\bkhop\b');

  /// Bỏ các cụm phủ định như "không có sai lệch" khỏi chuỗi đã chuẩn hóa không dấu.
  static String withoutNegatedMismatch(String normalized) =>
      normalized.replaceAll(_negatedMismatch, ' ');

  /// Đọc kết luận từ câu trả lời của AI, chỉ dựa vào dòng "KẾT LUẬN NHANH".
  /// Không bao giờ trả về [matched] nếu dòng đó không ghi rõ là khớp.
  static AiSessionVerdict fromAiText(String text) {
    const marker = 'ket luan nhanh';
    final lines = text
        .split('\n')
        .map((l) => VietnameseSearch.normalize(l.replaceAll(_markdownChars, '')))
        .where((l) => l.isNotEmpty)
        .toList();

    for (var i = 0; i < lines.length; i++) {
      final at = lines[i].indexOf(marker);
      if (at < 0) continue;
      var conclusion = lines[i].substring(at + marker.length);
      if (!conclusion.contains(RegExp(r'\w')) && i + 1 < lines.length) {
        conclusion = lines[i + 1];
      }
      conclusion = withoutNegatedMismatch(conclusion);
      if (_mismatchWords.hasMatch(conclusion)) return mismatch;
      if (_unclearWords.hasMatch(conclusion)) return unclear;
      if (_matchedWord.hasMatch(conclusion)) return matched;
      return unclear;
    }

    final body = withoutNegatedMismatch(lines.join(' '));
    if (body.contains('co sai lech') ||
        body.contains('khong khop') ||
        body.contains('chua khop') ||
        body.contains('bi lech') ||
        body.contains('nham may') ||
        body.contains('lech may')) {
      return mismatch;
    }
    if (body.contains('chua du ro') || body.contains('thieu du lieu')) {
      return unclear;
    }
    return info;
  }

  static AiSessionVerdict fromRaw(String? raw) {
    for (final v in AiSessionVerdict.values) {
      if (v.name == raw) return v;
    }
    return AiSessionVerdict.info;
  }
}

/// Một cuộc trò chuyện AI hoàn chỉnh được lưu offline để xem lại và tiếp tục chat bất cứ lúc nào.
class AiChatSession {
  final String id;
  final String title;
  final String? technologyId;
  final String? technologyName;
  final String? machineLabel;
  final AiSessionVerdict verdict;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AiChatMessage> messages;

  const AiChatSession({
    required this.id,
    required this.title,
    this.technologyId,
    this.technologyName,
    this.machineLabel,
    this.verdict = AiSessionVerdict.info,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  int get totalAttachmentCount {
    var count = 0;
    for (final m in messages) {
      count += m.attachments.length;
    }
    return count;
  }

  String get previewText {
    for (var i = messages.length - 1; i >= 0; i--) {
      final t = messages[i].text.trim();
      if (t.isNotEmpty) {
        return t.replaceAll(RegExp(r'[\*`#\s]+'), ' ').trim();
      }
    }
    return '';
  }

  /// Tự động nhận diện Số máy và Kết luận Khớp/Lệch từ nội dung chat để rà soát chốt ca.
  static ({String? machineLabel, AiSessionVerdict verdict}) inferMetadata({
    required List<AiChatMessage> messages,
    String? technologyName,
  }) {
    var verdict = AiSessionVerdict.info;
    String? machine;

    for (var i = messages.length - 1; i >= 0; i--) {
      final msg = messages[i];
      if (!msg.isUser && !msg.isError && verdict == AiSessionVerdict.info) {
        verdict = AiSessionVerdict.fromAiText(msg.text);
      }

      machine ??= _extractMachineLabel(msg.text);
    }

    machine ??= _extractMachineLabel(technologyName ?? '');
    return (machineLabel: machine, verdict: verdict);
  }

  static String? _extractMachineLabel(String raw) {
    if (raw.trim().isEmpty) return null;
    final match = RegExp(
      r'(?:số\s*máy|so\s*may|máy|may|mc)\s*[:#-]?\s*([0-9]{1,3}[A-Za-z]?)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match == null) return null;
    final code = match.group(1)?.trim() ?? '';
    return code.isEmpty ? null : 'Máy $code';
  }

  static String buildTitle({
    String? technologyName,
    String? machineLabel,
    required List<AiChatMessage> messages,
  }) {
    final cleanTech = (technologyName ?? '').trim();
    final cleanMachine = (machineLabel ?? '').trim();
    if (cleanTech.isNotEmpty) {
      return cleanMachine.isNotEmpty
          ? '$cleanMachine • $cleanTech'
          : 'Đối chiếu: $cleanTech';
    }
    if (cleanMachine.isNotEmpty) {
      return 'Kiểm tra $cleanMachine';
    }
    for (final msg in messages) {
      if (msg.isUser && msg.text.trim().isNotEmpty) {
        final firstLine = msg.text
            .trim()
            .split(RegExp(r'\r?\n'))
            .first
            .trim();
        if (firstLine.length <= 44) return firstLine;
        return '${firstLine.substring(0, 44)}...';
      }
    }
    return 'Trao đổi với YIDOAN AI';
  }

  AiChatSession copyWith({
    String? id,
    String? title,
    String? technologyId,
    String? technologyName,
    String? machineLabel,
    AiSessionVerdict? verdict,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<AiChatMessage>? messages,
  }) {
    return AiChatSession(
      id: id ?? this.id,
      title: title ?? this.title,
      technologyId: technologyId ?? this.technologyId,
      technologyName: technologyName ?? this.technologyName,
      machineLabel: machineLabel ?? this.machineLabel,
      verdict: verdict ?? this.verdict,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      if (technologyId != null) 'technologyId': technologyId,
      if (technologyName != null) 'technologyName': technologyName,
      if (machineLabel != null) 'machineLabel': machineLabel,
      'verdict': verdict.name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'messages': messages.map((m) => m.toJson()).toList(),
    };
  }

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final msgs = rawMsgs is List
        ? rawMsgs
              .whereType<Map>()
              .map(
                (m) => AiChatMessage.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList()
        : const <AiChatMessage>[];
    final storedMachine = json['machineLabel'] as String?;
    final storedVerdict = json['verdict'] as String?;
    // Luôn đọc lại kết luận từ nội dung chat vì nhãn do bản cũ lưu có thể bị ngược.
    final inferred = inferMetadata(
      messages: msgs,
      technologyName: json['technologyName'] as String?,
    );
    final hasAiReply = msgs.any((m) => !m.isUser && !m.isError);
    return AiChatSession(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Trao đổi với YIDOAN AI',
      technologyId: json['technologyId'] as String?,
      technologyName: json['technologyName'] as String?,
      machineLabel: storedMachine ?? inferred.machineLabel,
      verdict: hasAiReply
          ? inferred.verdict
          : AiSessionVerdict.fromRaw(storedVerdict),
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      messages: msgs,
    );
  }
}

/// Cấu hình Gemini API lưu cục bộ riêng trên từng thiết bị.
class AiSettings {
  static const String defaultModel = 'gemini-3.5-flash-lite';
  static const String fallbackModel = 'gemini-flash-lite-latest';

  /// Key được đóng gói sẵn lúc build qua `--dart-define=GEMINI_API_KEY=...`.
  static const String compileTimeApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
  );

  static const Set<String> _legacyModels = {
    'gemini-2.5-flash',
    'gemini-2.5-pro',
    'gemini-2.0-flash',
    // gemini-flash-latest hiện phản hồi rất chậm / hay timeout trên key mới
    'gemini-flash-latest',
  };

  static const List<({String id, String label, String subtitle})>
      modelOptions = [
    (
      id: 'gemini-3.5-flash-lite',
      label: 'Gemini 3.5 Flash Lite',
      subtitle: 'Siêu nhanh (~1.5s), đọc bảng & đối chiếu số chuẩn (Khuyên dùng)',
    ),
    (
      id: 'gemini-flash-lite-latest',
      label: 'Gemini Flash Lite Latest',
      subtitle: 'Nhanh (~1–3s), tương thích tốt mọi loại key, dự phòng ổn định',
    ),
    (
      id: 'gemini-3.5-flash',
      label: 'Gemini 3.5 Flash',
      subtitle: 'Phân tích sâu (chậm hơn, có thể chờ lâu hoặc timeout khi mạng bận)',
    ),
  ];

  final String apiKey;
  final String model;
  final bool isUsingBundledKey;

  const AiSettings({
    this.apiKey = '',
    this.model = defaultModel,
    this.isUsingBundledKey = false,
  });

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  AiSettings copyWith({
    String? apiKey,
    String? model,
    bool? isUsingBundledKey,
  }) {
    return AiSettings(
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      isUsingBundledKey: isUsingBundledKey ?? this.isUsingBundledKey,
    );
  }

  Map<String, dynamic> toJson() {
    // Không lưu lặp lại key đóng gói sẵn xuống file cấu hình người dùng.
    return {
      'apiKey': isUsingBundledKey ? '' : apiKey.trim(),
      'model': model.trim().isEmpty ? defaultModel : model.trim(),
    };
  }

  factory AiSettings.fromJson(Map<String, dynamic> json) {
    final modelRaw = (json['model'] as String?)?.trim() ?? '';
    final normalizedModel =
        modelRaw.isEmpty || _legacyModels.contains(modelRaw)
            ? defaultModel
            : modelRaw;
    return AiSettings(
      apiKey: ((json['apiKey'] as String?) ?? '').trim(),
      model: normalizedModel,
    );
  }
}
