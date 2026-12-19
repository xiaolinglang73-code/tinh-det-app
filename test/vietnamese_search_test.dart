import 'package:det_app/utils/vietnamese_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VietnameseSearch', () {
    test('chuẩn hóa bỏ dấu tiếng Việt và chữ thường', () {
      expect(
        VietnameseSearch.normalize('  Vải Chéo  2/1 — Định Lượng  '),
        'vai cheo 2/1 — dinh luong',
      );
    });

    test('tìm không dấu khớp tên công nghệ có dấu', () {
      final score = VietnameseSearch.matchScore(
        query: 'cheo 2/1',
        name: 'Vải Chéo 2/1 Cotton',
      );
      expect(score, greaterThan(0));
    });

    test('tìm gọn bỏ dấu gạch nối (cn01 khớp CN-01)', () {
      final score = VietnameseSearch.matchScore(
        query: 'cn01',
        name: 'CN-01 Kate 40',
      );
      expect(score, greaterThan(0));
    });

    test('ưu tiên khớp tên chính xác cao hơn khớp ghi chú', () {
      final exactNameScore = VietnameseSearch.matchScore(
        query: 'kate 40',
        name: 'Kate 40',
      );
      final noteOnlyScore = VietnameseSearch.matchScore(
        query: 'kate 40',
        name: 'CN-09',
        note: 'Dùng cho vải kate 40 khổ 1m6',
      );

      expect(exactNameScore, greaterThan(noteOnlyScore));
      expect(noteOnlyScore, greaterThan(0));
    });

    test('sắp xếp tự nhiên Tên A–Z không phân biệt dấu và đúng thứ tự số', () {
      final list = ['jc5', 'CN-10', 'CN-2', 'Áo', 'a'];
      list.sort(VietnameseSearch.compareNatural);
      expect(list, ['a', 'Áo', 'CN-2', 'CN-10', 'jc5']);
    });
  });
}
