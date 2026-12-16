import 'package:flutter/material.dart';

import '../models/borrowings.dart';
import '../service/api_service.dart';
import 'reader_screen.dart';

/// Daftar peminjaman milik pengguna: tab Aktif dan Riwayat.
class BorrowingsScreen extends StatefulWidget {
  const BorrowingsScreen({super.key});

  @override
  State<BorrowingsScreen> createState() => _BorrowingsScreenState();
}

class _BorrowingsScreenState extends State<BorrowingsScreen> {
  // Naik setiap ada pengembalian, supaya kedua tab memuat ulang datanya.
  final ValueNotifier<int> _refreshTick = ValueNotifier<int>(0);

  @override
  void dispose() {
    _refreshTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Peminjaman Saya'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Aktif'), Tab(text: 'Riwayat')],
          ),
        ),
        body: TabBarView(
          children: [
            _BorrowingList(status: 'aktif', refreshTick: _refreshTick),
            _BorrowingList(status: 'selesai', refreshTick: _refreshTick),
          ],
        ),
      ),
    );
  }
}

class _BorrowingList extends StatefulWidget {
  final String status; // 'aktif' | 'selesai'
  final ValueNotifier<int> refreshTick;

  const _BorrowingList({required this.status, required this.refreshTick});

  @override
  State<_BorrowingList> createState() => _BorrowingListState();
}

class _BorrowingListState extends State<_BorrowingList> {
  final _scrollC = ScrollController();
  final List<Borrowing> _items = [];

  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestId = 0;

  bool get _aktif => widget.status == 'aktif';

  @override
  void initState() {
    super.initState();
    _scrollC.addListener(_onScroll);
    widget.refreshTick.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshTick.removeListener(_load);
    _scrollC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.listPeminjaman(status: widget.status);
      if (!mounted || id != _requestId) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.items);
        _page = res.page;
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
      final res = await ApiService.listPeminjaman(
          status: widget.status, page: _page + 1);
      if (!mounted || id != _requestId) return;
      setState(() {
        _items.addAll(res.items);
        _page = res.page;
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

  Future<void> _kembalikan(Borrowing b) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiService.kembalikanBuku(b.id);
      messenger.showSnackBar(
          SnackBar(content: Text('"${b.judul}" berhasil dikembalikan')));
      widget.refreshTick.value++; // muat ulang tab Aktif & Riwayat
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _baca(Borrowing b) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(bukuId: b.bukuId, judul: b.judul),
      ),
    );
  }

  Widget _card(Borrowing b) {
    final merah = Theme.of(context).colorScheme.error;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.judul,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  Text(b.penulis,
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text('Dipinjam : ${formatTanggal(b.tanggalPinjam)}'),
                  if (_aktif) ...[
                    Text('Jatuh tempo : ${formatTanggal(b.jatuhTempo)}'),
                    const SizedBox(height: 4),
                    Text(
                      b.statusAktif,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: b.terlambat ? merah : Colors.green.shade700,
                      ),
                    ),
                  ] else
                    Text(
                        'Dikembalikan : ${formatTanggal(b.tanggalKembali!)}'),
                ],
              ),
            ),
            if (_aktif)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (b.punyaIsi)
                    FilledButton.icon(
                      onPressed: () => _baca(b),
                      icon: const Icon(Icons.chrome_reader_mode),
                      label: const Text('Baca'),
                    ),
                  TextButton.icon(
                    onPressed: () => _kembalikan(b),
                    icon: const Icon(Icons.undo),
                    label: const Text('Kembalikan'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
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

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(
                _aktif
                    ? 'Tidak ada buku yang sedang dipinjam.'
                    : 'Belum ada riwayat peminjaman.',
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
        padding: const EdgeInsets.all(12),
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= _items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _card(_items[i]);
        },
      ),
    );
  }
}
