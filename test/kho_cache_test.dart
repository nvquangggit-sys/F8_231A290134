import 'dart:io';

import 'package:f8_231a290134/data/kho_cache.dart';
import 'package:f8_231a290134/models/bai_viet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory thuMuc;
  late String duongDan;
  late KhoCache cache;

  final mau = [
    const BaiViet(
        id: 1,
        idTacGia: 1,
        tieuDe: 'Tiêu đề một',
        noiDung: 'Nội dung một có tiếng Việt'),
    const BaiViet(
        id: 2,
        idTacGia: 3,
        tieuDe: 'Tiêu đề hai – “đặc biệt”',
        noiDung: 'Dòng 1\nDòng 2'),
  ];

  setUp(() async {
    thuMuc = await Directory.systemTemp.createTemp('f8_cache_test_');
    duongDan = p.join(thuMuc.path, 'f8_test.db');
    cache = KhoCache(factory: databaseFactoryFfi, duongDan: duongDan);
  });

  tearDown(() async {
    await cache.dong();
    if (await thuMuc.exists()) {
      await thuMuc.delete(recursive: true);
    }
  });

  test('đọc khi chưa có dữ liệu trả về rỗng, không lỗi', () async {
    final kq = await cache.doc();
    expect(kq.rong, isTrue);
    expect(kq.luuLuc, isNull);
  });

  test('lưu rồi đọc lại đúng thứ tự và nội dung tiếng Việt', () async {
    final luc = DateTime(2026, 12, 24, 9, 30, 15);
    await cache.luu(mau, luc);

    final kq = await cache.doc();

    expect(kq.rong, isFalse);
    expect(kq.danhSach, hasLength(2));
    expect(kq.danhSach[0].id, 1);
    expect(kq.danhSach[0].tieuDe, 'Tiêu đề một');
    expect(kq.danhSach[1].tieuDe, 'Tiêu đề hai – “đặc biệt”');
    expect(kq.danhSach[1].noiDung, 'Dòng 1\nDòng 2');
    expect(kq.luuLuc?.toLocal(), luc);
  });

  test('lưu lần sau ghi đè toàn bộ, không nhân đôi dòng cũ', () async {
    await cache.luu(mau, DateTime(2026, 12, 24, 9, 0));
    await cache.luu(
      [const BaiViet(id: 9, idTacGia: 2, tieuDe: 'Mới', noiDung: 'Mới')],
      DateTime(2026, 12, 24, 10, 0),
    );

    final kq = await cache.doc();

    expect(kq.danhSach, hasLength(1));
    expect(kq.danhSach.single.id, 9);
    expect(kq.luuLuc?.toLocal(), DateTime(2026, 12, 24, 10, 0));
  });

  test('lưu danh sách rỗng xóa bản cũ', () async {
    await cache.luu(mau, DateTime(2026, 12, 24));
    await cache.luu(const [], DateTime(2026, 12, 24, 11));
    final kq = await cache.doc();
    expect(kq.rong, isTrue);
  });

  test('xoa() xóa hết bản ghi', () async {
    await cache.luu(mau, DateTime(2026, 12, 24));
    await cache.xoa();
    expect((await cache.doc()).rong, isTrue);
  });

  test('đóng rồi mở lại vẫn đọc được dữ liệu trên đĩa', () async {
    await cache.luu(mau, DateTime(2026, 12, 24, 12, 0));
    await cache.dong();

    final cache2 = KhoCache(factory: databaseFactoryFfi, duongDan: duongDan);
    final kq = await cache2.doc();
    await cache2.dong();

    expect(kq.danhSach, hasLength(2));
    expect(kq.danhSach.first.tieuDe, 'Tiêu đề một');
  });
}
