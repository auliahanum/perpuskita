import 'package:flutter/material.dart';

import '../models/book.dart';
import '../service/api_service.dart';

/// Form tambah / ubah buku. Kirim [book] untuk mode ubah.
/// Mengembalikan `true` lewat Navigator.pop kalau data tersimpan.
class BookFormScreen extends StatefulWidget {
  final Book? book;
  const BookFormScreen({super.key, this.book});

  @override
  State<BookFormScreen> createState() => _BookFormScreenState();
}

class _BookFormScreenState extends State<BookFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _judulC;
  late final TextEditingController _penulisC;
  late final TextEditingController _tahunC;
  late final TextEditingController _stokC;
  final _isiC = TextEditingController();

  bool _saving = false;
  // Saat mengubah buku yang sudah punya isi, isi lama dimuat dulu.
  bool _loadingIsi = false;
  bool _isiSiap = true; // false = gagal memuat isi lama, jangan kirim isi
  bool get _edit => widget.book != null;

  @override
  void initState() {
    super.initState();
    final b = widget.book;
    _judulC = TextEditingController(text: b?.judul ?? '');
    _penulisC = TextEditingController(text: b?.penulis ?? '');
    _tahunC = TextEditingController(text: b?.tahunTerbit.toString() ?? '');
    _stokC = TextEditingController(text: b?.stok.toString() ?? '');
    if (b != null && b.punyaIsi) _muatIsiLama(b.id);
  }

  Future<void> _muatIsiLama(int id) async {
    setState(() {
      _loadingIsi = true;
      _isiSiap = false;
    });
    try {
      final c = await ApiService.bacaBuku(id);
      if (!mounted) return;
      _isiC.text = c.isi;
      setState(() {
        _loadingIsi = false;
        _isiSiap = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingIsi = false); // _isiSiap tetap false
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Isi buku gagal dimuat: $e')),
      );
    }
  }

  @override
  void dispose() {
    _judulC.dispose();
    _penulisC.dispose();
    _tahunC.dispose();
    _stokC.dispose();
    _isiC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final judul = _judulC.text.trim();
      final penulis = _penulisC.text.trim();
      final tahun = int.parse(_tahunC.text.trim());
      final stok = int.parse(_stokC.text.trim());
      // Isi hanya dikirim bila sudah termuat (jangan sampai menghapus isi lama).
      final String? isi = _isiSiap ? _isiC.text : null;

      if (_edit) {
        await ApiService.updateBuku(widget.book!.id,
            judul: judul,
            penulis: penulis,
            tahunTerbit: tahun,
            stok: stok,
            isi: isi);
      } else {
        await ApiService.createBuku(
            judul: judul,
            penulis: penulis,
            tahunTerbit: tahun,
            stok: stok,
            isi: isi);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Aturan sama dengan validasi di backend (bukuService.js)
  String? _wajibBulat(String? v, String nama, int min) {
    if (v == null || v.trim().isEmpty) return '$nama wajib diisi';
    final n = int.tryParse(v.trim());
    if (n == null) return '$nama harus berupa angka bulat';
    if (n < min) return '$nama minimal $min';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Ubah Buku' : 'Tambah Buku')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _judulC,
                maxLength: 150,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Judul',
                  prefixIcon: Icon(Icons.menu_book_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Judul wajib diisi' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _penulisC,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Penulis',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Penulis wajib diisi'
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _tahunC,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tahun Terbit',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                ),
                validator: (v) => _wajibBulat(v, 'Tahun terbit', 1000),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _stokC,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Stok',
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
                validator: (v) => _wajibBulat(v, 'Stok', 0),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _isiC,
                enabled: !_loadingIsi,
                minLines: 6,
                maxLines: 14,
                maxLength: 100000,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: 'Isi buku (opsional)',
                  alignLabelWithHint: true,
                  helperText:
                      'Pisahkan paragraf dengan baris kosong. Awali baris dengan "# " untuk judul bagian.',
                  helperMaxLines: 2,
                  suffixIcon: _loadingIsi
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: (_saving || _loadingIsi) ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(_edit ? 'Simpan Perubahan' : 'Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
