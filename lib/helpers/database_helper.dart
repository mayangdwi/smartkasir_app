import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/karyawan.dart';
import '../models/pelanggan.dart';
import '../models/transaksi.dart';
import '../models/produk.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) {
      await _seedProdukAwal(_database!);
      return _database!;
    }
    _database = await _initDB('smartkasir.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return databaseFactory.openDatabase(
        filePath,
        options: OpenDatabaseOptions(
          version: 4,
          onConfigure: _configureDatabase,
          onCreate: _createDB,
          onUpgrade: _onUpgradeDB,
        ),
      );
    }

    final dbPath = await getDatabasesPath();
    final dbFilePath = join(dbPath, filePath);
    return openDatabase(
      dbFilePath,
      version: 4,
      onConfigure: _configureDatabase,
      onCreate: _createDB,
      onUpgrade: _onUpgradeDB,
    );
  }

  Future<void> _configureDatabase(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE produk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_produk TEXT UNIQUE,
        nama_produk TEXT NOT NULL,
        kategori TEXT NOT NULL,
        harga_beli REAL NOT NULL,
        harga_jual REAL NOT NULL,
        stok INTEGER NOT NULL,
        gambar_path TEXT,
        diskon_persen INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');

    await _createKaryawanTable(db);
    await _createPelangganTable(db);
    await _createTransaksiTables(db);
    await _seedProdukAwal(db);

    await db.rawInsert('''
      INSERT INTO karyawan (nama_karyawan, pin, peran)
      VALUES ('Ahmad Kasir', '1234', 'Kasir')
    ''');
    await db.rawInsert('''
      INSERT INTO karyawan (nama_karyawan, pin, peran)
      VALUES ('Siti Supervisor', '8888', 'Manajer')
    ''');
    await _seedPelangganAwal(db);
    await _seedTransaksiAwal(db);
  }

  Future<void> _createTransaksiTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nomor_faktur TEXT UNIQUE NOT NULL,
        tanggal_transaksi TEXT NOT NULL,
        id_karyawan INTEGER NOT NULL,
        id_pelanggan INTEGER,
        total_item INTEGER NOT NULL,
        total_belanja REAL NOT NULL,
        nominal_bayar REAL NOT NULL,
        nominal_kembali REAL NOT NULL,
        metode_pembayaran TEXT NOT NULL,
        status_transaksi TEXT NOT NULL DEFAULT 'SELESAI',
        FOREIGN KEY (id_karyawan) REFERENCES karyawan(id) ON DELETE RESTRICT,
        FOREIGN KEY (id_pelanggan) REFERENCES pelanggan(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS detail_transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        id_transaksi INTEGER NOT NULL,
        id_produk INTEGER NOT NULL,
        nama_produk TEXT NOT NULL,
        harga_satuan REAL NOT NULL,
        jumlah_qty INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (id_transaksi) REFERENCES transaksi(id) ON DELETE CASCADE,
        FOREIGN KEY (id_produk) REFERENCES produk(id) ON DELETE RESTRICT
      )
    ''');
  }

  Future<void> _seedProdukAwal(Database db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM produk');
    if ((Sqflite.firstIntValue(rows) ?? 0) == 0) {
      for (final produk in produkAwalSQLite) {
        await db.insert('produk', produk.toMap());
      }
    }
  }

  Future<void> _createPelangganTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pelanggan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_pelanggan TEXT UNIQUE NOT NULL,
        nama_pelanggan TEXT NOT NULL,
        nomor_wa TEXT NOT NULL,
        alamat TEXT NOT NULL,
        latitude REAL,
        longitude REAL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seedPelangganAwal(Database db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM pelanggan');
    if ((Sqflite.firstIntValue(rows) ?? 0) != 0) return;
    await db.insert('pelanggan', {
      'kode_pelanggan': 'CUST-001',
      'nama_pelanggan': 'Warung Bu Siti',
      'nomor_wa': '081234567890',
      'alamat': 'Jl. Hasan Basri No. 12, Banjarmasin',
      'latitude': -3.298280,
      'longitude': 114.588820,
      'created_at': '2026-11-01 09:00:00',
    });
    await db.insert('pelanggan', {
      'kode_pelanggan': 'CUST-002',
      'nama_pelanggan': 'Budi Santoso',
      'nomor_wa': '085712345678',
      'alamat': 'Jl. Kayu Tangi II No. 45, Banjarmasin',
      'latitude': -3.295410,
      'longitude': 114.582150,
      'created_at': '2026-11-02 10:30:00',
    });
  }

  Future<void> _seedTransaksiAwal(Database db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM transaksi');
    if ((Sqflite.firstIntValue(rows) ?? 0) != 0) return;

    final now = DateTime.now();
    final dateCode =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final timestamp = now.toIso8601String();
    final firstId = await db.insert('transaksi', {
      'nomor_faktur': 'INV-$dateCode-001',
      'tanggal_transaksi': timestamp,
      'id_karyawan': 1,
      'id_pelanggan': 1,
      'total_item': 2,
      'total_belanja': 33000.0,
      'nominal_bayar': 50000.0,
      'nominal_kembali': 17000.0,
      'metode_pembayaran': 'TUNAI',
      'status_transaksi': 'SELESAI',
    });
    await db.insert('detail_transaksi', {
      'id_transaksi': firstId,
      'id_produk': 1,
      'nama_produk': 'Kopi Susu Gula Aren 250ml',
      'harga_satuan': 18000.0,
      'jumlah_qty': 1,
      'subtotal': 18000.0,
    });
    await db.insert('detail_transaksi', {
      'id_transaksi': firstId,
      'id_produk': 2,
      'nama_produk': 'Roti Bakar Cokelat Keju',
      'harga_satuan': 15000.0,
      'jumlah_qty': 1,
      'subtotal': 15000.0,
    });

    final secondId = await db.insert('transaksi', {
      'nomor_faktur': 'INV-$dateCode-002',
      'tanggal_transaksi': timestamp,
      'id_karyawan': 1,
      'id_pelanggan': 2,
      'total_item': 3,
      'total_belanja': 29000.0,
      'nominal_bayar': 30000.0,
      'nominal_kembali': 1000.0,
      'metode_pembayaran': 'TUNAI',
      'status_transaksi': 'SELESAI',
    });
    await db.insert('detail_transaksi', {
      'id_transaksi': secondId,
      'id_produk': 4,
      'nama_produk': 'Air Mineral 600ml',
      'harga_satuan': 5000.0,
      'jumlah_qty': 1,
      'subtotal': 5000.0,
    });
    await db.insert('detail_transaksi', {
      'id_transaksi': secondId,
      'id_produk': 5,
      'nama_produk': 'Keripik Kentang Balado 100g',
      'harga_satuan': 12000.0,
      'jumlah_qty': 2,
      'subtotal': 24000.0,
    });
  }

  Future<void> _createKaryawanTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS karyawan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_karyawan TEXT NOT NULL,
        pin TEXT NOT NULL,
        peran TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgradeDB(Database db, int oldVersion, int newVersion) async {
    await _createKaryawanTable(db);
    if (oldVersion < 2) {
      final existing = await db.query('karyawan', limit: 1);
      if (existing.isEmpty) {
        await db.rawInsert('''
          INSERT INTO karyawan (nama_karyawan, pin, peran)
          VALUES ('Ahmad Kasir', '1234', 'Kasir')
        ''');
        await db.rawInsert('''
          INSERT INTO karyawan (nama_karyawan, pin, peran)
          VALUES ('Siti Supervisor', '8888', 'Manajer')
        ''');
      }
    }
    if (oldVersion < 3) {
      await _createPelangganTable(db);
      await _seedPelangganAwal(db);
    }
    if (oldVersion < 4) {
      await _createTransaksiTables(db);
      await _seedTransaksiAwal(db);
    }
    await _seedProdukAwal(db);
  }

  Future<int> simpanTransaksi(
    Transaksi transaksi,
    List<DetailTransaksi> details,
  ) async {
    if (details.isEmpty) {
      throw ArgumentError('Transaksi harus memiliki minimal satu item.');
    }

    final db = await database;
    return db.transaction<int>((txn) async {
      for (final item in details) {
        if (item.jumlahQty <= 0) {
          throw StateError('Jumlah item harus lebih besar dari nol.');
        }
        final productRows = await txn.query(
          'produk',
          columns: ['stok'],
          where: 'id = ?',
          whereArgs: [item.idProduk],
          limit: 1,
        );
        if (productRows.isEmpty) {
          throw StateError('Produk ${item.namaProduk} tidak ditemukan.');
        }
        final stock = productRows.first['stok'] as int;
        if (stock < item.jumlahQty) {
          throw StateError(
            'Stok ${item.namaProduk} tidak mencukupi (tersisa $stock).',
          );
        }
      }

      final transactionId = await txn.insert('transaksi', transaksi.toMap());
      for (final item in details) {
        await txn.insert(
          'detail_transaksi',
          DetailTransaksi(
            idTransaksi: transactionId,
            idProduk: item.idProduk,
            namaProduk: item.namaProduk,
            hargaSatuan: item.hargaSatuan,
            jumlahQty: item.jumlahQty,
            subtotal: item.subtotal,
          ).toMap(),
        );
        final updatedRows = await txn.rawUpdate(
          'UPDATE produk SET stok = stok - ? WHERE id = ? AND stok >= ?',
          [item.jumlahQty, item.idProduk, item.jumlahQty],
        );
        if (updatedRows != 1) {
          throw StateError('Stok ${item.namaProduk} berubah. Coba lagi.');
        }
      }
      return transactionId;
    });
  }

  Future<List<Transaksi>> getAllTransaksi() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT t.*, k.nama_karyawan AS nama_karyawan,
             p.nama_pelanggan AS nama_pelanggan
      FROM transaksi t
      LEFT JOIN karyawan k ON t.id_karyawan = k.id
      LEFT JOIN pelanggan p ON t.id_pelanggan = p.id
      ORDER BY t.id DESC
    ''');
    return rows.map(Transaksi.fromMap).toList();
  }

  Future<List<DetailTransaksi>> getDetailTransaksi(int transactionId) async {
    final db = await database;
    final rows = await db.query(
      'detail_transaksi',
      where: 'id_transaksi = ?',
      whereArgs: [transactionId],
      orderBy: 'id ASC',
    );
    return rows.map(DetailTransaksi.fromMap).toList();
  }

  Future<Map<String, dynamic>> getRingkasanOmzetHariIni() async {
    final db = await database;
    final now = DateTime.now();
    final prefix =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_belanja), 0) AS total_omzet,
             COUNT(*) AS total_transaksi,
             COALESCE(SUM(total_item), 0) AS total_item_terjual
      FROM transaksi
      WHERE tanggal_transaksi LIKE ? AND status_transaksi = 'SELESAI'
    ''',
      ['$prefix%'],
    );
    final summary = rows.first;
    return {
      'total_omzet': (summary['total_omzet'] as num).toDouble(),
      'total_transaksi': summary['total_transaksi'] as int,
      'total_item_terjual': summary['total_item_terjual'] as int,
    };
  }

  Future<String> generateNomorFaktur() async {
    final db = await database;
    final now = DateTime.now();
    final dateCode =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'INV-$dateCode-';
    final rows = await db.rawQuery(
      'SELECT COALESCE(MAX(CAST(SUBSTR(nomor_faktur, ?) AS INTEGER)), 0) AS last_number FROM transaksi WHERE nomor_faktur LIKE ?',
      [prefix.length + 1, '$prefix%'],
    );
    final next = (rows.first['last_number'] as int? ?? 0) + 1;
    return '$prefix${next.toString().padLeft(3, '0')}';
  }

  Future<List<Map<String, dynamic>>> getTopProdukTerlaris({
    int limit = 5,
  }) async {
    final db = await database;
    final safeLimit = limit.clamp(1, 100);
    return db.rawQuery(
      '''
      SELECT id_produk, nama_produk,
             COALESCE(SUM(jumlah_qty), 0) AS total_qty,
             COALESCE(SUM(subtotal), 0) AS total_omzet
      FROM detail_transaksi
      INNER JOIN transaksi ON transaksi.id = detail_transaksi.id_transaksi
      WHERE transaksi.status_transaksi = 'SELESAI'
      GROUP BY id_produk, nama_produk
      ORDER BY total_qty DESC, total_omzet DESC
      LIMIT ?
    ''',
      [safeLimit],
    );
  }

  Future<int> insertPelanggan(Pelanggan pelanggan) async {
    final db = await database;
    return db.insert('pelanggan', pelanggan.toMap());
  }

  Future<List<Pelanggan>> getAllPelanggan() async {
    final db = await database;
    final rows = await db.query('pelanggan', orderBy: 'id DESC');
    return rows.map(Pelanggan.fromMap).toList();
  }

  Future<List<Pelanggan>> searchPelanggan(String keyword) async {
    final db = await database;
    final rows = await db.query(
      'pelanggan',
      where:
          'nama_pelanggan LIKE ? OR nomor_wa LIKE ? OR kode_pelanggan LIKE ?',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
      orderBy: 'id DESC',
    );
    return rows.map(Pelanggan.fromMap).toList();
  }

  Future<int> updatePelanggan(Pelanggan pelanggan) async {
    final db = await database;
    return db.update(
      'pelanggan',
      pelanggan.toMap(),
      where: 'id = ?',
      whereArgs: [pelanggan.id],
    );
  }

  Future<int> deletePelanggan(int id) async {
    final db = await database;
    return db.delete('pelanggan', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countPelanggan() async {
    final db = await database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM pelanggan');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  // CRUD tabel karyawan
  Future<int> insertKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return db.insert('karyawan', karyawan.toMap());
  }

  Future<List<Karyawan>> getAllKaryawan() async {
    final db = await instance.database;
    final result = await db.query('karyawan', orderBy: 'id ASC');
    return result.map((json) => Karyawan.fromMap(json)).toList();
  }

  Future<int> updateKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return db.update(
      'karyawan',
      karyawan.toMap(),
      where: 'id = ?',
      whereArgs: [karyawan.id],
    );
  }

  Future<int> deleteKaryawan(int id) async {
    final db = await instance.database;
    return db.delete('karyawan', where: 'id = ?', whereArgs: [id]);
  }

  // CRUD tabel produk dari Minggu 11
  Future<int> insertProduk(Produk produk) async {
    final db = await instance.database;
    return db.insert(
      'produk',
      produk.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Produk>> getAllProduk() async {
    final db = await instance.database;
    final result = await db.query('produk', orderBy: 'id DESC');
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> getProdukByKategori(String kategori) async {
    if (kategori == 'Semua') return getAllProduk();
    final db = await instance.database;
    final result = await db.query(
      'produk',
      where: 'kategori = ?',
      whereArgs: [kategori],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> searchProduk(String keyword) async {
    final db = await instance.database;
    final result = await db.query(
      'produk',
      where: 'nama_produk LIKE ?',
      whereArgs: ['%$keyword%'],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<int> updateProduk(Produk produk) async {
    final db = await instance.database;
    return db.update(
      'produk',
      produk.toMap(),
      where: 'id = ?',
      whereArgs: [produk.id],
    );
  }

  Future<int> deleteProduk(int id) async {
    final db = await instance.database;
    return db.delete('produk', where: 'id = ?', whereArgs: [id]);
  }
}
