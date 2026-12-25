import 'package:f8_231a290134/models/bai_viet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BaiViet.fromJson', () {
    test('đọc đúng JSON chuẩn', () {
      final b = BaiViet.fromJson({
        'id': 10,
        'userId': 3,
        'title': '  Tiêu đề thật  ',
        'body': '  Nội dung thật  ',
      });
      expect(b.id, 10);
      expect(b.idTacGia, 3);
      expect(b.tieuDe, 'Tiêu đề thật');
      expect(b.noiDung, 'Nội dung thật');
    });

    test('chịu được id/userId dạng chuỗi, số thực hoặc null', () {
      final b1 = BaiViet.fromJson({
        'id': '42',
        'userId': '7',
        'title': 'A',
        'body': 'B',
      });
      final b2 = BaiViet.fromJson({
        'id': 9.7,
        'userId': 2.0,
        'title': 'A',
        'body': 'B',
      });
      final b3 = BaiViet.fromJson({'title': 'A', 'body': 'B'});
      expect(b1.id, 42);
      expect(b1.idTacGia, 7);
      expect(b2.id, 9);
      expect(b2.idTacGia, 2);
      expect(b3.id, 0);
      expect(b3.idTacGia, 0);
    });

    test('thiếu hoặc rỗng title/body có giá trị mặc định, không null', () {
      final b = BaiViet.fromJson({
        'id': 1,
        'userId': 1,
        'title': '   ',
        'body': null,
      });
      expect(b.tieuDe, '(không có tiêu đề)');
      expect(b.noiDung, '');
      final b2 = BaiViet.fromJson({'id': 2, 'userId': 1});
      expect(b2.tieuDe, '(không có tiêu đề)');
      expect(b2.noiDung, '');
    });

    test('giữ nguyên tiếng Việt có dấu và ký tự đặc biệt', () {
      final b = BaiViet.fromJson({
        'id': 3,
        'userId': 1,
        'title': 'Cà phê sữa & bánh mì – “đặc biệt” 🎉',
        'body': 'Dòng 1\nDòng 2: <b>không phải HTML</b>',
      });
      expect(b.tieuDe, 'Cà phê sữa & bánh mì – “đặc biệt” 🎉');
      expect(b.noiDung, 'Dòng 1\nDòng 2: <b>không phải HTML</b>');
      expect(b.toJson()['userId'], 1);
    });
  });

  group('TacGia.fromJson', () {
    test('đọc đúng tên và email', () {
      final tg = TacGia.fromJson(
          {'id': '5', 'name': 'Nguyễn Văn A', 'email': 'a@vidu.vn'});
      expect(tg.id, 5);
      expect(tg.ten, 'Nguyễn Văn A');
      expect(tg.email, 'a@vidu.vn');
    });

    test('thiếu trường thì có đường lui, không crash', () {
      final tg = TacGia.fromJson({'id': null, 'name': null, 'email': ''});
      expect(tg.id, 0);
      expect(tg.ten, 'Ẩn danh');
      expect(tg.email, '');
    });
  });
}
