import 'dart:async';

import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/borrowings.dart';
import '../service/api_service.dart';
import 'book_form_screen.dart';
import 'reader_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollC = ScrollController();
  final List<Book> _books = [];

  Timer? _debounce;
  String _query = '';
  int _page = 1;
  int _total = 0;
  bool _hasMore = false;
  bool _loading = true; // muat pertama / cari ulang
  bool _loadingMore = false;
  String? _error;

  // Mencegah hasil request lama menimpa hasil pencarian yang lebih baru.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _scrollC.addListener(_onScroll);
    _loadUser();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollC.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    if (ApiService.currentUser != null) return;
    try {
      await ApiService.getProfile();
      if (mounted) setState(() {});
    } catch (_) {
      // gagal ambil nama tidak fatal; sesi kedaluwarsa ditangani ApiService
    }
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await ApiService.listBuku(q: _query, page: 1);
      if (!mounted || id != _requestId) return;
      setState(() {
        _books
          ..clear()
          ..addAll(res.items);
        _page = res.page;
        _total = res.total;
        _hasMore = res.hasMore;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final id = _requestId;
    setState(() => _loadingMore = true);

    try {
      final res = await ApiService.listBuku(q: _query, page: _page + 1);
      if (!mounted || id != _requestId) return;
      setState(() {
        _books.addAll(res.items);
        _page = res.page;
        _total = res.total;
        _hasMore = res.hasMore;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _onScroll() {
    if (_scrollC.position.pixels >= _scrollC.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _query = v;
      _load();
    });
  }

  Future<void> _openForm([Book? book]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => BookFormScreen(book: book)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(book == null
            ? 'Buku berhasil ditambahkan'
            : 'Buku berhasil diperbarui'),
      ));
      _load();
    }
  }

  Future<void> _confirmDelete(Book b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus buku?'),
        content: Text('"${b.judul}" akan dihapus permanen.'),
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
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiService.deleteBuku(b.id);
      messenger.showSnackBar(
          const SnackBar(content: Text('Buku berhasil dihapus')));
      _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  /// Ambil ulang satu buku dan ganti di daftar (stok & status pinjam berubah).
  Future<void> _refreshItem(int id) async {
    try {
      final baru = await ApiService.getBuku(id);
      final i = _books.indexWhere((x) => x.id == id);
      if (i >= 0 && mounted) setState(() => _books[i] = baru);
    } catch (_) {
      // gagal menyegarkan satu item tidak fatal
    }
  }

  void _baca(Book b) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(bukuId: b.id, judul: b.judul),
      ),
    );
  }

  Future<void> _pinjam(Book b) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final p = await ApiService.pinjamBuku(b.id);
      messenger.showSnackBar(SnackBar(
        content: Text(
            'Berhasil meminjam "${b.judul}". Kembalikan sebelum ${formatTanggal(p.jatuhTempo)}.'),
      ));
      await _refreshItem(b.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      await _refreshItem(b.id); // stok mungkin berubah oleh pengguna lain
    }
  }

  Future<void> _kembalikan(Book b) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiService.kembalikanBuku(b.peminjamanAktifId!);
      messenger.showSnackBar(
          SnackBar(content: Text('"${b.judul}" berhasil dikembalikan')));
      await _refreshItem(b.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      await _refreshItem(b.id);
    }
  }

  void _detail(Book b) {
    final milikSaya = b.userId == ApiService.currentUser?.id;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.judul,
                style: Theme.of(ctx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Penulis   : ${b.penulis}'),
            Text('Tahun      : ${b.tahunTerbit}'),
            Text('Stok         : ${b.stok}'
                '${b.tersedia ? "" : " (habis)"}'),
            const SizedBox(height: 20),
            if (b.punyaIsi && (b.sedangDipinjam || milikSaya)) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.chrome_reader_mode),
                  label: const Text('Baca Buku'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _baca(b);
                  },
                ),
              ),
              const SizedBox(height: 12),
            ] else if (b.punyaIsi) ...[
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Pinjam buku ini untuk bisa membacanya.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
            SizedBox(
              width: double.infinity,
              child: b.sedangDipinjam
                  ? FilledButton.icon(
                      icon: const Icon(Icons.undo),
                      label: const Text('Kembalikan Buku'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _kembalikan(b);
                      },
                    )
                  : FilledButton.icon(
                      icon: const Icon(Icons.bookmark_add),
                      label: Text(b.tersedia ? 'Pinjam Buku' : 'Stok habis'),
                      onPressed: b.tersedia
                          ? () {
                              Navigator.pop(ctx);
                              _pinjam(b);
                            }
                          : null,
                    ),
            ),
            if (milikSaya) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      label: const Text('Hapus',
                          style: TextStyle(color: Colors.red)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _confirmDelete(b);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.edit),
                      label: const Text('Ubah'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openForm(b);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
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

    if (_books.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(_query.isEmpty
                  ? 'Belum ada buku.\nTekan + untuk menambah.'
                  : 'Buku tidak ditemukan'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scrollC,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
        itemCount: _books.length + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= _books.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final b = _books[i];
          return Card(
            child: ListTile(
              onTap: () => _detail(b),
              leading: Container(
                width: 44,
                height: 56,
                decoration: BoxDecoration(
                  color: b.warna,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.menu_book, color: Colors.white),
              ),
              title: Text(b.judul, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${b.penulis} • ${b.tahunTerbit}'),
              trailing: Chip(
                label: Text(b.sedangDipinjam
                    ? 'Anda pinjam'
                    : (b.tersedia ? 'Stok ${b.stok}' : 'Habis')),
                visualDensity: VisualDensity.compact,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService.currentUser;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Pustaka Kita'),
        actions: [
          IconButton(
            tooltip: 'Peminjaman saya',
            icon: const Icon(Icons.bookmark_outline),
            onPressed: () => Navigator.pushNamed(context, '/borrowings')
                .then((_) {
              if (mounted) _load(); // stok bisa berubah
            }),
          ),
          IconButton(
            tooltip: 'Profil',
            icon: const Icon(Icons.account_circle),
            onPressed: () => Navigator.pushNamed(context, '/profile')
                .then((_) {
              if (mounted) {
                setState(() {});
                _load(); // jumlah/isi bisa berubah
              }
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Buku'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Halo, ${user?.nama ?? 'Pengguna'} 👋',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Cari judul atau penulis...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('$_total buku',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.grey)),
              ),
            ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }
}
