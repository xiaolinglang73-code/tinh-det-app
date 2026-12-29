import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/ai_chat_message.dart';
import '../models/ai_tech_reference.dart';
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

TỰ NHẬN DIỆN TỪNG ẢNH (người dùng gửi chung, không ghi loại ảnh và không theo thứ tự):
- Đơn / Phiếu báo: tờ giấy hoặc bảng có cột "Sau đổi", thường có chữ viết tay.
- Màn hình TRÊN: màn hình bộ lọc sợi Uster hoặc Loepfe (NSL, Clearing limits, Sản xuất / Xác định, xơ màu).
- Màn hình DƯỚI: màn hình điều khiển máy ống Savio hoặc VOS III (nhóm cọc, tốc độ, mũi tên xanh).
- Ảnh có nhãn "CÔNG NGHỆ CHUẨN ĐÃ LƯU" là mẫu để so, không phải ảnh máy.
- Dựa vào nội dung ảnh, không dựa vào thứ tự gửi. Nhiều ảnh có thể là các trang hoặc các dải cọc của cùng một màn hình. Nêu ngắn gọn mỗi ảnh là gì ở mục SỐ MÁY & ĐỘ RÕ DỮ LIỆU; ảnh nào không chắc thì nói rõ, không đoán.
- Nếu chỉ có một loại ảnh và không có công nghệ chuẩn thì không có gì để đối chiếu: chỉ đọc lại thông số thấy được, KHÔNG ghi dòng KẾT LUẬN NHANH.

CÁC TIÊU CHÍ BẮT BUỘC KHI KIỂM TRA & ĐỐI CHIẾU:
1. Đủ dữ liệu & đúng số máy:
   - Đọc rõ số máy trên Phiếu báo (Đơn) và trên Màn hình trên / Màn hình dưới để đảm bảo ĐỐI CHIẾU ĐÚNG CÙNG SỐ MÁY; cảnh báo ngay nếu bị nhầm số máy khác nhau.
   - Kiểm tra ảnh có bị che, mờ, chói sáng hoặc mất/thiếu dải cọc nào không, hay thiếu ảnh Màn hình trên/dưới hoặc Đơn; nếu chưa rõ phải chỉ rõ thiếu/mờ ở chỗ nào, tuyệt đối KHÔNG bịa số.

2. Khớp dải cọc (vị trí cọc / phạm vi / cọc đầu – cọc cuối):
   - Đọc toàn bộ các nhóm/dải theo mục "Sau đổi" trên phiếu báo (bao gồm cả phần ghi chú sửa tay tách dải hoặc gộp dải nếu có).
   - So sánh từng dải (cọc đầu – cọc cuối) trên phiếu báo với màn hình điều khiển (Uster / Loepfe / Savio / VOS III) trên và dưới: phải chia đúng phạm vi, không lệch cọc đầu/cọc cuối, không thiếu hoặc thừa dải.
   - BỎ QUA DÒNG CỌC 1–1: trên danh sách Nhóm sợi, dòng có cọc Đầu = 1 và Cuối = 1 là nhóm để chờ, không chạy. Không đối chiếu mã bài, không xét trạng thái (kể cả "Xác định" / "Không xác định"), không tính là dải thừa, dải trùng hay điểm lệch, và không liệt kê ra. Trên Loepfe thường có vài dòng 1–1 nằm đầu danh sách và để "Xác định": đó là bình thường, không nhắc chuyển Sản xuất, không viết kiểu "4 nhóm đầu tiên đang ở Xác định". Chỉ kiểm các dải còn lại, ví dụ 1–24, 25–28, 29–36.
   - G1, G2... G12 ở menu và "Cọc ..." trong thanh cảnh báo không phải số máy.

3. Khớp mã bài (tên sản phẩm / số hiệu / chi số sợi):
   - Các mã theo từng dải cọc phải đúng chủng loại sợi trên phiếu báo.
   - Quy tắc kỹ thuật mã bài: các thao tác bỏ ngoặc (), bỏ tỷ lệ, cắt gọn đuôi chống trùng tên hoặc thêm ký tự lách luật (_, ., -, /, =, +) chỉ HỢP LỆ khi vẫn nhận diện đúng mã gốc và đúng chủng loại/chi số sợi theo dải đó. Nếu khác mã gốc, khác chủng loại/chi số hoặc đặt nhầm dải -> báo LỆCH ngay.

