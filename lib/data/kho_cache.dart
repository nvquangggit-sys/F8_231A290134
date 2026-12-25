// lib/data/kho_cache.dart
//
// Bài nâng cao Lab F8: lưu bản sao danh sách bài viết vào SQLite (sqflite)
// để khi mất mạng vẫn đọc lại được — nối tiếp kỹ thuật sqflite của Lab F7.
// Đây là NƠI DUY NHẤT chứa câu SQL của phần cache.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/bai_viet.dart';

class DuLieuCache {
  final List<BaiViet> danhSach;
  final DateTime? luuLuc;

  const DuLieuCache(this.danhSach, this.luuLuc);

  bool get rong => danhSach.isEmpty;
}

class KhoCache {
  static const String _tenDb = 'f8_tin_tuc_cache.db';
  static const String _bang = 'bai_viet_cache';
  static const int _phienBan = 1;

  final DatabaseFactory _factory;
  final String? duongDan;
  Database? _db;

  KhoCache({DatabaseFactory? factory, this.duongDan})
      : _factory = factory ?? databaseFactory;

  Future<Database> _mo() async {
    final dangMo = _db;
    if (dangMo != null && dangMo.isOpen) return dangMo;

    final duongDan = this.duongDan ??
        p.join(await _factory.getDatabasesPath(), _tenDb);
    final db = await _factory.openDatabase(
      duongDan,
      options: OpenDatabaseOptions(
        version: _phienBan,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $_bang (
              id INTEGER PRIMARY KEY,
              id_tac_gia INTEGER NOT NULL,
              tieu_de TEXT NOT NULL,
              noi_dung TEXT NOT NULL,
              luu_luc TEXT NOT NULL
            )
          ''');
        },
      ),
    );
    _db = db;
    return db;
  }

  /// Ghi đè toàn bộ bản sao bằng danh sách mới nhất. Transaction bảo đảm
  /// không lúc nào người đọc thấy danh sách dở dang.
  Future<void> luu(List<BaiViet> ds, DateTime luc) async {
    final db = await _mo();
    final iso = luc.toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.delete(_bang);
      final batch = txn.batch();
      for (final b in ds) {
        batch.insert(_bang, {
          'id': b.id,
          'id_tac_gia': b.idTacGia,
          'tieu_de': b.tieuDe,
          'noi_dung': b.noiDung,
          'luu_luc': iso,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<DuLieuCache> doc() async {
    final db = await _mo();
    final rows = await db.query(_bang, orderBy: 'id ASC');
    if (rows.isEmpty) return const DuLieuCache([], null);

    final ds = <BaiViet>[];
    for (final r in rows) {
      ds.add(BaiViet(
        id: (r['id'] as num?)?.toInt() ?? 0,
        idTacGia: (r['id_tac_gia'] as num?)?.toInt() ?? 0,
        tieuDe: (r['tieu_de'] as String?) ?? '',
        noiDung: (r['noi_dung'] as String?) ?? '',
      ));
    }
    final luc = DateTime.tryParse((rows.first['luu_luc'] as String?) ?? '');
    return DuLieuCache(ds, luc?.toLocal());
  }

  Future<void> xoa() async {
    final db = await _mo();
    await db.delete(_bang);
  }

  Future<void> dong() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
