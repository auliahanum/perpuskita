import 'package:flutter/material.dart';

import '../models/user.dart';
import '../service/api_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? _user = ApiService.currentUser;
  int? _totalPinjam;
  bool _loading = true;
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
      final user = await ApiService.getProfile();
      final page = await ApiService.listPeminjaman(status: 'aktif', limit: 1);
      if (!mounted) return;
      setState(() {
        _user = user;
        _totalPinjam = page.total;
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

  Future<void> _editProfile() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(user: _user!),
    );
    if (ok == true && mounted) {
      setState(() => _user = ApiService.currentUser);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui')),
      );
    }
  }

  Future<void> _changePassword() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password berhasil diperbarui')),
      );
    }
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final c = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Saya')),
      body: _loading && user == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && user == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                          onPressed: _load, child: const Text('Coba lagi')),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: c.primaryContainer,
                        child: Text(
                          (user?.nama.isNotEmpty ?? false)
                              ? user!.nama[0].toUpperCase()
                              : '?',
                          style: const TextStyle(fontSize: 36),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(user?.nama ?? '-',
                          style: Theme.of(context).textTheme.headlineSmall),
                      Text(user?.email ?? '-',
                          style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 24),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.menu_book),
                          title: const Text('Buku sedang dipinjam'),
                          trailing: Text(
                            _totalPinjam?.toString() ?? '-',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          onTap: () => Navigator.pushNamed(context, '/borrowings')
                              .then((_) => _load()),
                        ),
                      ),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: const Text('Ubah profil'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: user == null ? null : _editProfile,
                        ),
                      ),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.lock_outline),
                          title: const Text('Ubah password'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _changePassword,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Kembali'),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.red),
                          icon: const Icon(Icons.logout),
                          label: const Text('Logout'),
                          onPressed: _logout,
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

// ------------------------------------------------------------------
// Dialog ubah profil
// ------------------------------------------------------------------
class _EditProfileDialog extends StatefulWidget {
  final User user;
  const _EditProfileDialog({required this.user});

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaC;
  late final TextEditingController _emailC;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _namaC = TextEditingController(text: widget.user.nama);
    _emailC = TextEditingController(text: widget.user.email);
  }

  @override
  void dispose() {
    _namaC.dispose();
    _emailC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.updateProfile(
        nama: _namaC.text.trim(),
        email: _emailC.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Profil'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _namaC,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailC,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                if (!v.contains('@')) return 'Format email tidak valid';
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------
// Dialog ubah password
// ------------------------------------------------------------------
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _lamaC = TextEditingController();
  final _baruC = TextEditingController();
  final _konfirmC = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _lamaC.dispose();
    _baruC.dispose();
    _konfirmC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.updatePassword(
        passwordLama: _lamaC.text,
        passwordBaru: _baruC.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Password'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _lamaC,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password lama'),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Password lama wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _baruC,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password baru'),
              validator: (v) => (v == null || v.length < 6)
                  ? 'Password minimal 6 karakter'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _konfirmC,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Konfirmasi password baru'),
              validator: (v) =>
                  v != _baruC.text ? 'Password tidak sama' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
