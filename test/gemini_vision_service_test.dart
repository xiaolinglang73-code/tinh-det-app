import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/technology_item.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/ai_settings_storage.dart';
import 'package:det_app/services/gemini_vision_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AiSettingsStorage lưu, đọc và xóa API key cục bộ chuẩn xác', () async {
    final dir = Directory.systemTemp.createTempSync('yidoan_ai_settings_');
    AiSettingsStorage.instance.setBaseDirForTest(dir);
    AiSettingsStorage.instance.setBundledKeyForTest('');
    addTearDown(() {
      AiSettingsStorage.instance.setBaseDirForTest(null);
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final initial = await AiSettingsStorage.instance.load();
    expect(initial.hasApiKey, isFalse);
    expect(initial.model, AiSettings.defaultModel);

    await AiSettingsStorage.instance.save(
      const AiSettings(apiKey: 'AQ.TestKey123', model: 'gemini-3.5-flash'),
    );
    final loaded = await AiSettingsStorage.instance.load();
    expect(loaded.hasApiKey, isTrue);
    expect(loaded.apiKey, 'AQ.TestKey123');
    expect(loaded.model, 'gemini-3.5-flash');

    await AiSettingsStorage.instance.clearKey();
    final cleared = await AiSettingsStorage.instance.load();
    expect(cleared.hasApiKey, isFalse);
    expect(cleared.model, 'gemini-3.5-flash');

    // Tự động nâng cấp cấu hình model cũ / hay timeout cho key mới
    for (final legacy in const [
      'gemini-2.5-flash',
      'gemini-2.5-pro',
      'gemini-2.0-flash',
      'gemini-flash-latest',
    ]) {
      final migrated = AiSettings.fromJson({
        'apiKey': 'AQ.TestKey123',
        'model': legacy,
      });
      expect(migrated.model, AiSettings.defaultModel);
    }
  });

  test('AiSettingsStorage tự kết nối key đóng gói sẵn và không ghi đè xuống file',
      () async {
    final dir = Directory.systemTemp.createTempSync('yidoan_ai_bundled_');
    AiSettingsStorage.instance.setBaseDirForTest(dir);
    AiSettingsStorage.instance.setBundledKeyForTest('AQ.BundledAutoKey');
    addTearDown(() {
      AiSettingsStorage.instance.setBaseDirForTest(null);
      AiSettingsStorage.instance.setBundledKeyForTest(null);
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final initial = await AiSettingsStorage.instance.load();
    expect(initial.hasApiKey, isTrue);
    expect(initial.apiKey, 'AQ.BundledAutoKey');
    expect(initial.isUsingBundledKey, isTrue);

    await AiSettingsStorage.instance.save(
      initial.copyWith(model: 'gemini-3.5-flash'),
    );
    final rawJson =
        await File('${dir.path}${Platform.pathSeparator}ai_settings.json')
            .readAsString();
    expect(rawJson, isNot(contains('AQ.BundledAutoKey')));

    final afterModelChange = await AiSettingsStorage.instance.load();
    expect(afterModelChange.apiKey, 'AQ.BundledAutoKey');
    expect(afterModelChange.model, 'gemini-3.5-flash');
    expect(afterModelChange.isUsingBundledKey, isTrue);
  });

  test('GeminiVisionService đóng gói đúng ảnh chuẩn & ảnh chụp cài máy và phân tích phản hồi',
      () async {
    final dir = Directory.systemTemp.createTempSync('yidoan_gemini_imgs_');
    addTearDown(() {
      GeminiVisionService.instance.onPostOverride = null;
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final refFile = File('${dir.path}/ref_uster.png')
      ..writeAsBytesSync([1, 2, 3, 4]);
    final setupFile = File('${dir.path}/machine_setup.jpg')
      ..writeAsBytesSync([5, 6, 7, 8]);

    final tech = TechnologyItem(
      id: 't1',
      name: 'USTER Ne 30',
      note: 'NSL1 20%, Tốc độ 1350',
      tag: 'USTER / KCS',
      imageFileNames: const ['ref_uster.png'],
      createdAt: DateTime(2026, 8, 20),
      updatedAt: DateTime(2026, 8, 20),
    );

    final prompt = GeminiVisionService.buildComparisonPrompt(
      technology: tech,
      referencePhotoCount: 1,
      setupPhotoCount: 1,
    );
    expect(prompt, contains('USTER Ne 30'));
    expect(prompt, contains('NSL1 20%, Tốc độ 1350'));

    final history = [
      AiChatMessage(
        id: 'm1',
        isUser: true,
        text: prompt,
        timestamp: DateTime(2026, 8, 20),
        attachments: [
          AiChatAttachment(
            filePath: refFile.path,
            label: 'CÔNG NGHỆ CHUẨN ĐÃ LƯU',
            isReference: true,
          ),
          AiChatAttachment(
            filePath: setupFile.path,
            label: 'ẢNH CHỤP CÀI ĐẶT THỰC TẾ #1',
            isReference: false,
          ),
        ],
      ),
    ];

    Uri? capturedUri;
    Map<String, String>? capturedHeaders;
    Map<String, dynamic>? capturedJson;

    GeminiVisionService.instance.onPostOverride = (uri, headers, jsonBody) async {
      capturedUri = uri;
      capturedHeaders = headers;
      capturedJson = jsonDecode(jsonBody) as Map<String, dynamic>;
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text':
                        'KẾT LUẬN NHANH: KHỚP\n- NSL1: Chuẩn 20% | Thực tế 20% -> Khớp',
                  },
                ],
              },
            },
          ],
        }),
      );
    };

    final reply = await GeminiVisionService.instance.sendChat(
      settings: const AiSettings(apiKey: 'AIzaDemoKey999'),
      history: history,
      activeTechnology: tech,
    );

    expect(
      capturedUri.toString(),
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent',
    );
    expect(capturedHeaders?['x-goog-api-key'], 'AIzaDemoKey999');

    final contents = capturedJson?['contents'] as List;
    final parts = (contents.first as Map)['parts'] as List;
    // Gồm text prompt + 2 cặp [nhãn text, inline_data ảnh] = 5 parts
    expect(parts.length, 5);
    expect(
      ((parts[2] as Map)['inline_data'] as Map)['mime_type'],
      'image/png',
    );
    expect(
      ((parts[2] as Map)['inline_data'] as Map)['data'],
      base64Encode([1, 2, 3, 4]),
    );
    expect(
      ((parts[4] as Map)['inline_data'] as Map)['mime_type'],
      'image/jpeg',
    );
    expect(reply, contains('KẾT LUẬN NHANH: KHỚP'));

    // Kiểm tra thông báo lỗi dễ hiểu khi sai API key (403) hoặc hết quota (429)
    GeminiVisionService.instance.onPostOverride = (_, __, ___) async => (
      statusCode: 403,
      body: jsonEncode({
        'error': {'message': 'API key invalid'},
      }),
    );
    await expectLater(
      () => GeminiVisionService.instance.sendChat(
        settings: const AiSettings(apiKey: 'bad'),
        history: history,
      ),
      throwsA(isA<GeminiApiException>()),
    );

    // Tự động fallback về gemini-3.5-flash-lite nếu model khác trả HTTP 404 hoặc TimeoutException
    final requestedUris = <String>[];
    GeminiVisionService.instance.onPostOverride = (uri, _, __) async {
      requestedUris.add(uri.toString());
      if (uri.toString().contains('gemini-3.5-flash:')) {
        return (
          statusCode: 404,
          body: jsonEncode({
            'error': {'message': 'Model not available for new users'},
          }),
        );
      }
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'KẾT LUẬN NHANH: KHỚP'},
                ],
              },
            },
          ],
        }),
      );
    };
    final fallbackReply = await GeminiVisionService.instance.sendChat(
      settings: const AiSettings(
        apiKey: 'AQ.TestFallbackKey',
        model: 'gemini-3.5-flash',
      ),
      history: history,
    );
    expect(fallbackReply, contains('KHỚP'));
    expect(requestedUris.length, 2);
    expect(requestedUris[0], contains('gemini-3.5-flash:generateContent'));
    expect(
      requestedUris[1],
      contains('gemini-3.5-flash-lite:generateContent'),
    );

    // Nếu 3.5-flash-lite bị TimeoutException, tự động chuyển sang gemini-flash-lite-latest
    final timeoutUris = <String>[];
    GeminiVisionService.instance.onPostOverride = (uri, _, __) async {
      timeoutUris.add(uri.toString());
      if (uri.toString().contains('gemini-3.5-flash-lite:')) {
        throw TimeoutException('Simulated timeout');
      }
      return (
        statusCode: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Phản hồi nhanh từ Lite Latest'},
                ],
              },
            },
          ],
        }),
      );
    };
    final timeoutFallbackReply = await GeminiVisionService.instance.sendChat(
      settings: const AiSettings(
        apiKey: 'AQ.TestTimeoutKey',
        model: 'gemini-3.5-flash-lite',
      ),
      history: history,
    );
    expect(timeoutFallbackReply, contains('Lite Latest'));
    expect(timeoutUris.length, 2);
    expect(timeoutUris[0], contains('gemini-3.5-flash-lite:generateContent'));
    expect(
      timeoutUris[1],
      contains('gemini-flash-lite-latest:generateContent'),
    );
  });

  test('AiChatStorage lưu lịch sử chat, giữ ảnh setup lâu dài và xóa sạch khi xóa phiên',
      () async {
    final baseDir = Directory.systemTemp.createTempSync('yidoan_chat_hist_');
    final tempCameraDir = Directory.systemTemp.createTempSync('yidoan_cam_tmp_');
    AiChatStorage.instance.setBaseDirForTest(baseDir);
    AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
    addTearDown(() {
      AiChatStorage.instance.setBaseDirForTest(null);
      try {
        if (baseDir.existsSync()) baseDir.deleteSync(recursive: true);
        if (tempCameraDir.existsSync()) {
          tempCameraDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    final tmpPhoto = File('${tempCameraDir.path}/cam_setup.jpg')
      ..writeAsBytesSync([7, 8, 9, 10]);
    final persisted = await AiChatStorage.instance.persistSetupImage(
      tmpPhoto.path,
    );
    // Xóa file tạm gốc để chắc chắn ảnh đã được copy sang ai_chat_images
    tmpPhoto.deleteSync();
    expect(File(persisted.filePath).existsSync(), isTrue);

    final s1 = AiChatSession(
      id: 's1',
      title: 'Đối chiếu: USTER Ne 20',
      technologyId: 'tech_20',
      technologyName: 'USTER Ne 20',
      createdAt: DateTime(2026, 8, 20, 8, 0),
      updatedAt: DateTime(2026, 8, 20, 8, 5),
      messages: [
        AiChatMessage(
          id: 'm1',
          isUser: true,
          text: 'Kiểm tra máy 5',
          timestamp: DateTime(2026, 8, 20, 8, 0),
          attachments: [
            AiChatAttachment(
              filePath: '/old/sandbox/path/${persisted.fileName}',
              fileName: persisted.fileName,
              label: 'ẢNH CHỤP CÀI ĐẶT THỰC TẾ #1',
            ),
          ],
        ),
        AiChatMessage(
          id: 'm2',
          isUser: false,
          text: 'KẾT LUẬN NHANH: KHỚP',
          timestamp: DateTime(2026, 8, 20, 8, 5),
        ),
      ],
    );

    final s2 = AiChatSession(
      id: 's2',
      title: 'Hỏi công thức độ ẩm',
      createdAt: DateTime(2026, 8, 20, 9, 0),
      updatedAt: DateTime(2026, 8, 20, 9, 1),
      messages: [
        AiChatMessage(
          id: 'm3',
          isUser: true,
          text: 'Độ ẩm chuẩn là bao nhiêu?',
          timestamp: DateTime(2026, 8, 20, 9, 0),
        ),
      ],
    );

    await AiChatStorage.instance.saveSession(s1);
    await AiChatStorage.instance.saveSession(s2);

    final loaded = await AiChatStorage.instance.loadAllSessions();
    expect(loaded.length, 2);
    expect(loaded.first.id, 's2'); // Mới nhất lên đầu
    expect(loaded.last.id, 's1');

    // Khôi phục đúng file ảnh theo fileName dù filePath cũ bị đổi container UUID
    final resolvedImg = await AiChatStorage.instance.resolveAttachmentFile(
      loaded.last.messages.first.attachments.first,
    );
    expect(resolvedImg.existsSync(), isTrue);
    expect(resolvedImg.readAsBytesSync(), [7, 8, 9, 10]);

    // Xóa phiên s1 sẽ dọn luôn file ảnh setup không còn phiên nào dùng
    final afterDelete = await AiChatStorage.instance.deleteSession('s1');
    expect(afterDelete.length, 1);
    expect(afterDelete.first.id, 's2');
    expect(File(persisted.filePath).existsSync(), isFalse);
  });

  test('GeminiVisionService có đầy đủ tiêu chí kiểm tra Đơn Sau đổi, dải cọc, mã bài lách luật & Loepfe/Savio/Uster/VOS III',
      () {
    expect(GeminiVisionService.systemPrompt, contains('Sau đổi'));
    expect(GeminiVisionService.systemPrompt, contains('cọc đầu – cọc cuối'));
    expect(GeminiVisionService.systemPrompt, contains('lách luật'));
    expect(GeminiVisionService.systemPrompt, contains('mũi tên xanh'));
    expect(GeminiVisionService.systemPrompt, contains('Sản xuất'));
    expect(GeminiVisionService.systemPrompt, contains('Xác định'));
    expect(GeminiVisionService.systemPrompt, contains('Cài đặt xơ màu'));
    expect(GeminiVisionService.systemPrompt, contains('CÙNG SỐ MÁY'));

    final prompt = GeminiVisionService.buildOrderAndScreensPrompt(
      orderPhotoCount: 1,
      topScreenCount: 1,
      bottomScreenCount: 1,
      extraQuestion: 'Kiểm tra máy 5',
    );
    expect(prompt, contains('1 ảnh Đơn/Phiếu báo (mục Sau đổi)'));
    expect(prompt, contains('1 ảnh Màn hình TRÊN'));
    expect(prompt, contains('1 ảnh Màn hình DƯỚI'));
    expect(prompt, contains('Kiểm tra máy 5'));

    final att = AiChatAttachment.fromJson(
      const AiChatAttachment(
        filePath: '/tmp/top.jpg',
        label: 'MÀN HÌNH TRÊN',
        role: AiAttachmentRole.topScreen,
      ).toJson(),
    );
    expect(att.role, AiAttachmentRole.topScreen);
    expect(att.role.shortBadge, 'Trên');

    // Kiểm tra suy luận Số máy & Trạng thái Khớp/Lệch phục vụ chốt ca
    final meta = AiChatSession.inferMetadata(
      messages: [
        AiChatMessage(
          id: 'u1',
          isUser: true,
          text: 'Kiểm tra Máy 12 chạy mã CSR10',
          timestamp: DateTime(2026, 8, 20),
        ),
        AiChatMessage(
          id: 'a1',
          isUser: false,
          text: 'KẾT LUẬN NHANH: CÓ SAI LỆCH\n- Dải 1-15: Lệch',
          timestamp: DateTime(2026, 8, 20),
        ),
      ],
    );
    expect(meta.machineLabel, 'Máy 12');
    expect(meta.verdict, AiSessionVerdict.mismatch);
  });

  test('GeminiVisionService.buildRequestBody tự động lược ảnh lượt cũ khi vượt quá 18 MB',
      () async {
    GeminiVisionService.instance.onReadFileBytesOverride =
        (_) async => Uint8List(10 * 1024 * 1024); // 10 MB mỗi ảnh
    addTearDown(() {
      GeminiVisionService.instance.onReadFileBytesOverride = null;
    });

    final payload = await GeminiVisionService.instance.buildRequestBody(
      history: [
        AiChatMessage(
          id: 'old_u',
          isUser: true,
          text: 'Lượt cũ',
          timestamp: DateTime(2026, 8, 20, 8, 0),
          attachments: const [
            AiChatAttachment(
              filePath: 'old_photo.jpg',
              label: 'ẢNH CŨ #1',
            ),
          ],
        ),
        AiChatMessage(
          id: 'old_a',
          isUser: false,
          text: 'Đã kiểm tra',
          timestamp: DateTime(2026, 8, 20, 8, 1),
        ),
        AiChatMessage(
          id: 'new_u',
          isUser: true,
          text: 'Lượt mới',
          timestamp: DateTime(2026, 8, 20, 8, 2),
          attachments: const [
            AiChatAttachment(
              filePath: 'new_photo.jpg',
              label: 'ẢNH MỚI #1',
            ),
          ],
        ),
      ],
    );

    final contents = payload['contents'] as List;
    final oldParts = (contents.first as Map)['parts'] as List;
    final newParts = (contents.last as Map)['parts'] as List;
    // Ảnh cũ 10 MB bị lược bớt thành ghi chú, ảnh mới 10 MB được giữ nguyên inline_data
    expect(
      oldParts.any(
        (p) => (p as Map)['text']?.toString().contains('đã lược bớt') ?? false,
      ),
      isTrue,
    );
    expect(
      newParts.any((p) => (p as Map).containsKey('inline_data')),
      isTrue,
    );
  });

  test('GeminiVisionService.buildRequestBody ưu tiên giữ ảnh chuẩn (isReference) hơn ảnh máy cũ',
      () async {
    GeminiVisionService.instance.onReadFileBytesOverride = (path) async {
      if (path.contains('new')) return Uint8List(10 * 1024 * 1024); // 10 MB
      if (path.contains('ref')) return Uint8List(6 * 1024 * 1024); // 6 MB
      return Uint8List(7 * 1024 * 1024); // 7 MB (old setup)
    };
    addTearDown(() {
      GeminiVisionService.instance.onReadFileBytesOverride = null;
    });

    final payload = await GeminiVisionService.instance.buildRequestBody(
      history: [
        AiChatMessage(
          id: 'turn1',
          isUser: true,
          text: 'Lượt 1',
          timestamp: DateTime(2026, 8, 20, 8, 0),
          attachments: const [
            AiChatAttachment(
              filePath: 'ref_std.jpg',
              label: 'CÔNG NGHỆ CHUẨN',
              isReference: true,
              role: AiAttachmentRole.referenceTech,
            ),
            AiChatAttachment(
              filePath: 'old_setup.jpg',
              label: 'ẢNH MÁY CŨ',
              isReference: false,
            ),
          ],
        ),
        AiChatMessage(
          id: 'turn1_ai',
          isUser: false,
          text: 'Đã xem',
          timestamp: DateTime(2026, 8, 20, 8, 1),
        ),
        AiChatMessage(
          id: 'turn2',
          isUser: true,
          text: 'Lượt 2',
          timestamp: DateTime(2026, 8, 20, 8, 2),
          attachments: const [
            AiChatAttachment(
              filePath: 'new_setup.jpg',
              label: 'ẢNH MÁY MỚI',
              isReference: false,
            ),
          ],
        ),
      ],
    );

    final contents = payload['contents'] as List;
    final turn1Parts = (contents.first as Map)['parts'] as List;
    // Ảnh chuẩn 6 MB + ảnh mới 10 MB = 16 MB (<= 18 MB) đều được giữ;
    // chỉ ảnh máy cũ 7 MB bị lược bớt.
    expect(
      turn1Parts.any(
        (p) =>
            p is Map &&
            p['text'] == '[CÔNG NGHỆ CHUẨN]',
      ),
      isTrue,
    );
    expect(
      turn1Parts.where((p) => p is Map && p.containsKey('inline_data')).length,
      1,
    );
    expect(
      turn1Parts.any(
        (p) =>
            p is Map &&
            (p['text']?.toString().contains('đã lược bớt') ?? false) &&
            (p['text']?.toString().contains('ẢNH MÁY CŨ') ?? false),
      ),
      isTrue,
    );
  });
}
