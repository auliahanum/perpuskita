import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/book.dart';
import '../models/borrowings.dart';
import '../models/user.dart';
import 'navigation.dart';

/// Error yang pesannya sudah siap ditampilkan ke pengguna.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiService {
  /// Ubah tanpa edit kode:
  ///   flutter run --dart-define=API_URL=http://10.0.2.2:8080
  /// - Emulator Android  : http://10.0.2.2:8080
  /// - HP asli / Chrome  : http://IP-laptop:8080 (satu Wi-Fi)
static const String baseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8080',
);


  static const Duration _timeout = Duration(seconds: 15);
  static const storage = FlutterSecureStorage();

  static const Map<String, String> headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Data pengguna yang sedang login (diisi saat login / ambil profil).
  static User? currentUser;

  // ---------------------------------------------------------------- token

  static Future<String?> getToken() => storage.read(key: 'token');

  static Future<bool> hasToken() async {
    try {
      final t = await getToken();
      return t != null && t.isNotEmpty;
    } catch (_) {
      return false; // storage tidak bisa dibaca -> anggap belum login
    }
  }

  static Future<void> logout() async {
    currentUser = null;
    await storage.delete(key: 'token');
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw ApiException('Silakan login terlebih dahulu', 401);
    }
    return {...headers, 'Authorization': 'Bearer $token'};
  }

  // ------------------------------------------------------- request umum

  /// Kirim request, kembalikan JSON hasil decode.
  /// Format error backend: {"error": {"message": "...", "code": "..."}}
  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path')
        .replace(queryParameters: (query == null || query.isEmpty) ? null : query);
    final h = auth ? await _authHeaders() : headers;
    final encoded = body == null ? null : jsonEncode(body);

    http.Response res;
    try {
      switch (method) {
        case 'POST':
          res = await http.post(uri, headers: h, body: encoded).timeout(_timeout);
          break;
        case 'PUT':
          res = await http.put(uri, headers: h, body: encoded).timeout(_timeout);
          break;
        case 'DELETE':
          res = await http.delete(uri, headers: h).timeout(_timeout);
          break;
        default:
          res = await http.get(uri, headers: h).timeout(_timeout);
      }
    } on TimeoutException {
      throw ApiException('Server tidak merespons. Coba lagi.');
    } on http.ClientException {
      throw ApiException(
          'Tidak dapat terhubung ke server ($baseUrl). Pastikan backend menyala dan alamatnya benar.');
    }

    dynamic decoded;
    try {
      decoded = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      decoded = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;

    // Token kedaluwarsa / tidak valid (hanya untuk request yang butuh login)
    if (res.statusCode == 401 && auth) {
      await logout();
      navigatorKey.currentState
          ?.pushNamedAndRemoveUntil('/login', (route) => false);
      throw ApiException('Sesi berakhir, silakan login lagi', 401);
    }

    var message = 'Terjadi kesalahan (${res.statusCode})';
    if (decoded is Map && decoded['error'] is Map) {
      final m = decoded['error']['message'];
      if (m is String && m.isNotEmpty) message = m;
    }
    throw ApiException(message, res.statusCode);
  }

  static Map<String, dynamic> _data(dynamic decoded) =>
      Map<String, dynamic>.from((decoded as Map)['data'] as Map);

  // --------------------------------------------------------------- auth

  static Future<void> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    await _request('POST', '/api/auth/register',
        auth: false,
        body: {'nama': nama, 'email': email, 'password': password});
  }

  static Future<User> login({
    required String email,
    required String password,
  }) async {
    final result = await _request('POST', '/api/auth/login',
        auth: false, body: {'email': email, 'password': password});
    final data = _data(result);

    await storage.write(key: 'token', value: data['token'] as String);
    currentUser = User.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    return currentUser!;
  }

  // ------------------------------------------------------------- profil

  static Future<User> getProfile() async {
    final result = await _request('GET', '/api/profile');
    currentUser = User.fromJson(_data(result));
    return currentUser!;
  }

  static Future<void> updateProfile({
    required String nama,
    required String email,
  }) async {
    await _request('PUT', '/api/profile', body: {'nama': nama, 'email': email});
    await getProfile();
  }

  static Future<void> updatePassword({
    required String passwordLama,
    required String passwordBaru,
  }) async {
    await _request('PUT', '/api/profile/password', body: {
      'password_lama': passwordLama,
      'password_baru': passwordBaru,
    });
  }

  // --------------------------------------------------------------- buku

  /// [milikSaya] true = hanya buku yang ditambahkan pengguna yang login.
  static Future<BookPage> listBuku({
    String q = '',
    int page = 1,
    int limit = 10,
    bool milikSaya = false,
  }) async {
    final result = await _request('GET', '/api/buku', query: {
      if (q.trim().isNotEmpty) 'q': q.trim(),
      if (milikSaya) 'milik': 'saya',
      'page': '$page',
      'limit': '$limit',
    });
    final map = result as Map;
    final meta = Map<String, dynamic>.from(map['meta'] as Map);
    return BookPage(
      items: (map['data'] as List)
          .map((e) => Book.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      page: meta['page'] as int,
      limit: meta['limit'] as int,
      total: meta['total'] as int,
    );
  }

  static Future<Book> getBuku(int id) async {
    final result = await _request('GET', '/api/buku/$id');
    return Book.fromJson(_data(result));
  }

  /// Isi buku. Hanya berhasil untuk pemilik buku atau peminjam yang
  /// masa pinjamnya belum habis (selain itu server menjawab 403).
  static Future<BookContent> bacaBuku(int id) async {
    final result = await _request('GET', '/api/buku/$id/baca');
    return BookContent.fromJson(_data(result));
  }

  /// [isi] null = jangan ubah/kirim; '' = hapus isi.
  static Future<Book> createBuku({
    required String judul,
    required String penulis,
    required int tahunTerbit,
    required int stok,
    String? isi,
  }) async {
    final result = await _request('POST', '/api/buku', body: {
      'judul': judul,
      'penulis': penulis,
      'tahun_terbit': tahunTerbit,
      'stok': stok,
      if (isi != null) 'isi': isi,
    });
    return Book.fromJson(_data(result));
  }

  static Future<Book> updateBuku(
    int id, {
    required String judul,
    required String penulis,
    required int tahunTerbit,
    required int stok,
    String? isi,
  }) async {
    final result = await _request('PUT', '/api/buku/$id', body: {
      'judul': judul,
      'penulis': penulis,
      'tahun_terbit': tahunTerbit,
      'stok': stok,
      if (isi != null) 'isi': isi,
    });
    return Book.fromJson(_data(result));
  }

  static Future<void> deleteBuku(int id) async {
    await _request('DELETE', '/api/buku/$id');
  }

  // --------------------------------------------------------- peminjaman

  /// status: 'aktif' | 'selesai' | '' (semua)
  static Future<BorrowingPage> listPeminjaman({
    String status = '',
    int page = 1,
    int limit = 10,
  }) async {
    final result = await _request('GET', '/api/peminjaman', query: {
      if (status.isNotEmpty) 'status': status,
      'page': '$page',
      'limit': '$limit',
    });
    final map = result as Map;
    final meta = Map<String, dynamic>.from(map['meta'] as Map);
    return BorrowingPage(
      items: (map['data'] as List)
          .map((e) => Borrowing.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      page: meta['page'] as int,
      limit: meta['limit'] as int,
      total: meta['total'] as int,
    );
  }

  static Future<Borrowing> pinjamBuku(int bukuId) async {
    final result =
        await _request('POST', '/api/peminjaman', body: {'buku_id': bukuId});
    return Borrowing.fromJson(_data(result));
  }

  static Future<Borrowing> kembalikanBuku(int peminjamanId) async {
    final result = await _request('PUT', '/api/peminjaman/$peminjamanId/kembali');
    return Borrowing.fromJson(_data(result));
  }
}
