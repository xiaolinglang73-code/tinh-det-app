import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/ai_chat_message.dart';
import '../models/technology_item.dart';
import 'ai_chat_storage.dart';

typedef GeminiPostOverride = Future<({int statusCode, String body})> Function(
  Uri uri,
  Map<String, String> headers,
  String jsonBody,
);

List<String> _encodeBase64BatchIsolate(List<Uint8List> chunks) {
  return chunks.map(base64Encode).toList(growable: false);
}

String _encodeJsonBodyIsolate(Map<String, dynamic> body) {
  return jsonEncode(body);
}

/// Ngoại lệ thân thiện tiếng Việt cho giao tiếp Gemini Vision API.
class GeminiApiException implements Exception {
  final String message;

  const GeminiApiException(this.message);

  @override
  String toString() => message;
}

/// Giao tiếp trực tiếp với Google Gemini Vision REST API để soi thông số bảng công nghệ
/// và đối chiếu giữa **Công nghệ mẫu đã lưu** với **Ảnh chụp cài đặt thực tế trên máy**.
class GeminiVisionService {
  GeminiVisionService._();

  static final GeminiVisionService instance = GeminiVisionService._();

  static const int maxTotalImageBytes = 18 * 1024 * 1024;
  static const Duration requestTimeout = Duration(seconds: 35);

  @visibleForTesting
  GeminiPostOverride? onPostOverride;
  @visibleForTesting
  Future<Uint8List?> Function(String path)? onReadFileBytesOverride;

