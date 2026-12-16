import 'package:flutter/material.dart';

import '../models/book.dart';
import '../service/api_service.dart';

/// Layar membaca buku. Isi diambil dari server setiap kali dibuka,
/// jadi hanya bisa dibaca selama buku dipinjam (atau oleh pemiliknya).
class ReaderScreen extends StatefulWidget {
  final int bukuId;
  final String judul;

  const ReaderScreen({super.key, required this.bukuId, required this.judul});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  BookContent? _content;
  String? _error;
  bool _loading = true;
  double _fontSize = 17;

  static const double _minFont = 13;
  static const double _maxFont = 28;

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
      final c = await ApiService.bacaBuku(widget.bukuId);
      if (!mounted) return;
      setState(() {
        _content = c;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _ubahFont(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(_minFont, _maxFont).toDouble();
    });
  }

  /// Pecah teks menjadi paragraf. Baris diawali "# " dianggap judul bagian.
  List<Widget> _susun(BuildContext context, String isi) {
    final theme = Theme.of(context);
    final paragraf = isi
        .replaceAll('\r\n', '\n')
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty);

    final widgets = <Widget>[];
    for (final p in paragraf) {
      if (p.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(
            p.substring(2).trim(),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: _fontSize + 3,
              fontWeight: FontWeight.bold,
            ),
          ),
        ));
      } else {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            p,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: _fontSize,
              height: 1.7,
            ),
          ),
        ));
      }
    }
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.judul, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Perkecil huruf',
            icon: const Icon(Icons.text_decrease),
            onPressed: _fontSize <= _minFont ? null : () => _ubahFont(-1),
          ),
          IconButton(
            tooltip: 'Perbesar huruf',
            icon: const Icon(Icons.text_increase),
            onPressed: _fontSize >= _maxFont ? null : () => _ubahFont(1),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline,
                            size: 48, color: Colors.grey),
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
                )
              : SelectionArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _content!.judul,
                              style: theme.textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _content!.penulis,
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: Colors.grey),
                            ),
                            const Divider(height: 32),
                            ..._susun(context, _content!.isi),
                            const SizedBox(height: 24),
                            const Center(
                              child: Text('— Tamat —',
                                  style: TextStyle(color: Colors.grey)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
