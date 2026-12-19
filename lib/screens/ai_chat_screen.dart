import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../models/ai_chat_message.dart';
import '../models/technology_item.dart';
import '../services/ai_chat_storage.dart';
import '../services/ai_settings_storage.dart';
import '../services/camera_permission_service.dart';
import '../services/gemini_vision_service.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/ai_response_view.dart';
import '../widgets/cached_file_thumb.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/modern_controls.dart';
import '../widgets/zoomable_photo_gallery.dart';
import 'tech_camera_screen.dart';

part 'ai_chat_sheets.dart';

/// Màn hình Chat AI (Google Gemini Vision) giúp đối chiếu:
/// 1. **Công nghệ mẫu đã lưu (CN)** với ảnh chụp cài đặt thực tế;
/// 2. **Đơn / Phiếu báo (mục Sau đổi)** với **2 màn hình Trên & Dưới** (Uster / Loepfe / Savio / VOS III).
class AiChatScreen extends StatefulWidget {
  final TechnologyItem? initialTechnology;
  final Directory? initialTechImagesDir;

  @visibleForTesting
  final List<TechnologyItem>? initialAvailableTechnologies;
  @visibleForTesting
  final List<String>? initialPendingSetupPaths;
  @visibleForTesting
  final List<String>? initialPendingOrderPaths;
  @visibleForTesting
  final List<String>? initialPendingTopScreenPaths;
  @visibleForTesting
  final List<String>? initialPendingBottomScreenPaths;

