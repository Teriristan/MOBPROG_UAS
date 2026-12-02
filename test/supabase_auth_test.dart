import 'dart:math';

import 'package:flutter_lokasi2/data/key_value_store.dart';
import 'package:flutter_lokasi2/data/local_db.dart';
import 'package:flutter_lokasi2/providers/auth_provider.dart';
import 'package:flutter_lokasi2/services/auth_service.dart';
import 'package:flutter_lokasi2/services/backend/supabase_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Future<LocalDb> _openDb() async {
  final db = LocalDb(now: () => DateTime(2026, 11, 30, 12), random: Random(1));
  await db.init(store: MemoryStore(), seed: false);
  return db;
}

void main() {
  group('SupabaseAuthRepository.normalizeName', () {
    test('membuang spasi di ujung', () {
      expect(SupabaseAuthRepository.normalizeName('  Ani Wijaya '), 'Ani Wijaya');
    });

    test('dipotong ke 40 karakter', () {
      final out = SupabaseAuthRepository.normalizeName('a' * 60);
      expect(out.length, 40);
    });

    test('emoji tidak terbelah saat dipotong', () {
      final out = SupabaseAuthRepository.normalizeName('😀' * 50);
      expect(out.runes.length, 40);
      expect(out.runes.every((r) => r == 0x1F600), isTrue);
    });

    test('nama kosong tetap kosong', () {
      expect(SupabaseAuthRepository.normalizeName('   '), '');
    });
  });

  group('SupabaseAuthRepository.validateRegistration', () {
    String? v(String n, String e, String p) =>
        SupabaseAuthRepository.validateRegistration(
          name: n,
          email: e,
          password: p,
        );

    test('nama kosong', () {
      expect(v(' ', 'a@b.co', 'rahasia1'), 'Nama tidak boleh kosong.');
    });

    test('email tidak valid', () {
      expect(v('Ani', 'bukan-email', 'rahasia1'), 'Format email tidak valid.');
    });

    test('kata sandi pendek', () {
      expect(v('Ani', 'a@b.co', '12345'), contains('minimal 6 karakter'));
    });

    test('data benar -> null', () {
      expect(v('Ani', 'a@b.co', 'rahasia1'), isNull);
    });
  });

  group('SupabaseAuthRepository.messageForAuthError', () {
    String m({String? code, String message = 'x'}) =>
        SupabaseAuthRepository.messageForAuthError(code: code, message: message);

    test('email sudah terdaftar', () {
      expect(m(code: 'user_already_exists'), contains('sudah terdaftar'));
      expect(m(message: 'User already registered'), contains('sudah terdaftar'));
    });

    test('kredensial salah', () {
      expect(m(code: 'invalid_credentials'), 'Email atau kata sandi salah.');
      expect(
        m(message: 'Invalid login credentials'),
        'Email atau kata sandi salah.',
      );
    });

    test('kata sandi lemah', () {
      expect(m(code: 'weak_password'), contains('terlalu lemah'));
    });

    test('email belum dikonfirmasi', () {
      expect(m(code: 'email_not_confirmed'), contains('belum dikonfirmasi'));
    });

    test('batas percobaan', () {
      expect(m(code: 'over_request_rate_limit'), contains('Terlalu banyak'));
    });

    test('tak dikenal -> pesan asli ikut tampil', () {
      expect(m(message: 'aneh sekali'), 'Terjadi kesalahan: aneh sekali');
    });
  });

  group('AuthProvider tanpa Supabase (perilaku lama tetap)', () {
    test('daftar, keluar, masuk lagi lewat LocalDb', () async {
      final db = await _openDb();
      final provider = AuthProvider(authService: AuthService(db: db));
      addTearDown(provider.dispose);

      expect(provider.isLoggedIn, isFalse);

      await provider.register('Ani', 'ani@mail.com', 'rahasia1');
      expect(provider.isLoggedIn, isTrue);
      expect(provider.displayName, 'Ani');

      await provider.logout();
      expect(provider.isLoggedIn, isFalse);

      await provider.login('ani@mail.com', 'rahasia1');
      expect(provider.isLoggedIn, isTrue);
    });

    test('kata sandi salah -> pesan Bahasa Indonesia', () async {
      final db = await _openDb();
      final provider = AuthProvider(authService: AuthService(db: db));
      addTearDown(provider.dispose);

      await provider.register('Ani', 'ani@mail.com', 'rahasia1');
      await provider.logout();

      await expectLater(
        provider.login('ani@mail.com', 'salah-salah'),
        throwsA(
          predicate(
            (Object e) => AuthService.messageFor(e) == 'Email atau kata sandi salah.',
          ),
        ),
      );
    });
  });
}
