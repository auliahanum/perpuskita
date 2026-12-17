import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/borrowings.dart';
import '../service/api_service.dart';
import 'book_form_screen.dart';
import 'reader_screen.dart';

/// Dialog konfirmasi + panggilan DELETE /api/buku/:id.
/// Mengembalikan true kalau buku benar-benar terhapus.
Future<bool> konfirmasiHapusBuku(BuildContext context, Book b) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 36),
      title: const Text('Hapus buku?'),
      content: Text('"${b.judul}" akan dihapus permanen dari database.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await ApiService.deleteBuku(b.id);
    messenger.showSnackBar(
        SnackBar(content: Text('Buku "${b.judul}" berhasil dihapus')));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    return false;
  }
}

/// Halaman detail satu buku (READ) beserta aksi Ubah / Hapus (UPDATE / DELETE)
/// untuk pemilik buku, dan Pinjam / Kembalikan / Baca untuk semua pengguna.
///
/// Mengembalikan `true` lewat Navigator.pop kalau ada data yang berubah,
/// supaya daftar buku memuat ulang.
class BookDetailScreen extends StatefulWidget {
  final int bukuId;
  const BookDetailScreen({super.key, required this.bukuId});

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  Book? _book;
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await ApiService.getBuku(widget.bukuId);
      if (!mounted) return;
      setState(() {
        _book = b;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  bool get _milikSaya =>
      _book != null && _book!.userId == ApiService.currentUser?.id;

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _ubah() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => BookFormScreen(book: _book)),
    );
    if (saved == true && mounted) {
      _changed = true;
      _snack('Buku berhasil diperbarui');
      _load();
    }
  }

  Future<void> _hapus() async {
    final b = _book;
    if (b == null) return;
    final deleted = await konfirmasiHapusBuku(context, b);
    if (deleted && mounted) Navigator.pop(context, true);
  }

  Future<void> _pinjam() async {
    final b = _book!;
    setState(() => _busy = true);
    try {
      final p = await ApiService.pinjamBuku(b.id);
      _changed = true;
      _snack(
          'Berhasil meminjam. Kembalikan sebelum ${formatTanggal(p.jatuhTempo)}.');
    } catch (e) {
      _snack(e.toString());
    }
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _kembalikan() async {
    final b = _book!;
    setState(() => _busy = true);
    try {
      await ApiService.kembalikanBuku(b.peminjamanAktifId!);
      _changed = true;
      _snack('"${b.judul}" berhasil dikembalikan');
    } catch (e) {
      _snack(e.toString());
    }
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  void _baca() {
    final b = _book!;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(bukuId: b.id, judul: b.judul),
      ),
    );
  }

  Widget _baris(IconData icon, String label, String nilai) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[700]),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(color: Colors.grey[700])),
          ),
          Expanded(
            child: Text(nilai,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _book == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _book == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final b = _book!;
    final bisaBaca = b.punyaIsi && (b.sedangDipinjam || _milikSaya);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 110,
              height: 150,
              decoration: BoxDecoration(
                color: b.warna,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.menu_book, color: Colors.white, size: 56),
            ),
          ),
          const SizedBox(height: 20),
          Text(b.judul,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (_milikSaya)
                const Chip(
                  avatar: Icon(Icons.person, size: 16),
                  label: Text('Buku saya'),
                  visualDensity: VisualDensity.compact,
                ),
              if (b.sedangDipinjam)
                const Chip(
                  avatar: Icon(Icons.bookmark, size: 16),
                  label: Text('Sedang Anda pinjam'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _baris(Icons.tag, 'ID', '${b.id}'),
                  _baris(Icons.person_outline, 'Penulis', b.penulis),
                  _baris(Icons.calendar_today_outlined, 'Tahun terbit',
                      '${b.tahunTerbit}'),
                  _baris(Icons.inventory_2_outlined, 'Stok',
                      '${b.stok}${b.tersedia ? '' : ' (habis)'}'),
                  _baris(Icons.chrome_reader_mode_outlined, 'Isi bacaan',
                      b.punyaIsi ? 'Tersedia' : 'Belum ada'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (b.punyaIsi && !bisaBaca)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Pinjam buku ini untuk bisa membacanya.',
                  style: TextStyle(color: Colors.grey)),
            ),
          if (bisaBaca) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.chrome_reader_mode),
                label: const Text('Baca Buku'),
                onPressed: _baca,
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            child: b.sedangDipinjam
                ? OutlinedButton.icon(
                    icon: const Icon(Icons.undo),
                    label: const Text('Kembalikan Buku'),
                    onPressed: _busy ? null : _kembalikan,
                  )
                : OutlinedButton.icon(
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: Text(b.tersedia ? 'Pinjam Buku' : 'Stok habis'),
                    onPressed: (_busy || !b.tersedia) ? null : _pinjam,
                  ),
          ),
          const Divider(height: 40),
          Text('Kelola data',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          if (_milikSaya)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Ubah'),
                    onPressed: _busy ? null : _ubah,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style:
                        FilledButton.styleFrom(backgroundColor: Colors.red),
                    icon: const Icon(Icons.delete),
                    label: const Text('Hapus'),
                    onPressed: _busy ? null : _hapus,
                  ),
                ),
              ],
            )
          else
            const Row(
              children: [
                Icon(Icons.lock_outline, size: 18, color: Colors.grey),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Buku ini ditambahkan pengguna lain, jadi hanya bisa dilihat.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Buku'),
          actions: [
            if (_book != null && _milikSaya) ...[
              IconButton(
                tooltip: 'Ubah',
                icon: const Icon(Icons.edit),
                onPressed: _busy ? null : _ubah,
              ),
              IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete),
                onPressed: _busy ? null : _hapus,
              ),
            ],
          ],
        ),
        body: _body(),
      ),
    );
  }
}
