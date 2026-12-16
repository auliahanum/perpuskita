import 'package:flutter/material.dart';

/// Sesuai tabel `buku` di backend:
/// id, judul, penulis, tahun_terbit, stok.
class Book {
  final int id;
  final int userId; // pengguna yang menambahkan buku
  final String judul;
  final String penulis;
  final int tahunTerbit;
  final int stok;

  /// true kalau buku ini punya isi bacaan
  final bool punyaIsi;

  /// id pinjaman aktif milik pengguna yang login (null = tidak sedang meminjam)
  final int? peminjamanAktifId;

  const Book({
    required this.id,
    required this.userId,
    required this.judul,
    required this.penulis,
    required this.tahunTerbit,
    required this.stok,
    this.punyaIsi = false,
    this.peminjamanAktifId,
  });

  factory Book.fromJson(Map<String, dynamic> json) => Book(
        id: json['id'] as int,
        userId: json['user_id'] as int,
        judul: json['judul'] as String,
        penulis: json['penulis'] as String,
        tahunTerbit: json['tahun_terbit'] as int,
        stok: json['stok'] as int,
        punyaIsi: json['punya_isi'] == true,
        peminjamanAktifId: json['peminjaman_aktif_id'] as int?,
      );

  bool get tersedia => stok > 0;
  bool get sedangDipinjam => peminjamanAktifId != null;

  static const _palette = <Color>[
    Colors.orange,
    Colors.brown,
    Colors.teal,
    Colors.indigo,
    Colors.blueGrey,
    Colors.blue,
    Colors.red,
    Colors.green,
  ];

  /// Warna sampul, konsisten per buku (diturunkan dari id).
  Color get warna => _palette[id % _palette.length];
}

/// Isi buku untuk dibaca (GET /api/buku/:id/baca).
class BookContent {
  final int id;
  final String judul;
  final String penulis;
  final String isi;

  const BookContent({
    required this.id,
    required this.judul,
    required this.penulis,
    required this.isi,
  });

  factory BookContent.fromJson(Map<String, dynamic> json) => BookContent(
        id: json['id'] as int,
        judul: json['judul'] as String,
        penulis: json['penulis'] as String,
        isi: json['isi'] as String,
      );
}

/// Hasil satu halaman dari GET /api/buku.
class BookPage {
  final List<Book> items;
  final int page;
  final int limit;
  final int total;

  const BookPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  bool get hasMore => page * limit < total;
}
