import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../models/ai_chat_message.dart';
import '../models/ai_tech_reference.dart';
import '../models/clearer_tech.dart';
import '../models/technology_item.dart';
import '../services/ai_chat_storage.dart';
import '../services/ai_settings_storage.dart';
import '../services/camera_permission_service.dart';
import '../services/clearer_tech_storage.dart';
import '../services/gemini_vision_service.dart';
import '../services/technology_storage.dart';
import '../theme/app_theme.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/ai_response_view.dart';
import '../widgets/cached_file_thumb.dart';
import '../widgets/app_surface.dart';
import '../widgets/modern_controls.dart';
import '../widgets/motion.dart';
import '../widgets/zoomable_photo_gallery.dart';
import 'tech_camera_screen.dart';
import '../widgets/vivid.dart';

part 'ai_chat_sheets.dart';

/// Màn hình Chat AI (Google Gemini Vision) giúp đối chiếu:
/// 1. **Công nghệ mẫu đã lưu (CN)** với ảnh chụp cài đặt thực tế;
/// 2. **Đơn / Phiếu báo (mục Sau đổi)** với **2 màn hình Trên & Dưới** (Uster / Loepfe / Savio / VOS III).
class AiChatScreen extends StatefulWidget {
  final TechnologyItem? initialTechnology;
  final Directory? initialTechImagesDir;

  /// `true` khi nằm trong tab Kiểm máy (không có nút quay lại).
  final bool embedded;

  @visibleForTesting
  final List<TechnologyItem>? initialAvailableTechnologies;
  @visibleForTesting
  final List<String>? initialPendingSetupPaths;

  const AiChatScreen({
    super.key,
    this.initialTechnology,
    this.initialTechImagesDir,
    this.embedded = false,
    this.initialAvailableTechnologies,
    this.initialPendingSetupPaths,
  });

  @override
  State<AiChatScreen> createState() => AiChatScreenState();
}

class AiChatScreenState extends State<AiChatScreen> {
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
  final Map<String, GlobalKey> _messageKeys = {};
  final ImagePicker _imagePicker = ImagePicker();

  AiSettings _settings = const AiSettings();
  bool _isLoadingSettings = true;
  bool _isSending = false;

  /// Cuộc trò chuyện đang chờ AI trả lời (có thể khác cuộc đang xem).
  String? _sendingSessionId;
  late final Future<void> _ready;

  TechnologyItem? _selectedTech;

  /// Công nghệ từ kho Excel đang dùng để so. Chỉ dùng một trong hai loại mẫu.
  AiTechReference? _selectedTable;
  Directory? _techImagesDir;
  Directory? _chatImagesDir;
  List<TechnologyItem> _allTechnologies = const [];
  final Set<int> _selectedRefPhotoIndices = {};