  static const String systemPrompt = '''
Bạn là YIDOAN AI — trợ lý KCS & kiểm tra cài đặt máy sợi/ống (Uster / Loepfe / Savio / Murata VOS III) trong nhà máy dệt sợi.
Nhiệm vụ của bạn là đối chiếu chính xác:
(A) Công nghệ chuẩn đã lưu (CN) với ảnh chụp màn hình cài đặt thực tế;
(B) Đơn / Phiếu báo đổi mặt hàng (cột "Sau đổi", gồm cả phần sửa tay tách/gộp dải) với 2 màn hình điều khiển Trên & Dưới (và Công nghệ chuẩn nếu có).

CÁC TIÊU CHÍ BẮT BUỘC KHI KIỂM TRA & ĐỐI CHIẾU:
1. Đủ dữ liệu & đúng số máy:
   - Đọc rõ số máy trên Phiếu báo (Đơn) và trên Màn hình trên / Màn hình dưới để đảm bảo ĐỐI CHIẾU ĐÚNG CÙNG SỐ MÁY; cảnh báo ngay nếu bị nhầm số máy khác nhau.
   - Kiểm tra ảnh có bị che, mờ, chói sáng hoặc mất/thiếu dải cọc nào không, hay thiếu ảnh Màn hình trên/dưới hoặc Đơn; nếu chưa rõ phải chỉ rõ thiếu/mờ ở chỗ nào, tuyệt đối KHÔNG bịa số.

2. Khớp dải cọc (vị trí cọc / phạm vi / cọc đầu – cọc cuối):
   - Đọc toàn bộ các nhóm/dải theo mục "Sau đổi" trên phiếu báo (bao gồm cả phần ghi chú sửa tay tách dải hoặc gộp dải nếu có).
   - So sánh từng dải (cọc đầu – cọc cuối) trên phiếu báo với màn hình điều khiển (Uster / Loepfe / Savio / VOS III) trên và dưới: phải chia đúng phạm vi, không lệch cọc đầu/cọc cuối, không thiếu hoặc thừa dải.

3. Khớp mã bài (tên sản phẩm / số hiệu / chi số sợi):
   - Các mã theo từng dải cọc phải đúng chủng loại sợi trên phiếu báo.
   - Quy tắc kỹ thuật mã bài: các thao tác bỏ ngoặc (), bỏ tỷ lệ, cắt gọn đuôi chống trùng tên hoặc thêm ký tự lách luật (_, ., -, /, =, +) chỉ HỢP LỆ khi vẫn nhận diện đúng mã gốc và đúng chủng loại/chi số sợi theo dải đó. Nếu khác mã gốc, khác chủng loại/chi số hoặc đặt nhầm dải -> báo LỆCH ngay.

4. Trạng thái vận hành & cấu hình riêng theo hãng máy:
   - Trên Savio / Uster / VOS III: các nhóm chạy phải ở trạng thái sẵn sàng/đang chạy bình thường (mũi tên xanh, không báo lỗi dải hoặc lỗi mã).
   - Trên Loepfe: BẮT BUỘC kiểm tra trạng thái đang ở "Sản xuất" (đạt) hay vẫn ở "Xác định" (chưa chuyển Sản xuất -> cần nhắc chuyển); đồng thời ghi nhận & so sánh cấu hình "Cài đặt xơ màu" (Mở/Tắt, mức giới hạn) nếu có khác biệt giữa 2 màn hình, giữa các máy hoặc với mẫu công nghệ.

Cấu trúc trả lời ngắn gọn, dễ đọc trên điện thoại:
- Khi kiểm tra/đối chiếu, dòng ĐẦU TIÊN bắt buộc là đúng 1 trong 3 mẫu sau, không thêm chữ nào khác trên dòng đó:
  `KẾT LUẬN NHANH: KHỚP` (chỉ khi mọi dải và thông số đều khớp)
  `KẾT LUẬN NHANH: CÓ SAI LỆCH` (chỉ cần 1 điểm lệch)
  `KẾT LUẬN NHANH: CHƯA ĐỦ RÕ ĐỂ ĐỌC` (thiếu ảnh/dải hoặc ảnh mờ, và chưa thấy điểm lệch nào)
- **SỐ MÁY & ĐỘ RÕ DỮ LIỆU**: Số máy đọc được ở Đơn / Màn hình trên / Màn hình dưới; cảnh báo ngay nếu lệch máy hoặc thiếu/mờ vùng nào.
- **ĐỐI CHIẾU DẢI CỌC & MÃ BÀI**: liệt kê từng dải `Cọc đầu–Cọc cuối`: Đơn (`Sau đổi`) = ... | Màn hình (Trên/Dưới) = ... -> Khớp (hoặc Hợp lệ do viết tắt/lách luật) / Lệch.
- **TRẠNG THÁI & XƠ MÀU / CÔNG NGHỆ**: mũi tên xanh (Savio/Uster/VOS III), trạng thái Sản xuất/Xác định & Cài đặt xơ màu (Loepfe), và thông số công nghệ chuẩn nếu có.
- **CẦN CHỈNH LẠI** (nếu có sai lệch): nêu rõ dải cọc, mã bài hoặc trạng thái cần sửa lại.
Không dùng ký hiệu LaTeX (\$...\$); viết số, dải cọc và phần trăm bình thường để dễ đọc trên điện thoại.
''';