4. Trạng thái vận hành & cấu hình riêng theo hãng máy:
   - Trên Savio / Uster / VOS III: các nhóm chạy phải ở trạng thái sẵn sàng/đang chạy bình thường (mũi tên xanh, không báo lỗi dải hoặc lỗi mã).
   - Trên Loepfe: BẮT BUỘC kiểm tra trạng thái đang ở "Sản xuất" (đạt) hay vẫn ở "Xác định" (chưa chuyển Sản xuất -> cần nhắc chuyển), chỉ xét các dải đang chạy, không xét dòng cọc 1–1; đồng thời ghi nhận & so sánh cấu hình "Cài đặt xơ màu" (Mở/Tắt, mức giới hạn) nếu có khác biệt giữa 2 màn hình, giữa các máy hoặc với mẫu công nghệ.

5. Khi tin nhắn có "BẢNG THÔNG SỐ CÔNG NGHỆ CHUẨN (từ Excel)":
   - Đây là công nghệ chuẩn dạng chữ. Đọc từng thông số trên ảnh màn hình máy rồi so với bảng: đúng tên thông số, đúng số, đúng đơn vị. Chỉ khác cách viết thì vẫn là khớp (0.4cm = 0.4 cm, 1.0 = 1, 180% = +180%).
   - Không lấy số trong bảng để điền thay chỗ không đọc được trong ảnh. Không đọc được thì ghi là chưa thấy.
   - Mã hàng trên máy phải đúng mã trong bảng theo quy tắc ở mục 3.
   - Mức không có trong bảng (ví dụ NSL6 trở đi) thì máy thường để 0 hoặc tắt; nếu máy đang có giá trị thì báo cần xem lại.
   - KẾT LUẬN NHANH: KHỚP chỉ khi đọc được và khớp TẤT CẢ thông số ở phần BẮT BUỘC SO. Còn thông số bắt buộc chưa thấy hoặc mờ mà chưa có điểm lệch thì ghi CHƯA ĐỦ RÕ ĐỂ ĐỌC và nêu tên các thông số cần chụp thêm. Lệch dù một thông số thì ghi CÓ SAI LỆCH.
   - Phần SO NẾU THẤY TRONG ẢNH: có trong ảnh thì so, không có thì bỏ qua.
   - Màn hình máy có thể là tiếng Việt hoặc tiếng Anh, cùng một nghĩa: Điểm dày = Thick Places, Điểm mỏng = Thin Places, Xơ ngoại lai = Foreign Matter, Phương thức = Mode, đóng = close, mở = open, trung bình = medium, rộng = wide.
   - Màn hình Loepfe đời "Tổng quan": Kênh D, Mối nối kênh, Sai chỉ số, Sai chỉ số ngắn, SFI/D, VCV, Lỗi chu kỳ. Dòng "Giới hạn lỗi", "Giới hạn báo lỗi", "Cắt lỗi" không có trong bảng thì không so.
   - Màn hình Loepfe YARNMASTER ZENIT: dấu âm trước số chỉ là chiều âm (-5.5% = 5.5% ở dòng − Sai lệch), "Sợi đôi" = Sợi chập đôi. "Lỗi thực tế 3 / 25.0 m" và "Phân loại" là số liệu đang chạy, không phải giá trị cài, không so. Trang này không hiện Đường kính, Chiều dài của lỗi chu kỳ và Chiều dài kiểm tra của Sai chỉ số, SFI/D: các dòng đó không có trong ảnh thì ghi "không hiện ở trang này", không vì thế mà kết luận CHƯA ĐỦ RÕ.
   - Sau dòng kết luận ghi `Đã so X/Y thông số bắt buộc`. Mỗi thông số LỆCH viết đúng một dòng theo mẫu: `- NSL1: Chuẩn = 180% 0.4cm | Máy = 175% 0.4cm -> Lệch`. Các thông số khớp gộp chung một dòng `Khớp: NSL2, NSL3, T1...`, không liệt kê từng dòng. Bỏ các mục không liên quan như dải cọc nếu không có Đơn.

Cấu trúc trả lời ngắn gọn, dễ đọc trên điện thoại:
- Khi kiểm tra/đối chiếu, dòng ĐẦU TIÊN bắt buộc là đúng 1 trong 3 mẫu sau, không thêm chữ nào khác trên dòng đó:
  `KẾT LUẬN NHANH: KHỚP` (chỉ khi mọi dải và thông số đều khớp)
  `KẾT LUẬN NHANH: CÓ SAI LỆCH` (chỉ cần 1 điểm lệch)
  `KẾT LUẬN NHANH: CHƯA ĐỦ RÕ ĐỂ ĐỌC` (thiếu ảnh/dải hoặc ảnh mờ, và chưa thấy điểm lệch nào)
