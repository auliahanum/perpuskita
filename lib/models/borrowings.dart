/// Satu data peminjaman (dari /api/peminjaman).
class Borrowing {
  final int id;
  final int bukuId;
  final String judul;
  final String penulis;
  final DateTime tanggalPinjam;
  final DateTime jatuhTempo;
  final DateTime? tanggalKembali;
  final bool terlambat;
  final bool punyaIsi;

  const Borrowing({
    required this.id,
    required this.bukuId,
    required this.judul,
    required this.penulis,
    required this.tanggalPinjam,
    required this.jatuhTempo,
    required this.tanggalKembali,
    required this.terlambat,
    this.punyaIsi = false,
  });

  factory Borrowing.fromJson(Map<String, dynamic> json) => Borrowing(
        id: json['id'] as int,
        bukuId: json['buku_id'] as int,
        judul: json['judul'] as String,
        penulis: json['penulis'] as String,
        tanggalPinjam: DateTime.parse(json['tanggal_pinjam'] as String).toLocal(),
        jatuhTempo: DateTime.parse(json['jatuh_tempo'] as String).toLocal(),
        tanggalKembali: json['tanggal_kembali'] == null
            ? null
            : DateTime.parse(json['tanggal_kembali'] as String).toLocal(),
        terlambat: json['terlambat'] == true,
        punyaIsi: json['punya_isi'] == true,
      );

  bool get sudahDikembalikan => tanggalKembali != null;

  /// Teks status untuk pinjaman yang masih aktif.
  String get statusAktif {
    final diff = jatuhTempo.difference(DateTime.now());
    final hari = (diff.inHours.abs() / 24).ceil();
    if (diff.isNegative) return 'Terlambat $hari hari';
    if (hari == 0) return 'Jatuh tempo hari ini';
    return 'Sisa $hari hari';
  }
}

String formatTanggal(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Hasil satu halaman dari GET /api/peminjaman.
class BorrowingPage {
  final List<Borrowing> items;
  final int page;
  final int limit;
  final int total;

  const BorrowingPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  bool get hasMore => page * limit < total;
}