  const AiChatScreen({
    super.key,
    this.initialTechnology,
    this.initialTechImagesDir,
    this.initialAvailableTechnologies,
    this.initialPendingSetupPaths,
    this.initialPendingOrderPaths,
    this.initialPendingTopScreenPaths,
    this.initialPendingBottomScreenPaths,
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  late final FocusNode _inputFocusNode = FocusNode(
    onKeyEvent: (node, event) {
      if ((Platform.isWindows || Platform.isMacOS || Platform.isLinux) &&
          event is KeyDownEvent &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
          !HardwareKeyboard.instance.isShiftPressed) {
        _sendMessage();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
  );
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  AiSettings _settings = const AiSettings();
  bool _isLoadingSettings = true;
  bool _isSending = false;

  TechnologyItem? _selectedTech;
  Directory? _techImagesDir;
  Directory? _chatImagesDir;
  List<TechnologyItem> _allTechnologies = const [];
  final Set<int> _selectedRefPhotoIndices = {};

  String? _currentSessionId;
  DateTime? _currentSessionCreatedAt;
  List<AiChatSession> _savedSessions = const [];
  final List<String> _pendingOrderPaths = [];
  final List<String> _pendingTopScreenPaths = [];
  final List<String> _pendingBottomScreenPaths = [];
  final List<String> _pendingSetupPaths = [];
  bool _orderBarExpanded = true;
  final List<AiChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _selectedTech = widget.initialTechnology;
    _techImagesDir = widget.initialTechImagesDir;
    if (widget.initialPendingSetupPaths != null) {
      _pendingSetupPaths.addAll(widget.initialPendingSetupPaths!);
    }
    if (widget.initialPendingOrderPaths != null) {
      _pendingOrderPaths.addAll(widget.initialPendingOrderPaths!);
    }
    if (widget.initialPendingTopScreenPaths != null) {
      _pendingTopScreenPaths.addAll(widget.initialPendingTopScreenPaths!);
    }
    if (widget.initialPendingBottomScreenPaths != null) {
      _pendingBottomScreenPaths.addAll(widget.initialPendingBottomScreenPaths!);
    }
    _initSelectedReferenceIndices();
    _bootstrap();
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _initSelectedReferenceIndices() {
    _selectedRefPhotoIndices.clear();
    final tech = _selectedTech;
    if (tech == null) return;
    // Mặc định chọn tối đa 3 ảnh chuẩn đầu tiên để nhẹ dung lượng & nhanh.
    final count = tech.imageFileNames.length > 3 ? 3 : tech.imageFileNames.length;
    for (var i = 0; i < count; i++) {
      _selectedRefPhotoIndices.add(i);
    }
  }

  Future<void> _bootstrap() async {
    final settingsFuture = AiSettingsStorage.instance.load();
    final sessionsFuture = AiChatStorage.instance.loadAllSessions();
    final chatDirFuture = () async {
      try {
        return await AiChatStorage.instance.getImagesDir();
      } catch (_) {
        return null;
      }
    }();

    final settings = await settingsFuture;
    final sessions = await sessionsFuture;
    final chatDir = await chatDirFuture;
    final initialTechs = widget.initialAvailableTechnologies ?? const [];

    AiChatSession? initialSession;
    final hasPendingPaths =
        (widget.initialPendingSetupPaths?.isNotEmpty ?? false) ||
        (widget.initialPendingOrderPaths?.isNotEmpty ?? false) ||
        (widget.initialPendingTopScreenPaths?.isNotEmpty ?? false) ||
        (widget.initialPendingBottomScreenPaths?.isNotEmpty ?? false);
    if (sessions.isNotEmpty) {
      if (widget.initialTechnology != null) {
        for (final s in sessions) {
          if (s.technologyId == widget.initialTechnology!.id) {
            initialSession = s;
            break;
          }
        }
      } else if (!hasPendingPaths) {
        initialSession = sessions.first;
      }
    }

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _savedSessions = sessions;
      _allTechnologies = initialTechs;
      _chatImagesDir = chatDir;
      _isLoadingSettings = false;
      if (initialSession != null) {
        _applySessionState(initialSession, initialTechs);
      }
    });

    if (widget.initialAvailableTechnologies == null) {
      try {
        final dir = _techImagesDir ?? await TechnologyStorage.instance.getImagesDir();
        final techs = await TechnologyStorage.instance.loadAll();
        if (!mounted) return;
        setState(() {
          _techImagesDir = dir;
          _allTechnologies = techs;
          if (initialSession != null && _selectedTech == null) {
            _applySessionState(initialSession, techs);
          }
        });
      } catch (_) {}
    }
  }

  void _applySessionState(
    AiChatSession session,
    List<TechnologyItem> availableTechs,
  ) {
    _currentSessionId = session.id;
    _currentSessionCreatedAt = session.createdAt;
    _messages
      ..clear()
      ..addAll(session.messages);

    if (widget.initialTechnology == null && session.technologyId != null) {
      TechnologyItem? matched;
      for (final t in availableTechs) {
        if (t.id == session.technologyId) {
          matched = t;
          break;
        }
      }
      _selectedTech = matched;
      _initSelectedReferenceIndices();
    }
  }

  File _resolveAttachmentFileSync(AiChatAttachment att) {
    final direct = File(att.filePath);
    if (direct.existsSync()) return direct;
    final name = att.effectiveFileName;
    if (name.isNotEmpty) {
      if (att.isReference && _techImagesDir != null) {
        return File('${_techImagesDir!.path}${Platform.pathSeparator}$name');
      }
      if (!att.isReference && _chatImagesDir != null) {
        return File('${_chatImagesDir!.path}${Platform.pathSeparator}$name');
      }
    }
    return direct;
  }

  Future<void> _persistCurrentSession() async {
    final persistable = _messages.where((m) => !m.isError).toList();
    if (persistable.isEmpty) return;

    final now = DateTime.now();
    _currentSessionId ??= 'chat_${now.microsecondsSinceEpoch}';
    _currentSessionCreatedAt ??= persistable.first.timestamp;
    final meta = AiChatSession.inferMetadata(
      messages: persistable,
      technologyName: _selectedTech?.name,
    );

    final session = AiChatSession(
      id: _currentSessionId!,
      title: AiChatSession.buildTitle(
        technologyName: _selectedTech?.name,
        machineLabel: meta.machineLabel,
        messages: persistable,
      ),
      technologyId: _selectedTech?.id,
      technologyName: _selectedTech?.name,
      machineLabel: meta.machineLabel,
      verdict: meta.verdict,
      createdAt: _currentSessionCreatedAt!,
      updatedAt: now,
      messages: persistable,
    );

    final updated = await AiChatStorage.instance.saveSession(session);
    if (!mounted) return;
    setState(() {
      _savedSessions = updated;
    });
  }

  File? _resolveRefFile(String fileName) {
    final dir = _techImagesDir;
    if (dir == null || fileName.isEmpty) return null;
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _openApiKeySheet() async {
    final bundledKey = await AiSettingsStorage.instance.resolveBundledApiKey();
    if (!mounted) return;
    final updated = await showModalBottomSheet<AiSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AiSettingsModal(
        initial: _settings,
        hasBundledKey: bundledKey.isNotEmpty,
      ),
    );
    if (updated == null || !mounted) return;
    await AiSettingsStorage.instance.save(updated);
    final refreshed = await AiSettingsStorage.instance.load();
    if (!mounted) return;
    setState(() {
      _settings = refreshed;
    });
    _showSnack(
      refreshed.isUsingBundledKey
          ? 'Đã chuyển sang ${_shortModelName(refreshed.model)} (đã kết nối sẵn).'
          : refreshed.hasApiKey
              ? 'Đã lưu Gemini Key riêng (${_shortModelName(refreshed.model)}).'
              : 'Đã xóa API Key khỏi thiết bị.',
    );
  }

  Future<void> _openTechnologyPicker() async {
    if (_allTechnologies.isEmpty) {
      _showSnack(
        'Chưa có công nghệ nào được lưu. Hãy sang tab Công nghệ để lưu ảnh mẫu trước.',
        isError: true,
      );
      return;
    }

    final picked = await showModalBottomSheet<TechnologyItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TechnologyPickerSheet(
        items: _allTechnologies,
        imagesDir: _techImagesDir,
        selectedId: _selectedTech?.id,
      ),
    );

    if (picked == null || !mounted) return;
    setState(() {
      _selectedTech = picked;
      _initSelectedReferenceIndices();
    });
  }

  bool get _hasPendingOrderOrScreens =>
      _pendingOrderPaths.isNotEmpty ||
      _pendingTopScreenPaths.isNotEmpty ||
      _pendingBottomScreenPaths.isNotEmpty;

  bool get _hasAnyPendingPhotos =>
      _hasPendingOrderOrScreens || _pendingSetupPaths.isNotEmpty;

  List<String> _targetListForRole(AiAttachmentRole role) {
    switch (role) {
      case AiAttachmentRole.orderSheet:
        return _pendingOrderPaths;
      case AiAttachmentRole.topScreen:
        return _pendingTopScreenPaths;
      case AiAttachmentRole.bottomScreen:
        return _pendingBottomScreenPaths;
      case AiAttachmentRole.machineSetup:
      case AiAttachmentRole.referenceTech:
        return _pendingSetupPaths;
    }
  }

  String _roleSlotLabel(AiAttachmentRole role) {
    switch (role) {
      case AiAttachmentRole.orderSheet:
        return 'Đơn / Phiếu báo (Sau đổi)';
      case AiAttachmentRole.topScreen:
        return 'Màn hình TRÊN';
      case AiAttachmentRole.bottomScreen:
        return 'Màn hình DƯỚI';
      case AiAttachmentRole.machineSetup:
        return 'ảnh cài đặt máy';
      case AiAttachmentRole.referenceTech:
        return 'công nghệ chuẩn';
    }
  }

  Future<void> _capturePhotoForRole(
    AiAttachmentRole role, {
    bool autoCompare = false,
  }) async {
    final captured = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const TechCameraScreen(),
      ),
    );
    if (captured == null || captured.isEmpty || !mounted) return;
    setState(() {
      _targetListForRole(role).addAll(captured);
      if (role != AiAttachmentRole.machineSetup) {
        _orderBarExpanded = true;
      }
    });