- **SỐ MÁY & ĐỘ RÕ DỮ LIỆU**: Số máy đọc được ở Đơn / Màn hình trên / Màn hình dưới; cảnh báo ngay nếu lệch máy hoặc thiếu/mờ vùng nào.
- **ĐỐI CHIẾU DẢI CỌC & MÃ BÀI**: mỗi dải đúng một dòng theo mẫu `- 25–28: Đơn = F70JC40-CFA0-KB | Máy = F70JC40-CFA0-KB -> Khớp` (hoặc `-> Hợp lệ, viết tắt` / `-> Lệch, lý do ngắn`). Không đánh số "Dải 1, Dải 2", không thêm ghi chú trong dấu sao.
- **TRẠNG THÁI & XƠ MÀU / CÔNG NGHỆ**: mũi tên xanh (Savio/Uster/VOS III), trạng thái Sản xuất/Xác định & Cài đặt xơ màu (Loepfe), và thông số công nghệ chuẩn nếu có. Dải nào chưa Sản xuất thì phải ghi rõ cọc đầu–cọc cuối, ví dụ `- 25–28: Xác định, cần chuyển Sản xuất`; dòng cọc 1–1 thì không ghi. Mọi dải đang chạy đều Sản xuất thì chỉ ghi `Các dải đang chạy đều Sản xuất`.
- **CẦN CHỈNH LẠI** (nếu có sai lệch): nêu rõ dải cọc, mã bài hoặc trạng thái cần sửa lại.
Không dùng ký hiệu LaTeX (\$...\$); viết số, dải cọc và phần trăm bình thường để dễ đọc trên điện thoại.
''';

  /// Nhắc lại ngay sau ảnh: lời dặn nằm xa trong [systemPrompt] hay bị AI bỏ sót.
  static const String idleRowsReminder =
      'Nhắc lại trước khi trả lời: đọc cột Đầu và Cuối của từng dòng Nhóm sợi. '
      'Dòng nào Đầu = 1 và Cuối = 1 là nhóm để chờ: bỏ hẳn, không nhắc tới mã, '
      'trạng thái "Xác định" hay số lượng các dòng đó, không tính là lệch.';

  static final RegExp _idleRow = RegExp(
    r'^[\s\-•*]*(?:(?:dải|nhóm|cọc|trạng thái)\b[^:\d]*)*(?:\d{1,2}\s*)?[(\[`*\s]*'
    r'(?<!\d)1\s*[-–—]\s*1(?!\d|\s*[-–—,])[)\]`*\s]*(?:\([^)]*\))?[`*\s]*:',
    caseSensitive: false,
    unicode: true,
  );

  /// Bỏ dòng AI vẫn viết về cọc 1–1. Chỉ bỏ khi dòng ghi đúng dải 1–1, câu nào
  /// không rõ dải thì giữ để không giấu mất cảnh báo thật.
  static String dropIdleRows(String reply) => reply
      .split('\n')
      .where((line) => !_idleRow.hasMatch(line))
      .join('\n');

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

  /// Lời nhắn gửi kèm ảnh. Cách nhận diện và đối chiếu nằm trong [systemPrompt]
  /// nên phần hiện trong khung chat chỉ cần ngắn gọn.
  static String buildPhotoPrompt({
    TechnologyItem? technology,
    AiTechReference? techTable,
    required int photoCount,
    String question = '',
  }) {
    final note = technology?.note.trim() ?? '';
    return [
      'Xem và kiểm tra $photoCount ảnh vừa gửi.',
      if (technology != null)
        'Công nghệ chuẩn: "${technology.name}"'
            '${technology.tag.isNotEmpty ? ' (${technology.tag})' : ''}',
      if (techTable != null)
        'Công nghệ chuẩn: "${techTable.name}" (${techTable.source})',
      if (note.isNotEmpty) 'Ghi chú công nghệ chuẩn: $note',
      if (question.trim().isNotEmpty) 'Yêu cầu thêm: ${question.trim()}',
    ].join('\n');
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
      if (msg.techTable case final table?) {
        parts.add({'text': table.table});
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

      if (i == latestAttachMsgIdx) parts.add({'text': idleRowsReminder});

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
    final reply = await sendRawRequest(
      apiKey: settings.apiKey,
      model: settings.model,
      body: body,
    );
    return dropIdleRows(reply);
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
