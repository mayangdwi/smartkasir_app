import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/karyawan.dart';
import '../models/pelanggan.dart';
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
          version: 3,
          onCreate: _createDB,
          onUpgrade: _onUpgradeDB,
        ),
      );
    }

    final dbPath = await getDatabasesPath();
    final dbFilePath = join(dbPath, filePath);
    return openDatabase(
      dbFilePath,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _onUpgradeDB,
    );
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

  Future<void> _onUpgradeDB(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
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
    await _seedProdukAwal(db);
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
      where: 'nama_pelanggan LIKE ? OR nomor_wa LIKE ? OR kode_pelanggan LIKE ?',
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