    if (autoCompare && _settings.hasApiKey && _selectedTech != null) {
      await _sendMessage();
    }
  }

  Future<void> _pickGalleryForRole(
    AiAttachmentRole role, {
    bool autoCompare = false,
  }) async {
    final perm = await CameraPermissionService.requestPhotos();
    if (!mounted) return;
    if (perm == MediaPermissionResult.permanentlyDenied) {
      await CameraPermissionService.showOpenSettingsDialog(
        context,
        title: 'Cần quyền Thư viện ảnh',
        message:
            'Vui lòng bật quyền Ảnh trong Cài đặt iPhone để chọn ảnh đối chiếu AI.',
      );
      return;
    }

    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1800,
      );
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _targetListForRole(role).addAll(picked.map((x) => x.path));
        if (role != AiAttachmentRole.machineSetup) {
          _orderBarExpanded = true;
        }
      });
      if (autoCompare && _settings.hasApiKey && _selectedTech != null) {
        await _sendMessage();
      }
    } catch (_) {
      // Bỏ qua nếu người dùng hủy
    }
  }

  Future<void> _openSlotActionSheet(AiAttachmentRole role) async {
    final target = _targetListForRole(role);
    final slotTitle = _roleSlotLabel(role);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A2232) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(90),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Thêm ảnh: $slotTitle',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: CircleAvatar(
                  backgroundColor: AppTheme.aiGradient.colors.first.withAlpha(
                    28,
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    color: AppTheme.aiGradient.colors.first,
                  ),
                ),
                title: Text('Chụp ảnh $slotTitle'),
                subtitle: const Text('Mở Camera chụp trực tiếp ngoài máy'),
                onTap: () {
                  Navigator.pop(ctx);
                  _capturePhotoForRole(role);
                },
              ),
              const SizedBox(height: 4),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF439A94).withAlpha(28),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: Color(0xFF439A94),
                  ),
                ),
                title: const Text('Chọn ảnh từ Thư viện'),
                subtitle: const Text('Chọn một hoặc nhiều ảnh có sẵn'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickGalleryForRole(role);
                },
              ),
              if (target.isNotEmpty) ...[
                const SizedBox(height: 4),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFD65A5A).withAlpha(26),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFD65A5A),
                    ),
                  ),
                  title: Text('Xóa ${target.length} ảnh ở ô này'),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => target.clear());
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _captureSetupPhoto({bool autoCompare = false}) =>
      _capturePhotoForRole(
        AiAttachmentRole.machineSetup,
        autoCompare: autoCompare,
      );

  Future<void> _pickSetupPhotosFromGallery({bool autoCompare = false}) =>
      _pickGalleryForRole(
        AiAttachmentRole.machineSetup,
        autoCompare: autoCompare,
      );

  Future<List<AiChatAttachment>> _persistPendingGroup(
    List<String> rawPaths, {
    required AiAttachmentRole role,
    required String Function(int index) labelBuilder,
  }) async {
    final result = <AiChatAttachment>[];
    for (var i = 0; i < rawPaths.length; i++) {
      final saved = await AiChatStorage.instance.persistSetupImage(rawPaths[i]);
      result.add(
        AiChatAttachment(
          filePath: saved.filePath,
          fileName: saved.fileName.isNotEmpty
              ? saved.fileName
              : p.basename(saved.filePath),
          label: labelBuilder(i),
          isReference: false,
          role: role,
        ),
      );
    }
    return result;
  }

  List<AiChatAttachment> _collectReferenceAttachments() {
    final list = <AiChatAttachment>[];
    final tech = _selectedTech;
    if (tech == null) return list;

    final sortedIndices = _selectedRefPhotoIndices.toList()..sort();
    final selectedFileNames = <String>[];
    for (final idx in sortedIndices) {
      if (idx >= 0 && idx < tech.imageFileNames.length) {
        selectedFileNames.add(tech.imageFileNames[idx]);
      }
    }
    if (selectedFileNames.isEmpty) return list;

    // Chỉ bỏ qua ảnh chuẩn khi lượt đối chiếu gần nhất đã gửi đúng cùng công nghệ
    // và đúng bộ ảnh chuẩn đang chọn (nếu người dùng đổi ảnh chuẩn hoặc đổi công nghệ thì gửi lại).
    List<String>? lastSentRefNames;
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (!m.isUser || m.isError) continue;
      final refs = m.attachments.where((a) => a.isReference).toList();
      if (refs.isEmpty) continue;
      if (m.referenceTechName == tech.name) {
        lastSentRefNames = refs.map((a) => a.effectiveFileName).toList();
      }
      break;
    }

    if (lastSentRefNames != null &&
        listEquals(lastSentRefNames, selectedFileNames)) {
      return list;
    }

    for (final idx in sortedIndices) {
      if (idx < 0 || idx >= tech.imageFileNames.length) continue;
      final imgName = tech.imageFileNames[idx];
      final file = _resolveRefFile(imgName);
      if (file != null) {
        list.add(
          AiChatAttachment(
            filePath: file.path,
            fileName: imgName,
            label: 'CÔNG NGHỆ CHUẨN ĐÃ LƯU (${tech.name} - Ảnh ${idx + 1})',
            isReference: true,
            role: AiAttachmentRole.referenceTech,
          ),
        );
      }
    }
    return list;
  }

  Future<void> _sendMessage([String? presetText]) async {
    if (_isSending) return;
    FocusScope.of(context).unfocus();

    if (!_settings.hasApiKey) {
      _showSnack(
        'Vui lòng nhập Gemini API Key trước khi gửi câu hỏi cho AI.',
        isError: true,
      );
      await _openApiKeySheet();
      return;
    }

    final typedText = (presetText ?? _inputController.text).trim();
    if (typedText.isEmpty && !_hasAnyPendingPhotos) {
      _showSnack(
        'Hãy gắn ảnh Đơn / Màn hình Trên / Dưới hoặc nhập câu hỏi cần AI kiểm tra.',
        isError: true,
      );
      return;
    }

    HapticFeedback.lightImpact();
    final refAttachments = _collectReferenceAttachments();
    final orderAttachments = await _persistPendingGroup(
      _pendingOrderPaths,
      role: AiAttachmentRole.orderSheet,
      labelBuilder: (i) => 'ĐƠN / PHIẾU BÁO - MỤC SAU ĐỔI #${i + 1}',
    );
    final topAttachments = await _persistPendingGroup(
      _pendingTopScreenPaths,
      role: AiAttachmentRole.topScreen,
      labelBuilder: (i) =>
          'MÀN HÌNH ĐIỀU KHIỂN PHÍA TRÊN (Uster/Loepfe/Savio/VOS III) #${i + 1}',
    );
    final bottomAttachments = await _persistPendingGroup(
      _pendingBottomScreenPaths,
      role: AiAttachmentRole.bottomScreen,
      labelBuilder: (i) =>
          'MÀN HÌNH ĐIỀU KHIỂN PHÍA DƯỚI (Uster/Loepfe/Savio/VOS III) #${i + 1}',
    );
    final extraSetupAttachments = await _persistPendingGroup(
      _pendingSetupPaths,
      role: AiAttachmentRole.machineSetup,
      labelBuilder: (i) => 'ẢNH CHỤP CÀI ĐẶT THỰC TẾ #${i + 1}',
    );

    final attachments = <AiChatAttachment>[
      ...refAttachments,
      ...orderAttachments,
      ...topAttachments,
      ...bottomAttachments,
      ...extraSetupAttachments,
    ];

    final refCount = refAttachments.length;
    final orderCount = orderAttachments.length;
    final topCount = topAttachments.length;
    final bottomCount = bottomAttachments.length;
    final extraCount = extraSetupAttachments.length;

    String promptText;
    if (orderCount > 0 || topCount > 0 || bottomCount > 0) {
      promptText = GeminiVisionService.buildOrderAndScreensPrompt(
        technology: _selectedTech,
        referencePhotoCount: refCount > 0
            ? refCount
            : (_selectedTech != null ? _selectedRefPhotoIndices.length : 0),
        orderPhotoCount: orderCount,
        topScreenCount: topCount,
        bottomScreenCount: bottomCount,
        extraSetupCount: extraCount,
        extraQuestion: typedText,
      );
    } else if (_selectedTech != null && extraCount > 0) {
      promptText = GeminiVisionService.buildComparisonPrompt(
        technology: _selectedTech!,
        referencePhotoCount: refCount > 0
            ? refCount
            : _selectedRefPhotoIndices.length,
        setupPhotoCount: extraCount,
        extraQuestion: typedText,
      );
    } else if (typedText.isNotEmpty) {
      promptText = typedText;
    } else {
      promptText =
          'Đọc giúp tôi toàn bộ thông số, dải cọc, mã bài và trạng thái máy trong ảnh đính kèm.';
    }

    final userMsg = AiChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: promptText,
      timestamp: DateTime.now(),
      attachments: attachments,
      referenceTechName: _selectedTech?.name,
    );

    if (presetText == null) {
      _inputController.clear();
    }

    setState(() {
      _messages.add(userMsg);
      _pendingOrderPaths.clear();
      _pendingTopScreenPaths.clear();
      _pendingBottomScreenPaths.clear();
      _pendingSetupPaths.clear();
      _orderBarExpanded = false;
      _isSending = true;
    });
    _scrollToBottom();
    await _persistCurrentSession();

    try {
      final reply = await GeminiVisionService.instance.sendChat(
        settings: _settings,
        history: _messages,
        activeTechnology: _selectedTech,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          AiChatMessage(
            id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: reply,
            timestamp: DateTime.now(),
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
      await _persistCurrentSession();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          AiChatMessage(
            id: 'err_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: e.toString(),
            timestamp: DateTime.now(),
            isError: true,
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    }
  }

  void _startNewConversation() {
    setState(() {
      _currentSessionId = null;
      _currentSessionCreatedAt = null;
      _messages.clear();
      _pendingOrderPaths.clear();
      _pendingTopScreenPaths.clear();
      _pendingBottomScreenPaths.clear();
      _pendingSetupPaths.clear();
      _orderBarExpanded = true;
    });
  }

  Future<void> _openChatHistorySheet() async {
    final sessions = await AiChatStorage.instance.loadAllSessions();
    if (!mounted) return;
    setState(() {
      _savedSessions = sessions;
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ChatHistorySheet(
        sessions: _savedSessions,
        activeSessionId: _currentSessionId,
        onSelectSession: (session) {
          Navigator.pop(context);
          setState(() {
            _pendingSetupPaths.clear();
            _applySessionState(session, _allTechnologies);
          });
          _scrollToBottom();
        },
        onStartNew: () {
          Navigator.pop(context);
          _startNewConversation();
        },
        onDeleteSession: (sessionId) async {
          final remaining = await AiChatStorage.instance.deleteSession(
            sessionId,
          );
          if (!mounted) return;
          setState(() {
            _savedSessions = remaining;
            if (_currentSessionId == sessionId) {
              _currentSessionId = null;
              _currentSessionCreatedAt = null;
              _messages.clear();
            }
          });
        },
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? const Color(0xFFD14B4B) : const Color(0xFF2B6B68),
          content: Text(msg),
        ),
      );
  }

  void _openAttachmentGallery(List<AiChatAttachment> atts, int initialIndex) {
    final files = atts.map(_resolveAttachmentFileSync).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ZoomablePhotoGallery(
          title: atts[initialIndex].label,
          files: files,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  String _shortModelName(String modelId) {
    if (modelId.contains('3.5-flash-lite')) return '3.5 Lite';
    if (modelId.contains('3.5-flash')) return '3.5 Flash';
    if (modelId.contains('flash-latest')) return 'Flash Latest';
    if (modelId.contains('flash-lite-latest')) return 'Lite Latest';
    return modelId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? AppTheme.spec.darkTintSurface.withValues(alpha: 0.80)
        : Colors.white.withValues(alpha: 0.82);
    final borderColor = theme.colorScheme.outlineVariant;

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              titleSpacing: 8,
              title: Row(
                children: [
                  const Flexible(
                    child: Text(
                      'Trợ lý AI',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openApiKeySheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.aiGradient.colors.first.withAlpha(32),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _shortModelName(_settings.model),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.aiGradient.colors.first,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 14,
                            color: AppTheme.aiGradient.colors.first,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  key: const ValueKey('ai_history_button'),
                  tooltip: 'Lịch sử trò chuyện AI (${_savedSessions.length})',
                  onPressed: _openChatHistorySheet,
                  icon: const Icon(Icons.history_rounded),
                ),
                if (_messages.isNotEmpty)
                  IconButton(
                    tooltip: 'Cuộc trò chuyện mới (vẫn giữ lịch sử)',
                    onPressed: _isSending ? null : _startNewConversation,
                    icon: const Icon(Icons.add_comment_outlined),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    key: const ValueKey('ai_settings_button'),
                    tooltip: _settings.hasApiKey
                        ? 'Chọn mô hình AI'
                        : 'Cài đặt Gemini API Key',
                    onPressed: _openApiKeySheet,
                    style: !_settings.hasApiKey
                        ? IconButton.styleFrom(
                            backgroundColor: const Color(0xFFD65A5A)
                                .withAlpha(28),
                            foregroundColor: const Color(0xFFD65A5A),
                          )
                        : null,
                    icon: Icon(
                      _settings.hasApiKey
                          ? Icons.tune_rounded
                          : Icons.key_rounded,
                    ),
                  ),
                ),
              ],
            ),
            body: _isLoadingSettings
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      // Thanh ngữ cảnh: Công nghệ chuẩn đang dùng để đối chiếu
                      _buildReferenceTechBar(
                        theme: theme,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                      ),

                      // Thanh đối chiếu nhanh: Đơn (Sau đổi) + Màn hình TRÊN + Màn hình DƯỚI
                      _buildOrderAndScreensBar(
                        theme: theme,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                      ),

                      Expanded(
                        child: _messages.isEmpty
                            ? _buildWelcomeEmptyState(
                                theme: theme,
                                isDark: isDark,
                                cardBg: cardBg,
                                borderColor: borderColor,
                              )
                            : ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  8,
                                  14,
                                  16,
                                ),
                                itemCount:
                                    _messages.length + (_isSending ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == _messages.length) {
                                    return _AiTypingBubble(isDark: isDark);
                                  }
                                  final msg = _messages[index];
                                  return _AiMessageBubble(
                                    message: msg,
                                    isDark: isDark,
                                    resolveAttachment:
                                        _resolveAttachmentFileSync,
                                    onTapAttachment: (attIdx) =>
                                        _openAttachmentGallery(
                                          msg.attachments,
                                          attIdx,
                                        ),
                                    onCopy: () {
                                      Clipboard.setData(
                                        ClipboardData(text: msg.text),
                                      );
                                      _showSnack('Đã sao chép phản hồi AI.');
                                    },
                                  );
                                },
                              ),
                      ),

                      // Thanh soạn tin & gắn ảnh thực tế
                      _buildComposer(
                        theme: theme,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildReferenceTechBar({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final tech = _selectedTech;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: tech != null
                ? AppTheme.aiGradient.colors.first.withAlpha(90)
                : borderColor,
            width: 0.9,
          ),
        ),
        child: tech == null
            ? Row(
                children: [
                  Icon(
                    Icons.compare_rounded,
                    size: 18,
                    color: AppTheme.aiGradient.colors.first,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa chọn công nghệ mẫu để đối chiếu',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    key: const ValueKey('ai_pick_tech_button'),
                    onTap: _openTechnologyPicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppTheme.aiGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Chọn mẫu',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 16,
                        color: AppTheme.aiGradient.colors.first,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Mẫu chuẩn: ${tech.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _openTechnologyPicker,
                        child: Text(
                          'Đổi',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.aiGradient.colors.first,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedTech = null;
                            _selectedRefPhotoIndices.clear();
                          });
                        },
                        child: const Icon(Icons.close_rounded, size: 17),
                      ),
                    ],
                  ),
                  if (tech.imageFileNames.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: List.generate(tech.imageFileNames.length, (i) {
                        final selected = _selectedRefPhotoIndices.contains(i);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (selected &&
                                  _selectedRefPhotoIndices.length > 1) {
                                _selectedRefPhotoIndices.remove(i);
                              } else {
                                _selectedRefPhotoIndices.add(i);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppTheme.aiGradient.colors.first
                                        .withAlpha(30)
                                  : (isDark
                                        ? const Color(0xFF222B3E)
                                        : const Color(0xFFF3F5FA)),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? AppTheme.aiGradient.colors.first
                                    : borderColor,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              '${selected ? "✓ " : ""}Ảnh chuẩn ${i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? AppTheme.aiGradient.colors.first
                                    : theme.textTheme.bodySmall?.color,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildOrderAndScreensBar({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final totalOrderPhotos =
        _pendingOrderPaths.length +
        _pendingTopScreenPaths.length +
        _pendingBottomScreenPaths.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _hasPendingOrderOrScreens
                ? const Color(0xFF439A94).withAlpha(110)
                : borderColor,
            width: 0.9,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  setState(() => _orderBarExpanded = !_orderBarExpanded),
              child: Row(
                children: [
                  const Icon(
                    Icons.fact_check_outlined,
                    size: 16,
                    color: Color(0xFF439A94),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      totalOrderPhotos > 0
                          ? 'Đơn & 2 M.hình (Đơn ${_pendingOrderPaths.length} • Trên ${_pendingTopScreenPaths.length} • Dưới ${_pendingBottomScreenPaths.length})'
                          : 'Kiểm tra Đơn (Sau đổi) + 2 M.hình Trên/Dưới',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    _orderBarExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ],
              ),
            ),
            if (_orderBarExpanded) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _OrderPhotoSlotCard(
                      key: const ValueKey('slot_order_photo'),
                      title: 'Đơn',
                      subtitle: 'Sau đổi',
                      icon: Icons.description_outlined,
                      accent: const Color(0xFF4B84CC),
                      paths: _pendingOrderPaths,
                      isDark: isDark,
                      onTap: () =>
                          _openSlotActionSheet(AiAttachmentRole.orderSheet),
                      onClear: () => setState(() => _pendingOrderPaths.clear()),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _OrderPhotoSlotCard(
                      key: const ValueKey('slot_top_screen'),
                      title: 'M.hình TRÊN',
                      subtitle: 'Uster/Loepfe',
                      icon: Icons.monitor_outlined,
                      accent: AppTheme.aiGradient.colors.first,
                      paths: _pendingTopScreenPaths,
                      isDark: isDark,
                      onTap: () =>
                          _openSlotActionSheet(AiAttachmentRole.topScreen),
                      onClear: () =>
                          setState(() => _pendingTopScreenPaths.clear()),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _OrderPhotoSlotCard(
                      key: const ValueKey('slot_bottom_screen'),
                      title: 'M.hình DƯỚI',
                      subtitle: 'Savio/VOS',
                      icon: Icons.desktop_windows_outlined,
                      accent: const Color(0xFF439A94),
                      paths: _pendingBottomScreenPaths,
                      isDark: isDark,
                      onTap: () =>
                          _openSlotActionSheet(AiAttachmentRole.bottomScreen),
                      onClear: () =>
                          setState(() => _pendingBottomScreenPaths.clear()),
                    ),
                  ),
                ],
              ),
              if (_hasPendingOrderOrScreens) ...[
                const SizedBox(height: 8),
                GradientPillButton(
                  key: const ValueKey('quick_compare_order_button'),
                  label: 'Đối chiếu Đơn & 2 màn hình ngay',
                  icon: Icons.auto_awesome_rounded,
                  gradient: AppTheme.aiGradient,
                  compact: true,
                  onPressed: _isSending ? null : () => _sendMessage(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeEmptyState({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final tech = _selectedTech;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_settings.hasApiKey)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.aiGradient.colors.first.withAlpha(90),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: AppTheme.aiGradient,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.key_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Cài đặt Gemini API Key để dùng AI',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1. Mở Google AI Studio (aistudio.google.com) bằng Gmail và tạo API key miễn phí.\n'
                    '2. Nhấn "Nhập Gemini API Key" bên dưới để lưu riêng trên máy bạn.',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  GradientPillButton(
                    label: 'Nhập Gemini API Key',
                    icon: Icons.vpn_key_rounded,
                    gradient: AppTheme.aiGradient,
                    onPressed: _openApiKeySheet,
                  ),
                ],
              ),
            ),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor, width: 0.9),
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: AppTheme.aiGradient,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tech != null
                      ? 'Đối chiếu công nghệ "${tech.name}"'
                      : 'Trợ lý AI kiểm tra Đơn & Công nghệ',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  tech != null
                      ? 'Gắn ảnh Đơn, Màn hình TRÊN / DƯỚI ở trên hoặc chụp màn hình máy để AI đối chiếu khớp dải cọc, mã bài và trạng thái vận hành với "${tech.name}".'
                      : 'Gắn ảnh Đơn (mục Sau đổi) + Màn hình TRÊN + Màn hình DƯỚI ở trên để AI kiểm tra khớp dải cọc, mã bài (kể cả ký tự lách luật) và trạng thái máy.',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.42),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    GradientPillButton(
                      label: tech != null
                          ? 'Chụp ảnh máy & Đối chiếu'
                          : 'Chụp ảnh máy',
                      icon: Icons.camera_alt_rounded,
                      gradient: AppTheme.aiGradient,
                      compact: true,
                      onPressed: () =>
                          _captureSetupPhoto(autoCompare: tech != null),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickSetupPhotosFromGallery(
                        autoCompare: tech != null,
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 17),
                      label: const Text('Chọn từ thư viện'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Text(
            'Gợi ý hỏi nhanh:',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              'Đối chiếu Đơn (Sau đổi) với 2 màn hình Trên & Dưới',
              'Kiểm tra dải cọc, mã bài lách luật & mũi tên xanh',
              'Soi Loepfe: trạng thái Sản xuất / Xác định & Xơ màu',
              'Đọc toàn bộ thông số từ ảnh công nghệ chuẩn đang chọn',
            ].map(
              (prompt) => ActionChip(
                label: Text(
                  prompt,
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: _isSending ? null : () => _sendMessage(prompt),
              ),
            ).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final spec = AppTheme.spec;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      spec.darkTintSurface.withValues(alpha: 0.84),
                      spec.darkScaffoldBg.withValues(alpha: 0.90),
                    ]
                  : [
                      const Color.fromRGBO(255, 255, 255, 0.82),
                      spec.lightTintSurface.withValues(alpha: 0.78),
                    ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? const Color.fromRGBO(255, 255, 255, 0.16)
                    : const Color.fromRGBO(255, 255, 255, 0.92),
                width: 1.0,
              ),
            ),
          ),
          child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_pendingSetupPaths.isNotEmpty) ...[
              SizedBox(
                height: 62,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pendingSetupPaths.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final path = _pendingSetupPaths[index];
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedFileThumb(
                            file: File(path),
                            width: 58,
                            height: 58,
                            fallback: Container(
                              width: 58,
                              height: 58,
                              color: Colors.black12,
                              child: const Icon(Icons.image_outlined),
                            ),
                          ),
                        ),
                        Positioned(
                          top: -4,
                          right: -4,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _pendingSetupPaths.removeAt(index);
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.black87,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Chụp ảnh cài đặt máy',
                  visualDensity: VisualDensity.compact,
                  onPressed: _isSending ? null : () => _captureSetupPhoto(),
                  icon: Icon(
                    Icons.camera_alt_rounded,
                    color: AppTheme.aiGradient.colors.first,
                  ),
                ),
                IconButton(
                  tooltip: 'Chọn ảnh từ thư viện',
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      _isSending ? null : () => _pickSetupPhotosFromGallery(),
                  icon: const Icon(Icons.photo_library_outlined),
                ),
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai_input_field'),
                    controller: _inputController,
                    focusNode: _inputFocusNode,
                    maxLines: 4,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      hintText: _selectedTech != null
                          ? 'Ghi chú thêm hoặc bấm gửi đối chiếu...'
                          : 'Hỏi AI về thông số, tốc độ, máy...',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  key: const ValueKey('ai_send_button'),
                  onTap: _isSending ? null : () => _sendMessage(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: _isSending ? null : AppTheme.aiGradient,
                      color: _isSending ? Colors.grey.withAlpha(80) : null,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    ),
    );
  }
}

class _AiMessageBubble extends StatelessWidget {
  final AiChatMessage message;
  final bool isDark;
  final File Function(AiChatAttachment att) resolveAttachment;
  final ValueChanged<int> onTapAttachment;
  final VoidCallback onCopy;

  const _AiMessageBubble({
    required this.message,
    required this.isDark,
    required this.resolveAttachment,
    required this.onTapAttachment,
    required this.onCopy,
  });

  ({String label, Color color, IconData icon})? _detectVerdict(String text) {
    final norm = VietnameseSearch.normalize(text);
    if (norm.contains('co sai lech') ||
        norm.contains('khong khop') ||
        norm.contains('bi lech') ||
        norm.contains('nham may') ||
        norm.contains('lech may')) {
      return (
        label: 'Phát hiện sai lệch cần chỉnh',
        color: const Color(0xFFCC6852),
        icon: Icons.warning_amber_rounded,
      );
    }
    if (norm.contains('chua du ro') || norm.contains('thieu du lieu')) {
      return (
        label: 'Ảnh chưa đủ rõ để đọc hết',
        color: const Color(0xFFC49250),
        icon: Icons.center_focus_weak_rounded,
      );
    }
    if (norm.contains('ket luan nhanh') && norm.contains('khop')) {
      return (
        label: 'Thông số KHỚP với mẫu chuẩn',
        color: const Color(0xFF3E947A),
        icon: Icons.check_circle_outline_rounded,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 310),
          margin: const EdgeInsets.only(bottom: 10, left: 40),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: AppTheme.aiGradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color.fromRGBO(255, 255, 255, 0.30),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.aiGradient.colors.first.withValues(
                  alpha: isDark ? 0.28 : 0.18,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(message.attachments.length, (i) {
                    final att = message.attachments[i];
                    return GestureDetector(
                      onTap: () => onTapAttachment(i),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: CachedFileThumb(
                              file: resolveAttachment(att),
                              width: 72,
                              height: 72,
                              fallback: Container(
                                width: 72,
                                height: 72,
                                color: Colors.white24,
                                child: const Icon(
                                  Icons.image_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 3,
                            bottom: 3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                att.role.shortBadge,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                message.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final verdict = message.isError ? null : _detectVerdict(message.text);
    final errorFill = isDark
        ? const Color(0xFF2E1A1E)
        : const Color(0xFFFEF2F2);
    final errorBorder = const Color(0xFFD65A5A).withAlpha(110);

    final bubbleBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              message.isError
                  ? Icons.error_outline_rounded
                  : Icons.auto_awesome_rounded,
              size: 15,
              color: message.isError
                  ? const Color(0xFFD65A5A)
                  : AppTheme.aiGradient.colors.first,
            ),
            const SizedBox(width: 5),
            Text(
              message.isError ? 'Không thể kết nối AI' : 'YIDOAN AI',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: message.isError
                    ? const Color(0xFFD65A5A)
                    : AppTheme.aiGradient.colors.first,
              ),
            ),
            const Spacer(),
            if (!message.isError)
              GestureDetector(
                onTap: onCopy,
                child: Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: theme.textTheme.bodySmall?.color,
                ),
              ),
          ],
        ),
        if (verdict != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: verdict.color.withAlpha(isDark ? 45 : 24),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: verdict.color.withAlpha(110)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(verdict.icon, size: 15, color: verdict.color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    verdict.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: verdict.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        AiResponseView(
          text: message.text,
          isError: message.isError,
        ),
      ],
    );

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: message.isError
            ? Container(
                margin: const EdgeInsets.only(bottom: 12, right: 24),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: errorFill,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: errorBorder, width: 0.9),
                ),
                child: bubbleBody,
              )
            : LiquidGlassSurface(
                margin: const EdgeInsets.only(bottom: 12, right: 24),
                padding: const EdgeInsets.all(13),
                borderRadius: 20,
                tintColor: AppTheme.aiGradient.colors.first,
                child: bubbleBody,
              ),
      ),
    );
  }
}