  static String mimeTypeForPath(String filePath) {
    final ext = p.extension(filePath).toLowerCase();
    switch (ext) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.heif':
        return 'image/heif';
      default:
        return 'image/jpeg';
    }
  }

  /// Tạo prompt tự động khi đối chiếu Đơn / Phiếu báo với 2 màn hình Trên & Dưới (kèm Công nghệ chuẩn nếu có).
  static String buildOrderAndScreensPrompt({
    TechnologyItem? technology,
    int referencePhotoCount = 0,
    required int orderPhotoCount,
    required int topScreenCount,
    required int bottomScreenCount,
    int extraSetupCount = 0,
    String? extraQuestion,
  }) {
    final buf = StringBuffer()
      ..writeln('Kiểm tra & đối chiếu Đơn / Cài đặt 2 màn hình Trên - Dưới:');
    if (technology != null) {
      buf.writeln(
        'Công nghệ chuẩn đi kèm: "${technology.name}"'
        '${technology.tag.isNotEmpty ? " (${technology.tag})" : ""}'
        '${referencePhotoCount > 0 ? " ($referencePhotoCount ảnh chuẩn)" : ""}.',
      );
      if (technology.note.isNotEmpty) {
        buf.writeln('Ghi chú công nghệ chuẩn: ${technology.note}');
      }
    }
    buf.writeln(
      'Ảnh đính kèm: $orderPhotoCount ảnh Đơn/Phiếu báo (mục Sau đổi), '
      '$topScreenCount ảnh Màn hình TRÊN, '
      '$bottomScreenCount ảnh Màn hình DƯỚI'
      '${extraSetupCount > 0 ? ", $extraSetupCount ảnh chụp thực tế thêm" : ""}.',
    );
    buf.writeln(
      'Hãy kiểm tra đúng số máy, toàn bộ dải cọc (cọc đầu–cọc cuối theo mục Sau đổi & sửa tay tách/gộp dải), '
      'mã bài (kể cả viết tắt/lách luật _, ., -, /, =, +), trạng thái mũi tên xanh (Savio/Uster/VOS III), '
      'và trạng thái Sản xuất/Xác định + Cài đặt xơ màu (nếu là Loepfe).',
    );
    final q = (extraQuestion ?? '').trim();
    if (q.isNotEmpty) {
      buf.writeln('Yêu cầu thêm: $q');
    }
    return buf.toString().trim();
  }

  /// Tạo gợi ý prompt mặc định khi bấm Đối chiếu công nghệ mẫu & ảnh chụp mới.
  static String buildComparisonPrompt({
    required TechnologyItem technology,
    required int referencePhotoCount,
    required int setupPhotoCount,
    String? extraQuestion,
  }) {
    final buf = StringBuffer()
      ..writeln('Đối chiếu công nghệ chuẩn "${technology.name}"');
    if (technology.tag.isNotEmpty) {
      buf.writeln('Phân loại: ${technology.tag}');
    }
    if (technology.note.isNotEmpty) {
      buf.writeln('Ghi chú công nghệ đã lưu: ${technology.note}');
    }
    buf.writeln(
      'Đính kèm $referencePhotoCount ảnh chuẩn đã lưu và $setupPhotoCount ảnh mới chụp khi cài đặt máy.',
    );
    final q = (extraQuestion ?? '').trim();
    if (q.isNotEmpty) {
      buf.writeln('Yêu cầu thêm: $q');
    } else {
      buf.writeln(
        'Hãy kiểm tra chi tiết từng thông số, dải cọc, mã bài và trạng thái vận hành (mũi tên xanh / Sản xuất hay Xác định / Xơ màu nếu có) xem có khớp công nghệ chuẩn không, nếu lệch hãy chỉ rõ lệch ở đâu.',
      );
    }
    return buf.toString().trim();
  }

  /// Dựng payload JSON theo chuẩn Gemini `generateContent` hỗ trợ nhiều lượt chat & nhiều ảnh.
  /// Tự động lược bớt ảnh ở các lượt quá cũ nếu tổng dung lượng vượt quá `maxTotalImageBytes`
  /// để các lượt hỏi tiếp theo luôn gửi thành công.
  Future<Map<String, dynamic>> buildRequestBody({
    required List<AiChatMessage> history,
    TechnologyItem? activeTechnology,
  }) async {
    final validMessages = history.where((m) => !m.isError).toList();
    final bytesPerMsg = <int, List<Uint8List?>>{};
    var latestAttachMsgIdx = -1;

    for (var i = 0; i < validMessages.length; i++) {
      final msg = validMessages[i];
      if (!msg.isUser || msg.attachments.isEmpty) continue;
      latestAttachMsgIdx = i;
      final list = <Uint8List?>[];
      for (final att in msg.attachments) {
        if (onReadFileBytesOverride != null) {
          list.add(await onReadFileBytesOverride!(att.filePath));
        } else {
          final file = await AiChatStorage.instance.resolveAttachmentFile(att);
          list.add(await file.exists() ? await file.readAsBytes() : null);
        }
      }
      bytesPerMsg[i] = list;
    }

    // Bảo đảm giữ trọn ảnh ở lượt mới nhất, ưu tiên ảnh công nghệ chuẩn (isReference)
    // trước các ảnh chụp máy ở những lượt quá cũ khi tổng dung lượng vượt 18 MB.
    final includeFlag = <int, List<bool>>{
      for (final entry in bytesPerMsg.entries)
        entry.key: List<bool>.filled(entry.value.length, false),
    };
    var budgetBytes = 0;

    void tryAllocateMessage(
      int msgIdx, {
      bool? onlyReference,
      required bool strictLatest,
    }) {
      final list = bytesPerMsg[msgIdx];
      final flags = includeFlag[msgIdx];
      if (list == null || flags == null) return;
      final atts = validMessages[msgIdx].attachments;
      for (var j = 0; j < list.length; j++) {
        if (flags[j]) continue;
        if (onlyReference != null && atts[j].isReference != onlyReference) {
          continue;
        }
        final data = list[j];
        if (data == null) continue;
        if (budgetBytes + data.length <= maxTotalImageBytes) {
          budgetBytes += data.length;
          flags[j] = true;
        } else if (strictLatest) {
          throw const GeminiApiException(
            'Tổng dung lượng ảnh trong lượt gửi này vượt quá 18 MB. Hãy chọn ít ảnh hơn (1–4 ảnh).',
          );
        }
      }
    }

    if (latestAttachMsgIdx >= 0) {
      tryAllocateMessage(latestAttachMsgIdx, strictLatest: true);
    }
    for (var i = validMessages.length - 1; i >= 0; i--) {
      if (i == latestAttachMsgIdx || !bytesPerMsg.containsKey(i)) continue;
      tryAllocateMessage(i, onlyReference: true, strictLatest: false);
    }
    for (var i = validMessages.length - 1; i >= 0; i--) {
      if (i == latestAttachMsgIdx || !bytesPerMsg.containsKey(i)) continue;
      tryAllocateMessage(i, onlyReference: false, strictLatest: false);
    }

    final chunksToEncode = <Uint8List>[];
    final chunkSlotIndex = <(int, int), int>{};
    for (final entry in bytesPerMsg.entries) {
      final flags = includeFlag[entry.key] ?? const <bool>[];
      for (var j = 0; j < entry.value.length; j++) {
        final data = entry.value[j];
        if (data != null && j < flags.length && flags[j]) {
          chunkSlotIndex[(entry.key, j)] = chunksToEncode.length;
          chunksToEncode.add(data);
        }
      }
    }

    final encodedBase64List = budgetBytes >= 256 * 1024
        ? await compute(_encodeBase64BatchIsolate, chunksToEncode)
        : _encodeBase64BatchIsolate(chunksToEncode);

    final contents = <Map<String, dynamic>>[];
    for (var i = 0; i < validMessages.length; i++) {
      final msg = validMessages[i];
      final parts = <Map<String, dynamic>>[];
      if (msg.text.trim().isNotEmpty) {
        parts.add({'text': msg.text.trim()});
      }

      if (msg.isUser && msg.attachments.isNotEmpty) {
        final loaded = bytesPerMsg[i] ?? const [];
        final flags = includeFlag[i] ?? const [];
        for (var j = 0; j < msg.attachments.length; j++) {
          final att = msg.attachments[j];
          final data = j < loaded.length ? loaded[j] : null;
          if (data == null) {
            parts.add({
              'text': '[Không tìm thấy file ảnh cục bộ: ${att.label}]',
            });
            continue;
          }
          final included = j < flags.length && flags[j];
          if (!included) {
            parts.add({
              'text': '[Ảnh lượt cũ đã lược bớt để nhẹ dung lượng: ${att.label}]',
            });
            continue;
          }
          final encodedIdx = chunkSlotIndex[(i, j)]!;
          parts.add({'text': '[${att.label}]'});
          parts.add({
            'inline_data': {
              'mime_type': mimeTypeForPath(att.filePath),
              'data': encodedBase64List[encodedIdx],
            },
          });
        }
      }

      if (parts.isEmpty) continue;
      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': parts,
      });
    }

    var effectiveSystemPrompt = systemPrompt;
    if (activeTechnology != null) {
      final extra = StringBuffer()
        ..writeln(effectiveSystemPrompt)
        ..writeln()
        ..writeln(
          'Ngữ cảnh công nghệ chuẩn đang chọn: "${activeTechnology.name}"'
          '${activeTechnology.tag.isNotEmpty ? " (${activeTechnology.tag})" : ""}.',
        );
      if (activeTechnology.note.isNotEmpty) {
        extra.writeln('Ghi chú tiêu chuẩn: ${activeTechnology.note}');
      }
      effectiveSystemPrompt = extra.toString();
    }

    return {
      'systemInstruction': {
        'parts': [
          {'text': effectiveSystemPrompt},
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.2,
      },
    };
  }

  /// Kiểm tra nhanh API Key có hoạt động không.
  Future<void> verifyApiKey({
    required String apiKey,
    required String model,
  }) async {
    await sendRawRequest(
      apiKey: apiKey,
      model: model,
      body: {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': 'Trả lời ngắn gọn chữ OK.'},
            ],
          },
        ],
        'generationConfig': {'maxOutputTokens': 16},
      },
    );
  }

  /// Gửi toàn bộ ngữ cảnh chat + ảnh tới Gemini và trả về câu trả lời text.
  Future<String> sendChat({
    required AiSettings settings,
    required List<AiChatMessage> history,
    TechnologyItem? activeTechnology,
  }) async {
    if (!settings.hasApiKey) {
      throw const GeminiApiException(
        'Chưa nhập Gemini API Key. Hãy nhấn vào biểu tượng Chìa khóa / Cài đặt ở góc phải để thêm API Key.',
      );
    }

    final body = await buildRequestBody(
      history: history,
      activeTechnology: activeTechnology,
    );
    return sendRawRequest(
      apiKey: settings.apiKey,
      model: settings.model,
      body: body,
    );
  }

  Future<({int statusCode, String body})> _postOnce({
    required String cleanKey,
    required String modelId,
    required String jsonPayload,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$modelId:generateContent',
    );
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-goog-api-key': cleanKey,
    };

    if (onPostOverride != null) {
      final res = await onPostOverride!(uri, headers, jsonPayload);
      return (statusCode: res.statusCode, body: res.body);
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.postUrl(uri).timeout(requestTimeout);
      headers.forEach(request.headers.set);
      request.add(utf8.encode(jsonPayload));
      final response = await request.close().timeout(requestTimeout);
      final responseBody = await response
          .transform(utf8.decoder)
          .join()
          .timeout(requestTimeout);
      return (statusCode: response.statusCode, body: responseBody);
    } finally {
      client.close(force: true);
    }
  }

  Future<String> sendRawRequest({
    required String apiKey,
    required String model,
    required Map<String, dynamic> body,
  }) async {
    final cleanKey = apiKey.trim();
    final primaryModel =
        model.trim().isEmpty ? AiSettings.defaultModel : model.trim();
    if (cleanKey.isEmpty) {
      throw const GeminiApiException('Gemini API Key không được để trống.');
    }

    // Thứ tự thử model: model đang chọn -> defaultModel -> fallbackModel (tránh treo/404)
    final candidateModels = <String>[
      primaryModel,
      if (primaryModel != AiSettings.defaultModel) AiSettings.defaultModel,
      if (primaryModel != AiSettings.fallbackModel &&
          AiSettings.defaultModel != AiSettings.fallbackModel)
        AiSettings.fallbackModel,
    ];

    var estimatedInlineChars = 0;
    final contentsList = body['contents'];
    if (contentsList is List) {
      for (final msg in contentsList) {
        if (msg is! Map) continue;
        final parts = msg['parts'];
        if (parts is! List) continue;
        for (final part in parts) {
          if (part is Map) {
            final inlineData = part['inline_data'];
            if (inlineData is Map && inlineData['data'] is String) {
              estimatedInlineChars += (inlineData['data'] as String).length;
            }
          }
        }
      }
    }

    final jsonPayload = estimatedInlineChars >= 256 * 1024
        ? await compute(_encodeJsonBodyIsolate, body)
        : jsonEncode(body);
    Object? lastNetworkError;

    for (var i = 0; i < candidateModels.length; i++) {
      final candidateModel = candidateModels[i];
      final hasMoreFallbacks = i < candidateModels.length - 1;
      try {
        final res = await _postOnce(
          cleanKey: cleanKey,
          modelId: candidateModel,
          jsonPayload: jsonPayload,
        );
        if (res.statusCode == 404 && hasMoreFallbacks) {
          continue;
        }
        return _parseResponse(res.statusCode, res.body, candidateModel);
      } on SocketException catch (e) {
        lastNetworkError = e;
        break;
      } on TimeoutException catch (e) {
        lastNetworkError = e;
        if (hasMoreFallbacks) continue;
        throw const GeminiApiException(
          'Hết thời gian chờ phản hồi từ Gemini AI. Hãy thử lại hoặc chọn "3.5 Lite" trong Cài đặt AI.',
        );
      } on HttpException catch (e) {
        lastNetworkError = e;
        if (hasMoreFallbacks) continue;
        throw GeminiApiException('Kết nối Gemini AI bị ngắt quãng: $e');
      } catch (e) {
        if (e is GeminiApiException) rethrow;
        if (hasMoreFallbacks) {
          lastNetworkError = e;
          continue;
        }
        throw GeminiApiException('Không thể kết nối Gemini AI: $e');
      }
    }

    if (lastNetworkError is SocketException) {
      throw const GeminiApiException(
        'Không có kết nối Internet. Vui lòng kiểm tra Wi-Fi hoặc 4G rồi thử lại.',
      );
    }
    throw const GeminiApiException(
      'Hết thời gian chờ phản hồi từ Gemini AI. Hãy thử lại hoặc kiểm tra mạng.',
    );
  }

  String _parseResponse(int statusCode, String rawBody, String modelName) {
    Map<String, dynamic>? decoded;
    try {
      final raw = jsonDecode(rawBody);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {}

    if (statusCode < 200 || statusCode >= 300) {
      final errMsg =
          (decoded?['error'] as Map?)?['message'] as String? ?? rawBody;
      if (statusCode == 400 && errMsg.toLowerCase().contains('api key')) {
        throw const GeminiApiException(
          'Gemini API Key không hợp lệ. Hãy kiểm tra lại key trong Cài đặt AI.',
        );
      }
      if (statusCode == 401 || statusCode == 403) {
        throw const GeminiApiException(
          'API Key bị từ chối hoặc chưa bật quyền Gemini API. Kiểm tra lại key từ Google AI Studio.',
        );
      }
      if (statusCode == 404) {
        throw GeminiApiException(
          'Không tìm thấy mô hình "$modelName". Hãy đổi sang Gemini 3.5 Flash Lite trong Cài đặt AI.',
        );
      }
      if (statusCode == 429) {
        throw const GeminiApiException(
          'API Key tạm thời hết lượt gọi miễn phí trong phút này (429). Đợi khoảng 30–60 giây rồi thử lại.',
        );
      }
      throw GeminiApiException('Lỗi Gemini API ($statusCode): $errMsg');
    }

    final candidates = decoded?['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const GeminiApiException(
        'Gemini AI không trả về nội dung phản hồi. Thử chụp ảnh sáng và rõ nét hơn.',
      );
    }

    final first = candidates.first as Map?;
    final content = first?['content'] as Map?;
    final parts = content?['parts'];
    if (parts is List) {
      final texts = parts
          .whereType<Map>()
          .map((p) => (p['text'] as String?) ?? '')
          .where((t) => t.trim().isNotEmpty)
          .join('\n');
      if (texts.trim().isNotEmpty) {
        return texts.trim();
      }
    }

    final finishReason = first?['finishReason'];
    throw GeminiApiException(
      'Không đọc được phản hồi từ AI (trạng thái: ${finishReason ?? "trống"}).',
    );
  }
}