  String? _currentSessionId;
  DateTime? _currentSessionCreatedAt;
  List<AiChatSession> _savedSessions = const [];
  final List<String> _pendingSetupPaths = [];
  final List<AiChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _selectedTech = widget.initialTechnology;
    _techImagesDir = widget.initialTechImagesDir;
    if (widget.initialPendingSetupPaths != null) {
      _pendingSetupPaths.addAll(widget.initialPendingSetupPaths!);
    }
    _initSelectedReferenceIndices();
    _ready = _bootstrap();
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
    final count =
        tech.imageFileNames.length > 3 ? 3 : tech.imageFileNames.length;
    for (var i = 0; i < count; i++) {
      _selectedRefPhotoIndices.add(i);
    }
  }

  Future<void> _bootstrap() async {
    final settingsFuture = AiSettingsStorage.instance.load();
    final sessionsFuture = AiChatStorage.instance.loadAllSessions().catchError(
          (Object _) => <AiChatSession>[],
        );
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
        widget.initialPendingSetupPaths?.isNotEmpty ?? false;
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
        _applySessionState(
          initialSession,
          initialTechs,
          keepTechnology: widget.initialTechnology != null,
        );
      }
    });

    if (widget.initialAvailableTechnologies == null) {
      try {
        final dir =
            _techImagesDir ?? await TechnologyStorage.instance.getImagesDir();
        final techs = await TechnologyStorage.instance.loadAll();
        if (!mounted) return;
        setState(() {
          _techImagesDir = dir;
          _allTechnologies = techs;
          if (initialSession != null &&
              _currentSessionId == initialSession.id &&
              _selectedTech == null &&
              _selectedTable == null) {
            _selectTechnologyOf(initialSession, techs);
          }
        });
      } catch (_) {}
    }
  }

  /// Nạp lại công nghệ và lịch sử khi quay lại tab, giữ nguyên cuộc kiểm đang mở.
  Future<void> reloadData() async {
    if (_isLoadingSettings || _isSending) return;
    try {
      final settings = await AiSettingsStorage.instance.load();
      final dir = await TechnologyStorage.instance.getImagesDir();
      final techs = await TechnologyStorage.instance.loadAll();
      final sessions = await AiChatStorage.instance.loadAllSessions();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _techImagesDir = dir;
        _allTechnologies = techs;
        _savedSessions = sessions;
        // Cuộc đang mở có thể vừa được hỏi tiếp từ màn hình ảnh công nghệ.
        final stored =
            sessions.where((s) => s.id == _currentSessionId).firstOrNull;
        if (!_isSending &&
            stored != null &&
            stored.messages.length >
                _messages.where((m) => !m.isError).length) {
          _messages
            ..clear()
            ..addAll(stored.messages);
        }
        final selected = _selectedTech;
        if (selected == null) return;
        final fresh = techs.where((t) => t.id == selected.id).firstOrNull;
        if (fresh == null ||
            !listEquals(fresh.imageFileNames, selected.imageFileNames)) {
          _selectedTech = fresh;
          _initSelectedReferenceIndices();
        } else {
          _selectedTech = fresh;
        }
      });
    } catch (_) {
      // Giữ dữ liệu đang có nếu chưa đọc lại được.
    }
  }

  void _applySessionState(
    AiChatSession session,
    List<TechnologyItem> availableTechs, {
    bool keepTechnology = false,
  }) {
    _currentSessionId = session.id;
    _currentSessionCreatedAt = session.createdAt;
    _messages
      ..clear()
      ..addAll(session.messages);

    if (!keepTechnology) _selectTechnologyOf(session, availableTechs);
  }

  /// Chọn đúng mẫu chuẩn của cuộc trò chuyện; không có thì bỏ chọn để không so
  /// nhầm với mẫu của cuộc trước.
  void _selectTechnologyOf(
    AiChatSession session,
    List<TechnologyItem> availableTechs,
  ) {
    _selectedTech =
        availableTechs.where((t) => t.id == session.technologyId).firstOrNull;
    _selectedTable = session.technologyId != null
        ? null
        : session.messages
            .map((m) => m.techTable)
            .whereType<AiTechReference>()
            .lastOrNull;
    _initSelectedReferenceIndices();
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

  Future<void> _persistSession({
    required String id,
    required DateTime createdAt,
    required List<AiChatMessage> messages,
    required TechnologyItem? technology,
    required AiTechReference? techTable,
    bool onlyIfExists = false,
  }) async {
    if (messages.isEmpty) return;
    final technologyName = technology?.name ?? techTable?.name;
    final meta = AiChatSession.inferMetadata(
      messages: messages,
      technologyName: technologyName,
    );
    final session = AiChatSession(
      id: id,
      title: AiChatSession.buildTitle(
        technologyName: technologyName,
        machineLabel: meta.machineLabel,
        messages: messages,
      ),
      technologyId: technology?.id,
      technologyName: technologyName,
      machineLabel: meta.machineLabel,
      verdict: meta.verdict,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      messages: messages,
    );

    try {
      final updated = await AiChatStorage.instance.saveSession(
        session,
        onlyIfExists: onlyIfExists,
      );
      if (mounted) setState(() => _savedSessions = updated);
    } catch (_) {
      if (mounted) {
        _showSnack(
          'Chưa lưu được lịch sử kiểm máy. Kiểm tra dung lượng trống của máy.',
          isError: true,
        );
      }
    }
  }

  File? _resolveRefFile(String fileName) {
    final dir = _techImagesDir;
    if (dir == null || fileName.isEmpty) return null;
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  /// Đưa đầu câu trả lời cuối lên trên cùng để đọc từ kết luận xuống, không
  /// phải lướt ngược từ cuối.
  void _scrollToLastReply({int tries = 3}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final reply = _messages.where((m) => !m.isUser).lastOrNull;
      final target = _messageKeys[reply?.id]?.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: Motion.of(context, Motion.enter),
          curve: Motion.curve,
        );
        return;
      }
      // Câu trả lời nằm xa nên chưa được dựng: xuống cuối rồi tìm lại.
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      if (tries > 0) _scrollToLastReply(tries: tries - 1);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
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
    final picked = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ReferencePickerSheet(
        photoItems: _allTechnologies,
        imagesDir: _techImagesDir,
        selectedId: _selectedTech?.id,
        selectedTable: _selectedTable,
      ),
    );

    if (picked == null || !mounted) return;
    setState(() {
      _selectedTech = picked is TechnologyItem ? picked : null;
      _selectedTable = picked is AiTechReference ? picked : null;
      _initSelectedReferenceIndices();
    });
  }

  bool get _hasReference => _selectedTech != null || _selectedTable != null;

  /// Thêm ảnh vào khay chờ gửi. Không cần phân loại, AI tự nhận ra Đơn, màn
  /// hình trên hay dưới.
  Future<void> _addPhotos(
    List<String> paths, {
    required bool autoCompare,
  }) async {
    if (paths.isEmpty || !mounted) return;
    setState(() => _pendingSetupPaths.addAll(paths));
    if (autoCompare && _settings.hasApiKey && _hasReference) {
      await _sendMessage();
    }
  }

  Future<void> _captureSetupPhoto({bool autoCompare = false}) async {
    final captured = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const TechCameraScreen(),
      ),
    );
    await _addPhotos(captured ?? const [], autoCompare: autoCompare);
  }

  Future<void> _pickSetupPhotosFromGallery({bool autoCompare = false}) async {
    final perm = await CameraPermissionService.requestPhotos();
    if (!mounted) return;
    if (perm == MediaPermissionResult.permanentlyDenied) {
      await CameraPermissionService.showOpenSettingsDialog(
        context,
        title: 'Cần quyền Thư viện ảnh',
        message:
            'Vui lòng bật quyền Ảnh trong Cài đặt điện thoại để chọn ảnh đối chiếu AI.',
      );
      return;
    }

    final List<String> paths;
    try {
      final picked = await _imagePicker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1800,
      );
      paths = [for (final x in picked) x.path];
    } catch (_) {
      return; // Người dùng hủy chọn ảnh
    }
    await _addPhotos(paths, autoCompare: autoCompare);
  }

  Future<List<AiChatAttachment>> _persistPhotos(List<String> paths) async {
    final result = <AiChatAttachment>[];
    for (final (i, path) in paths.indexed) {
      final saved = await AiChatStorage.instance.persistSetupImage(path);
      result.add(
        AiChatAttachment(
          filePath: saved.filePath,
          fileName: saved.fileName.isNotEmpty
              ? saved.fileName
              : p.basename(saved.filePath),
          label: 'ẢNH CHỤP #${i + 1}',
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
    if (typedText.isEmpty && _pendingSetupPaths.isEmpty) {
      _showSnack(
        'Hãy thêm ảnh hoặc nhập câu hỏi cần AI kiểm tra.',
        isError: true,
      );
      return;
    }

    HapticFeedback.lightImpact();
    // Khóa ngay từ đây: chép ảnh mất một lúc, bấm lần nữa sẽ gửi trùng.
    final sessionBefore = _currentSessionId;
    setState(() {
      _isSending = true;
      _sendingSessionId = sessionBefore;
    });
    final refAttachments = _collectReferenceAttachments();
    final sentPaths = List.of(_pendingSetupPaths);
    final photos = await _persistPhotos(sentPaths);
    final attachments = [...refAttachments, ...photos];
    final techTable = _selectedTable;
    final promptText = photos.isEmpty
        ? typedText
        : GeminiVisionService.buildPhotoPrompt(
            technology: _selectedTech,
            techTable: techTable,
            photoCount: photos.length,
            question: typedText,
          );

    if (!mounted) return;
    if (_currentSessionId != sessionBefore) {
      // Người dùng đã chuyển sang cuộc khác trong lúc chép ảnh.
      setState(() => _isSending = false);
      return;
    }

    final userMsg = AiChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: promptText,
      timestamp: DateTime.now(),
      attachments: attachments,
      referenceTechName: _selectedTech?.name ?? techTable?.name,
      // Có ảnh mới thì luôn gửi kèm bảng; hỏi tiếp thì AI đã có ở lượt trước.
      techTable:
          photos.isNotEmpty || techTable != _lastSentTable ? techTable : null,
    );

    if (presetText == null) {
      _inputController.clear();
    }

    setState(() {
      _messages.add(userMsg);
      // Ảnh vừa thêm trong lúc chép thì giữ lại cho lần gửi sau.
      sentPaths.forEach(_pendingSetupPaths.remove);
      _currentSessionId ??= 'chat_${userMsg.timestamp.microsecondsSinceEpoch}';
      _currentSessionCreatedAt ??= userMsg.timestamp;
      _sendingSessionId = _currentSessionId;
    });
    await _requestReply();
  }

  AiTechReference? get _lastSentTable =>
      _messages.map((m) => m.techTable).whereType<AiTechReference>().lastOrNull;

  /// Câu hỏi cuối chưa được trả lời (lỗi mạng, thoát app giữa chừng).
  bool get _canResend =>
      !_isSending &&
      (_messages.where((m) => !m.isError).lastOrNull?.isUser ?? false);

  Future<void> _resend() async {
    if (!_canResend) return;
    if (!_settings.hasApiKey) {
      await _openApiKeySheet();
      return;
    }
    setState(() {
      _messages.removeWhere((m) => m.isError);
      _isSending = true;
      _sendingSessionId = _currentSessionId;
    });
    await _requestReply();
  }

  /// Hỏi AI cho cuộc đang mở. Trong lúc chờ người dùng có thể chuyển cuộc hoặc
  /// thoát màn hình, nên câu trả lời luôn được ghi vào đúng cuộc đã hỏi.
  Future<void> _requestReply() async {
    final sessionId = _currentSessionId!;
    final createdAt = _currentSessionCreatedAt ?? DateTime.now();
    final technology = _selectedTech;
    final techTable = _selectedTable;
    final conversation = _messages.where((m) => !m.isError).toList();
    bool isShowing() => mounted && _currentSessionId == sessionId;

    _scrollToBottom();
    await _persistSession(
      id: sessionId,
      createdAt: createdAt,
      messages: conversation,
      technology: technology,
      techTable: techTable,
    );

    AiChatMessage result;
    try {
      final reply = await GeminiVisionService.instance.sendChat(
        settings: _settings,
        history: conversation,
        activeTechnology: technology,
      );
      result = AiChatMessage(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: reply,
        timestamp: DateTime.now(),
      );
    } catch (e) {
      result = AiChatMessage(
        id: 'err_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: e.toString(),
        timestamp: DateTime.now(),
        isError: true,
      );
    }

    final showing = isShowing();
    if (mounted) {
      setState(() {
        _isSending = false;
        _sendingSessionId = null;
        if (showing) _messages.add(result);
      });
      if (showing) {
        _scrollToLastReply();
        _buzzFor(result);
      }
    }
    if (result.isError) {
      if (mounted && !showing) {
        _showSnack(
          'AI chưa trả lời được cuộc kiểm trước. Mở lại trong lịch sử để gửi lại.',
          isError: true,
        );
      }
      return;
    }
    await _persistSession(
      id: sessionId,
      createdAt: createdAt,
      messages: [...conversation, result],
      technology: technology,
      techTable: techTable,
      onlyIfExists: !showing,
    );
    if (mounted && !showing) {
      _showSnack('Cuộc kiểm trước đã có kết quả trong lịch sử.');
    }
  }

  /// Rung khác nhau để biết kết quả khi chưa kịp nhìn màn hình.
  void _buzzFor(AiChatMessage reply) {
    if (reply.isError) {
      HapticFeedback.vibrate();
      return;
    }
    switch (AiSessionVerdict.fromAiText(reply.text)) {
      case AiSessionVerdict.matched:
        HapticFeedback.lightImpact();
      case AiSessionVerdict.mismatch:
        HapticFeedback.heavyImpact();
      case AiSessionVerdict.unclear:
        HapticFeedback.mediumImpact();
      case AiSessionVerdict.info:
        HapticFeedback.selectionClick();
    }
  }

  void _startNewConversation() {
    setState(() {
      _currentSessionId = null;
      _currentSessionCreatedAt = null;
      _messages.clear();
      _pendingSetupPaths.clear();
    });
  }

  /// Mở lịch sử hôm nay đã lọc theo [verdict] (bấm từ Trang chủ).
  Future<void> openTodayHistory(AiSessionVerdict verdict) async {
    await _ready;
    if (mounted) await _openChatHistorySheet(verdict: verdict);
  }

  Future<void> _openChatHistorySheet({AiSessionVerdict? verdict}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    List<AiChatSession> sessions;
    try {
      sessions = await AiChatStorage.instance.loadAllSessions();
    } catch (_) {
      sessions = _savedSessions;
    }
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
        initialVerdict: verdict,
        onSelectSession: (session) {
          Navigator.pop(context);
          setState(() {
            _pendingSetupPaths.clear();
            _applySessionState(session, _allTechnologies);
          });
          _scrollToLastReply();
        },
        onStartNew: () {
          Navigator.pop(context);
          _startNewConversation();
        },
        onDeleteSession: (sessionId) async {
          final List<AiChatSession> remaining;
          try {
            remaining = await AiChatStorage.instance.deleteSession(sessionId);
          } catch (_) {
            if (mounted) {
              _showSnack('Chưa xóa được. Vui lòng thử lại.', isError: true);
            }
            return false;
          }
          if (!mounted) return true;
          setState(() {
            _savedSessions = remaining;
            if (_currentSessionId == sessionId) {
              _currentSessionId = null;
              _currentSessionCreatedAt = null;
              _messages.clear();
            }
          });
          return true;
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
              isError ? const Color(0xFFD6402F) : const Color(0xFF08694D),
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
    final cardBg = AppTheme.fillOf(isDark);
    final borderColor = AppTheme.lineOf(isDark);

    return AdaptivePhoneFrame(
      child: AmbientBackdrop(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: vividAppBar(
              context,
              titleSpacing: widget.embedded ? 20 : 0,
              automaticallyImplyLeading: !widget.embedded,
              title: const Text('Kiểm máy'),
              actions: [
                RoundIconButton(
                  key: const ValueKey('ai_settings_button'),
                  icon: _settings.hasApiKey
                      ? Icons.tune_rounded
                      : Icons.key_rounded,
                  tooltip: _settings.hasApiKey
                      ? 'Chọn mô hình AI (đang dùng ${_shortModelName(_settings.model)})'
                      : 'Cài đặt Gemini API Key',
                  onPressed: _openApiKeySheet,
                ),
                const SizedBox(width: 4),
                RoundIconButton(
                  key: const ValueKey('ai_history_button'),
                  icon: Icons.history_rounded,
                  tooltip: 'Lịch sử kiểm máy (${_savedSessions.length})',
                  onPressed: _openChatHistorySheet,
                ),
                if (_messages.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  RoundIconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Kiểm máy mới (vẫn giữ lịch sử)',
                    primary: true,
                    onPressed: _startNewConversation,
                  ),
                ],
                const SizedBox(width: 16),
              ],
            ),
            body: _isLoadingSettings
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(
                    builder: (context, constraints) => _buildBody(
                      theme: theme,
                      isDark: isDark,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      compact: constraints.maxHeight < kCompactBodyHeight,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required bool compact,
  }) {
    final setupBars = [
      // Thanh ngữ cảnh: Công nghệ chuẩn đang dùng để đối chiếu
      _buildReferenceTechBar(
        theme: theme,
        isDark: isDark,
        cardBg: cardBg,
        borderColor: borderColor,
      ),
      if (compact && _pendingSetupPaths.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: _buildPendingSetupStrip(),
        ),
    ];
    // Bàn phím mở hoặc xoay ngang: các thanh trên cuộn cùng nội dung để ô nhập
    // luôn nằm trong màn hình.
    // Đang đọc kết quả mà chưa chọn công nghệ thì thanh chọn cũng cuộn theo,
    // nhường chỗ cho câu trả lời.
    final barsScroll = compact || (_messages.isNotEmpty && !_hasReference);
    final scrollingBars = barsScroll ? setupBars : const <Widget>[];
    final showTyping = _isSending && _sendingSessionId == _currentSessionId;

    return Column(
      children: [
        if (!barsScroll) ...setupBars,
        Expanded(
          key: const ValueKey('ai_messages_area'),
          child: _messages.isEmpty
              ? SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...scrollingBars,
                      _buildWelcomeEmptyState(
                        theme: theme,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                      ),
                    ],
                  ),
                )
              : ListView(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    ...scrollingBars,
                    for (final msg in _messages)
                      Padding(
                        key: _messageKeys.putIfAbsent(msg.id, GlobalKey.new),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: FadeSlideIn(
                          // Chỉ tin vừa đến mới trượt vào, mở lịch sử thì không.
                          enabled: DateTime.now().difference(msg.timestamp) <
                              const Duration(seconds: 2),
                          child: _AiMessageBubble(
                            message: msg,
                            isDark: isDark,
                            resolveAttachment: _resolveAttachmentFileSync,
                            onTapAttachment: (attIdx) =>
                                _openAttachmentGallery(msg.attachments, attIdx),
                            onCopy: () {
                              Clipboard.setData(ClipboardData(text: msg.text));
                              _showSnack('Đã sao chép phản hồi AI.');
                            },
                          ),
                        ),
                      ),
                    if (showTyping)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: _AiTypingBubble(),
                      ),
                    if (_canResend)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: GradientPillButton(
                            key: const ValueKey('ai_resend_button'),
                            label: 'Gửi lại',
                            icon: Icons.refresh_rounded,
                            gradient: SectionStyle.of(context).gradient,
                            compact: true,
                            onPressed: _resend,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        // Thanh soạn tin & gắn ảnh thực tế
        KeyedSubtree(
          key: const ValueKey('ai_composer'),
          child: _buildComposer(isDark: isDark, compact: compact),
        ),
      ],
    );
  }

  Widget _buildReferenceTechBar({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final tech = _selectedTech;
    final table = _selectedTable;
    final hasReference = _hasReference;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: hasReference
                ? SectionStyle.of(context).tint.withAlpha(90)
                : borderColor,
            width: 0.9,
          ),
        ),
        child: !hasReference
            ? Row(
                children: [
                  Icon(
                    Icons.compare_rounded,
                    size: 18,
                    color: SectionStyle.of(context).tint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chọn công nghệ để AI so với ảnh máy',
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
                        gradient: SectionStyle.of(context).gradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Chọn',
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
                        color: SectionStyle.of(context).tint,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Mẫu chuẩn: ${tech?.name ?? table!.name}',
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
                            color: SectionStyle.of(context).tint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedTech = null;
                            _selectedTable = null;
                            _selectedRefPhotoIndices.clear();
                          });
                        },
                        child: const Icon(Icons.close_rounded, size: 17),
                      ),
                    ],
                  ),
                  if (table != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 22, top: 2),
                      child: Text(
                        '${table.source}. Chụp màn hình máy để AI so.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  if (tech != null && tech.imageFileNames.isNotEmpty) ...[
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
                                  ? SectionStyle.of(context).tint.withAlpha(30)
                                  : AppTheme.fillOf(isDark),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? SectionStyle.of(context).tint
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
                                    ? SectionStyle.of(context).tint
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

  Widget _buildWelcomeEmptyState({
    required ThemeData theme,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
  }) {
    final referenceName = _selectedTech?.name ?? _selectedTable?.name;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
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
                  color: SectionStyle.of(context).tint.withAlpha(90),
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
                          gradient: SectionStyle.of(context).gradient,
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
                    gradient: SectionStyle.of(context).gradient,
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
                    gradient: SectionStyle.of(context).gradient,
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
                  referenceName != null
                      ? 'Đối chiếu công nghệ "$referenceName"'
                      : 'Gửi ảnh, AI tự xem',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  referenceName != null
                      ? 'Chụp Đơn và các màn hình máy. AI tự nhận ra từng ảnh rồi so với "$referenceName".'
                      : 'Gửi chung ảnh Đơn, màn hình trên, màn hình dưới, thứ tự nào cũng được. AI tự nhận ra từng ảnh rồi so dải cọc, mã bài và trạng thái máy.',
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
                      label: referenceName != null
                          ? 'Chụp ảnh máy & Đối chiếu'
                          : 'Chụp ảnh máy',
                      icon: Icons.camera_alt_rounded,
                      gradient: SectionStyle.of(context).gradient,
                      compact: true,
                      onPressed: () => _captureSetupPhoto(
                          autoCompare: referenceName != null),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickSetupPhotosFromGallery(
                        autoCompare: referenceName != null,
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
            ]
                .map(
                  (prompt) => ActionChip(
                    label: Text(
                      prompt,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: _isSending ? null : () => _sendMessage(prompt),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingSetupStrip() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_pendingSetupPaths.length} ảnh, bấm gửi để AI tự xem',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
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
      ],
    );
  }

  Widget _buildComposer({required bool isDark, required bool compact}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.night : AppTheme.paper,
        border: Border(top: BorderSide(color: AppTheme.lineOf(isDark))),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact && _pendingSetupPaths.isNotEmpty) ...[
                _buildPendingSetupStrip(),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Chụp ảnh cài đặt máy',
                    onPressed: _isSending ? null : () => _captureSetupPhoto(),
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(46),
                      backgroundColor: AppTheme.thread,
                      foregroundColor: AppTheme.ink,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusControl),
                      ),
                    ),
                    icon: const Icon(Icons.photo_camera_outlined),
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
                      maxLines: compact ? 2 : 4,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        hintText: _hasReference
                            ? 'Ghi chú thêm rồi bấm gửi'
                            : 'Hỏi thêm về máy này',
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    key: const ValueKey('ai_send_button'),
                    onTap: _isSending ? null : () => _sendMessage(),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: _isSending
                            ? null
                            : SectionStyle.of(context).gradient,
                        color: _isSending ? Colors.grey.withAlpha(80) : null,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusControl),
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
            gradient: SectionStyle.of(context).gradient,
            borderRadius: BorderRadius.circular(20),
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

    final verdict =
        message.isError ? null : AiSessionVerdict.fromAiText(message.text);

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
                  ? AppTone.bad(isDark).fg
                  : SectionStyle.of(context).tint,
            ),
            const SizedBox(width: 5),
            Text(
              message.isError ? 'Không thể kết nối AI' : 'YIDOAN AI',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: message.isError
                    ? AppTone.bad(isDark).fg
                    : SectionStyle.of(context).tint,
              ),
            ),
            const Spacer(),
            if (!message.isError)
              IconButton(
                key: const ValueKey('ai_copy_reply'),
                tooltip: 'Sao chép câu trả lời',
                onPressed: onCopy,
                icon: Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: theme.textTheme.bodySmall?.color,
                ),
              ),
          ],
        ),
        if (verdict != null && verdict != AiSessionVerdict.info) ...[
          const SizedBox(height: 10),
          PopOnChange(
            trigger: message.id,
            from: 0.94,
            child: _VerdictBanner(verdict: verdict),
          ),
        ],
        const SizedBox(height: 8),
        AiResponseView(
          text: message.text,
          isError: message.isError,
        ),
      ],
    );

    if (!message.isError) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: bubbleBody,
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTone.bad(isDark).bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: bubbleBody,
    );
  }
}

/// Kết luận của lần kiểm, to và rõ để đọc nhanh cạnh máy.
class _VerdictBanner extends StatelessWidget {
  final AiSessionVerdict verdict;

  const _VerdictBanner({required this.verdict});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (tone, icon, title, detail) = switch (verdict) {
      AiSessionVerdict.mismatch => (
          AppTone.bad(isDark),
          Icons.close_rounded,
          'Có sai lệch',
          'Xem chỗ cần chỉnh bên dưới rồi chụp lại.',
        ),
      AiSessionVerdict.matched => (
          AppTone.ok(isDark),
          Icons.check_rounded,
          'Khớp',
          'AI không thấy điểm lệch nào.',
        ),
      _ => (
          AppTone.warn(isDark),
          Icons.priority_high_rounded,
          'Chưa đủ rõ',
          'Chụp lại ảnh rõ hơn hoặc bổ sung ảnh còn thiếu.',
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: tone.fg, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: tone.bg),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tone.fg,
                    fontSize: 23,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    color: AppTheme.inkOf(isDark),
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
