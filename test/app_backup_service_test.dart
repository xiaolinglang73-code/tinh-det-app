import 'dart:io';
import 'dart:typed_data';

import 'package:det_app/models/ai_chat_message.dart';
import 'package:det_app/models/calculation_history.dart';
import 'package:det_app/models/speed_entry.dart';
import 'package:det_app/services/ai_chat_storage.dart';
import 'package:det_app/services/app_backup_service.dart';
import 'package:det_app/services/calculation_history_storage.dart';
import 'package:det_app/services/clearer_tech_storage.dart';
import 'package:det_app/services/note_storage.dart';
import 'package:det_app/services/speed_storage.dart';
import 'package:det_app/services/technology_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppBackupService xuất .zip và khôi phục đầy đủ ảnh, ghi chú, bảng tốc độ, chat AI và phép tính',
      () async {
    final baseDir = Directory.systemTemp.createTempSync('yidoan_backup_test_');
    final sourceImgDir =
        Directory.systemTemp.createTempSync('yidoan_src_imgs_');
    TechnologyStorage.instance.setBaseDirForTest(baseDir);
    NoteStorage.instance.setBaseDirForTest(baseDir);
    ClearerTechStorage.instance.setBaseDirForTest(baseDir);
    SpeedStorage.instance.setBaseDirForTest(baseDir);
    SpeedStorage.instance.setMemoryStoreForTest(enabled: false);
    CalculationHistoryStorage.instance.setBaseDirForTest(baseDir);
    CalculationHistoryStorage.instance.setMemoryStoreForTest(enabled: false);
    AiChatStorage.instance.setBaseDirForTest(baseDir);
    AiChatStorage.instance.setMemoryStoreForTest(enabled: false);

    addTearDown(() {
      TechnologyStorage.instance.setBaseDirForTest(null);
      NoteStorage.instance.setBaseDirForTest(null);
      ClearerTechStorage.instance.setBaseDirForTest(null);
      SpeedStorage.instance.setBaseDirForTest(null);
      CalculationHistoryStorage.instance.setBaseDirForTest(null);
      AiChatStorage.instance.setBaseDirForTest(null);
      try {
        if (baseDir.existsSync()) baseDir.deleteSync(recursive: true);
        if (sourceImgDir.existsSync()) sourceImgDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final techSrc = File('${sourceImgDir.path}/tech_sample.bin')
      ..writeAsBytesSync(Uint8List.fromList([10, 20, 30, 40]));
    final noteSrc = File('${sourceImgDir.path}/note_sample.bin')
      ..writeAsBytesSync(Uint8List.fromList([50, 60, 70, 80]));
    final chatSrc = File('${sourceImgDir.path}/chat_setup.jpg')
      ..writeAsBytesSync(Uint8List.fromList([90, 91, 92, 93]));

    final savedTech = await TechnologyStorage.instance.saveItem(
      name: 'JC50 máy 2',
      note: 'Thông số chuẩn',
      retainedFileNames: const [],
      newSourcePaths: [techSrc.path],
    );
    final savedNote = await NoteStorage.instance.saveNote(
      title: 'Ca 1',
      content: 'Kiểm tra sức căng',
      colorIndex: 0,
      isPinned: true,
      retainedFileNames: const [],
      newSourcePaths: [noteSrc.path],
    );
    await SpeedStorage.instance.saveDataset(
      SpeedDataset(
        sourceFileName: 'toc_do.xlsx',
        importedAt: DateTime(2026, 8, 20),
        sheets: const [SpeedSheetSummary(name: 'tốc độ', rowCount: 1)],
        entries: [
          SpeedEntry(
            id: 'sp_1',
            sheetName: 'tốc độ',
            year: 2026,
            month: '8',
            day: '20',
            rowOrder: 1,
            machine: '3',
            productCode: 'D86CSR10-T',
            speed: '1350',
            updatedAt: DateTime(2026, 8, 20),
          ),
        ],
      ),
    );
    await CalculationHistoryStorage.instance.saveAll([
      CalculationHistoryItem(
        formulaTitle: 'Hiệu số sợi',
        inputSummary: 'Chỉ số: 39.2',
        resultSummary: 'Hiệu số = 14.9',
        expression: '583.1 / 39.2 = 14.9',
        timestamp: DateTime(2026, 8, 20, 9, 0),
      ),
    ]);
    final persistedChatImg =
        await AiChatStorage.instance.persistSetupImage(chatSrc.path);
    await AiChatStorage.instance.saveSession(
      AiChatSession(
        id: 'chat_1',
        title: 'Đối chiếu: JC50 máy 2',
        technologyId: savedTech.id,
        technologyName: savedTech.name,
        createdAt: DateTime(2026, 8, 20, 10, 0),
        updatedAt: DateTime(2026, 8, 20, 10, 5),
        messages: [
          AiChatMessage(
            id: 'u1',
            isUser: true,
            text: 'So khớp ảnh máy 2',
            timestamp: DateTime(2026, 8, 20, 10, 0),
            attachments: [
              AiChatAttachment(
                filePath: persistedChatImg.filePath,
                fileName: persistedChatImg.fileName,
                label: 'ẢNH CHỤP CÀI ĐẶT THỰC TẾ #1',
              ),
            ],
          ),
          AiChatMessage(
            id: 'a1',
            isUser: false,
            text: 'KẾT LUẬN NHANH: KHỚP',
            timestamp: DateTime(2026, 8, 20, 10, 5),
          ),
        ],
      ),
    );

    final zipBytes = await AppBackupService.instance.exportZipBytes();
    final preview = AppBackupService.instance.inspectZipBytes(zipBytes);
    final asyncPreview =
        await AppBackupService.instance.inspectZipBytesAsync(zipBytes);
    expect(asyncPreview.techCount, preview.techCount);
    expect(asyncPreview.aiChatCount, preview.aiChatCount);
    expect(asyncPreview.imageCount, preview.imageCount);
    expect(preview.techCount, 1);
    expect(preview.noteCount, 1);
    expect(preview.speedCount, 1);
    expect(preview.calcHistoryCount, 1);
    expect(preview.aiChatCount, 1);
    expect(preview.techImages.length, 1);
    expect(preview.noteImages.length, 1);
    expect(preview.aiChatImages.length, 1);

    // Xóa sạch dữ liệu trên máy (giả lập cài lại app) rồi khôi phục
    await TechnologyStorage.instance.deleteItem(savedTech);
    await NoteStorage.instance.deleteNote(savedNote);
    await SpeedStorage.instance.clearAll();
    await CalculationHistoryStorage.instance.saveAll(const []);
    await AiChatStorage.instance.clearAll();

    expect(await TechnologyStorage.instance.loadAll(), isEmpty);
    expect(await NoteStorage.instance.loadAll(), isEmpty);
    expect((await SpeedStorage.instance.loadDataset()).entries, isEmpty);
    expect(await CalculationHistoryStorage.instance.loadAll(), isEmpty);
    expect(await AiChatStorage.instance.loadAllSessions(), isEmpty);

    final res = await AppBackupService.instance.restoreFromPreview(
      preview,
      replaceExisting: true,
    );
    expect(res.techCount, 1);
    expect(res.noteCount, 1);
    expect(res.speedCount, 1);
    expect(res.calcHistoryCount, 1);
    expect(res.aiChatCount, 1);
    expect(res.imageCount, 3);

    final restoredTech = await TechnologyStorage.instance.loadAll();
    expect(restoredTech.first.name, 'JC50 máy 2');
    final restoredTechImg = await TechnologyStorage.instance.resolveImageFile(
      restoredTech.first.imageFileNames.first,
    );
    expect(restoredTechImg.readAsBytesSync(), [10, 20, 30, 40]);

    final restoredNotes = await NoteStorage.instance.loadAll();
    expect(restoredNotes.first.title, 'Ca 1');
    final notesDir = await NoteStorage.instance.getImagesDir();
    final restoredNoteImg = File(
      '${notesDir.path}/${restoredNotes.first.imageFileNames.first}',
    );
    expect(restoredNoteImg.readAsBytesSync(), [50, 60, 70, 80]);

    final restoredSpeed = await SpeedStorage.instance.loadDataset();
    expect(restoredSpeed.entries.first.productCode, 'D86CSR10-T');

    final restoredCalc = await CalculationHistoryStorage.instance.loadAll();
    expect(restoredCalc.first.resultSummary, 'Hiệu số = 14.9');

    final restoredChat = await AiChatStorage.instance.loadAllSessions();
    expect(restoredChat.length, 1);
    expect(restoredChat.first.messages.last.text, 'KẾT LUẬN NHANH: KHỚP');
    final restoredChatFile = await AiChatStorage.instance.resolveAttachmentFile(
      restoredChat.first.messages.first.attachments.first,
    );
    expect(restoredChatFile.readAsBytesSync(), [90, 91, 92, 93]);

    // Gọi lại loadDataset() dùng cache RAM (identical instance) không đọc lại file
    final cachedSpeed = await SpeedStorage.instance.loadDataset();
    expect(identical(cachedSpeed, restoredSpeed), isTrue);
  });

  test('CalculationHistoryStorage lưu & đọc tối đa 100 phép tính offline', () async {
    final baseDir =
        Directory.systemTemp.createTempSync('yidoan_history_test_');
    CalculationHistoryStorage.instance.setBaseDirForTest(baseDir);
    addTearDown(() {
      CalculationHistoryStorage.instance.setBaseDirForTest(null);
      try {
        if (baseDir.existsSync()) baseDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final sample = List.generate(
      110,
      (i) => CalculationHistoryItem(
        formulaTitle: 'Hiệu số sợi',
        inputSummary: 'Chỉ số: ${30 + i}',
        resultSummary: 'Hiệu số = ${i + 1}',
        expression: '583.1 / ${30 + i}',
        timestamp: DateTime(2026, 8, 20, 10, i % 60),
      ),
    );

    await CalculationHistoryStorage.instance.saveAll(sample);
    final loaded = await CalculationHistoryStorage.instance.loadAll();
    expect(loaded.length, CalculationHistoryStorage.maxItems);
    expect(loaded.length, 100);
    expect(loaded.first.inputSummary, 'Chỉ số: 30');
  });

  test('TechnologyStorage, NoteStorage & AiChatStorage tuần tự hóa ghi đồng thời không mất dữ liệu',
      () async {
    final baseDir =
        Directory.systemTemp.createTempSync('yidoan_concurrent_store_');
    TechnologyStorage.instance.setBaseDirForTest(baseDir);
    NoteStorage.instance.setBaseDirForTest(baseDir);
    ClearerTechStorage.instance.setBaseDirForTest(baseDir);
    AiChatStorage.instance.setBaseDirForTest(baseDir);
    AiChatStorage.instance.setMemoryStoreForTest(enabled: false);
    addTearDown(() {
      TechnologyStorage.instance.setBaseDirForTest(null);
      NoteStorage.instance.setBaseDirForTest(null);
      ClearerTechStorage.instance.setBaseDirForTest(null);
      AiChatStorage.instance.setBaseDirForTest(null);
      try {
        if (baseDir.existsSync()) baseDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    await Future.wait([
      for (var i = 0; i < 6; i++)
        TechnologyStorage.instance.saveItem(
          name: 'CN $i',
          note: 'Ghi chú $i',
          retainedFileNames: const [],
          newSourcePaths: const [],
        ),
    ]);
    final techs = await TechnologyStorage.instance.loadAll();
    expect(techs.length, 6);

    await Future.wait([
      for (var i = 0; i < 5; i++)
        NoteStorage.instance.saveNote(
          title: 'Note $i',
          content: 'Nội dung $i',
          colorIndex: 0,
          isPinned: false,
        ),
    ]);
    final notes = await NoteStorage.instance.loadAll();
    expect(notes.length, 5);

    await Future.wait([
      for (var i = 0; i < 5; i++)
        AiChatStorage.instance.saveSession(
          AiChatSession(
            id: 'chat_conc_$i',
            title: 'Phiên $i',
            createdAt: DateTime(2026, 8, 20, 10, i),
            updatedAt: DateTime(2026, 8, 20, 10, i),
            messages: [
              AiChatMessage(
                id: 'm_$i',
                isUser: true,
                text: 'Máy $i',
                timestamp: DateTime(2026, 8, 20, 10, i),
              ),
            ],
          ),
        ),
    ]);
    final sessions = await AiChatStorage.instance.loadAllSessions();
    expect(sessions.length, 5);
  });
}
