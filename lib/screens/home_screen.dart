import 'dart:async';

import 'package:flutter/material.dart';

import '../models/book.dart';
import '../service/api_service.dart';
import 'book_detail_screen.dart';
import 'book_form_screen.dart';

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
  bool _milikSaya = false; // filter "Buku Saya"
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
      final res = await ApiService.listBuku(q: _query, page: 1, milikSaya: _milikSaya);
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
      final res = await ApiService.listBuku(
          q: _query, page: _page + 1, milikSaya: _milikSaya);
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

  Future<void> _hapus(Book b) async {
    final deleted = await konfirmasiHapusBuku(context, b);
    if (deleted && mounted) _load();
  }

  Future<void> _bukaDetail(Book b) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => BookDetailScreen(bukuId: b.id)),
    );
    if (changed == true && mounted) _load();
  }

  void _setFilter(bool milikSaya) {
    if (_milikSaya == milikSaya) return;
    setState(() => _milikSaya = milikSaya);
    _load();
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
              child: Text(
                _query.isNotEmpty
                    ? 'Buku tidak ditemukan'
                    : (_milikSaya
                        ? 'Kamu belum menambahkan buku.\nTekan "Tambah Buku" untuk mulai.'
                        : 'Belum ada buku.\nTekan "Tambah Buku" untuk menambah.'),
                textAlign: TextAlign.center,
              ),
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
          final milik = b.userId == ApiService.currentUser?.id;
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _bukaDetail(b),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 56,
                      decoration: BoxDecoration(
                        color: b.warna,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.menu_book, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.judul,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text('${b.penulis} • ${b.tahunTerbit}',
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Chip(
                                label: Text(b.sedangDipinjam
                                    ? 'Anda pinjam'
                                    : (b.tersedia
                                        ? 'Stok ${b.stok}'
                                        : 'Habis')),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                              ),
                              if (milik)
                                const Chip(
                                  avatar: Icon(Icons.person, size: 14),
                                  label: Text('Buku saya'),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Tombol Ubah & Hapus langsung terlihat untuk buku milik sendiri.
                    if (milik)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Ubah',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openForm(b),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () => _hapus(b),
                          ),
                        ],
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(Icons.chevron_right, color: Colors.grey),
                      ),
                  ],
                ),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Semua buku'),
                  selected: !_milikSaya,
                  onSelected: (_) => _setFilter(false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Buku saya'),
                  selected: _milikSaya,
                  onSelected: (_) => _setFilter(true),
                ),
              ],
            ),
          ),
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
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
