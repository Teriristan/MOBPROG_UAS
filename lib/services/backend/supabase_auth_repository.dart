// Implementasi auth lewat Supabase Auth.
//
// Perilaku sengaja dibuat sama dengan AuthService lokal: pesan error memakai
// teks Bahasa Indonesia yang sama, dan semua kegagalan dilempar sebagai
// AppException supaya layar login/daftar yang sekarang (AuthService.messageFor)
// tetap menampilkan pesan yang benar tanpa diubah.
//
// Profil (tabel public.profiles) dibuat otomatis oleh trigger handle_new_user
// saat akun terdaftar; nama diambil dari metadata 'display_name'.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_exception.dart';
import '../../data/local_db.dart' show LocalDb;
import '../../models/session_user.dart';
import 'repositories.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;

  /// Diambil saat dipakai (bukan di konstruktor), jadi objek ini aman dibuat
  /// sebelum Supabase.initialize selesai.
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  /// Batas panjang nama, sama dengan constraint di tabel profiles.
  static const int maxNameLength = 40;

  // ---------------------------------------------------------------------
  // Fungsi murni (tidak menyentuh jaringan), dipisah supaya bisa dites.
  // ---------------------------------------------------------------------

  /// Merapikan nama: spasi di ujung dibuang dan dipotong ke 40 karakter
  /// (dihitung per karakter, bukan per unit UTF-16, seperti char_length).
  static String normalizeName(String name) {
    final trimmed = name.trim();
    final runes = trimmed.runes;
    if (runes.length <= maxNameLength) return trimmed;
    return String.fromCharCodes(runes.take(maxNameLength)).trim();
  }

  /// Pesan masalah untuk data pendaftaran, atau null bila layak dikirim.
  /// Teks sama dengan LocalDb.register.
  static String? validateRegistration({
    required String name,
    required String email,
    required String password,
  }) {
    if (name.trim().isEmpty) return 'Nama tidak boleh kosong.';
    if (!LocalDb.isValidEmail(email.trim())) return 'Format email tidak valid.';
    if (password.length < 6) {
      return 'Kata sandi terlalu lemah (minimal 6 karakter).';
    }
    return null;
  }

  /// Mengubah error Supabase Auth menjadi pesan Bahasa Indonesia.
  static String messageForAuthError({String? code, required String message}) {
    final c = (code ?? '').toLowerCase();
    final m = message.toLowerCase();

    if (c == 'user_already_exists' ||
        c == 'email_exists' ||
        m.contains('already registered') ||
        m.contains('already been registered')) {
      return 'Email sudah terdaftar. Silakan masuk.';
    }
    if (c == 'invalid_credentials' || m.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (c == 'weak_password' || m.contains('password should be')) {
      return 'Kata sandi terlalu lemah (minimal 6 karakter).';
    }
    if (c == 'email_address_invalid' ||
        m.contains('unable to validate email') ||
        (m.contains('email address') && m.contains('invalid'))) {
      return 'Format email tidak valid.';
    }
    if (c == 'email_not_confirmed' || m.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Periksa kotak masuk email Anda.';
    }
    if (c == 'signup_disabled') {
      return 'Pendaftaran akun baru sedang dinonaktifkan.';
    }
    if (c.contains('rate_limit') || m.contains('rate limit')) {
      return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }
    return 'Terjadi kesalahan: $message';
  }

  static SessionUser? _toSession(User? user) {
    if (user == null) return null;
    final email = user.email ?? '';
    final raw = user.userMetadata?['display_name'];
    var name = raw is String ? raw.trim() : '';
    if (name.isEmpty) name = email.split('@').first;
    return SessionUser(uid: user.id, email: email, displayName: name);
  }

  /// Menjalankan [action] dan mengubah semua kegagalan menjadi AppException.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } on AuthException catch (e) {
      throw AppException(
        messageForAuthError(code: e.code, message: e.message),
      );
    } on PostgrestException catch (e) {
      throw AppException('Terjadi kesalahan: ${e.message}');
    } catch (e) {
      throw AppException('Terjadi kesalahan: $e');
    }
  }

  // ---------------------------------------------------------------------
  // AuthRepository
  // ---------------------------------------------------------------------

  @override
  SessionUser? get currentUser => _toSession(_client.auth.currentSession?.user);

  @override
  Stream<SessionUser?> get changes => _client.auth.onAuthStateChange.map(
    (state) => _toSession(state.session?.user),
  );

  @override
  Future<SessionUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final problem = validateRegistration(
      name: name,
      email: email,
      password: password,
    );
    if (problem != null) throw AppException(problem);

    final cleanName = normalizeName(name);
    final cleanEmail = email.trim().toLowerCase();

    return _guard(() async {
      final res = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: <String, dynamic>{'display_name': cleanName},
      );

      final user = res.user;
      // Bila konfirmasi email aktif, Supabase mengembalikan user samar tanpa
      // identitas untuk email yang sudah terdaftar.
      if (user != null && (user.identities?.isEmpty ?? false)) {
        throw const AppException('Email sudah terdaftar. Silakan masuk.');
      }

      final session = _toSession(res.session?.user);
      if (session == null) {
        throw const AppException(
          'Akun dibuat, tetapi belum bisa masuk otomatis karena konfirmasi '
          'email masih aktif. Matikan "Confirm email" di dashboard Supabase.',
        );
      }
      return session;
    });
  }

  @override
  Future<SessionUser> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!LocalDb.isValidEmail(cleanEmail)) {
      throw const AppException('Format email tidak valid.');
    }

    return _guard(() async {
      final res = await _client.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );
      final session = _toSession(res.session?.user ?? res.user);
      if (session == null) {
        throw const AppException('Email atau kata sandi salah.');
      }
      return session;
    });
  }

  @override
  Future<void> logout() => _guard(() => _client.auth.signOut());

  @override
  Future<void> updateDisplayName(String name) async {
    final me = currentUser;
    if (me == null) return;
    final clean = normalizeName(name);
    if (clean.isEmpty || clean == me.displayName) return;

    await _guard(() async {
      // Tabel profiles adalah sumber utama nama yang dilihat pengguna lain.
      final rows = await _client
          .from('profiles')
          .update(<String, dynamic>{'display_name': clean})
          .eq('id', me.uid)
          .select();
      if (rows.isEmpty) {
        throw const AppException('Profil tidak ditemukan. Coba masuk lagi.');
      }
      // Metadata akun ikut diperbarui supaya currentUser konsisten.
      await _client.auth.updateUser(
        UserAttributes(data: <String, dynamic>{'display_name': clean}),
      );
    });
  }
}
