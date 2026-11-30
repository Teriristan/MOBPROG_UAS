import 'dart:math';

import 'package:flutter_lokasi2/core/supabase_config.dart';
import 'package:flutter_lokasi2/data/key_value_store.dart';
import 'package:flutter_lokasi2/data/local_db.dart';
import 'package:flutter_lokasi2/models/activity.dart';
import 'package:flutter_lokasi2/models/activity_type.dart';
import 'package:flutter_lokasi2/services/activity_service.dart';
import 'package:flutter_lokasi2/services/auth_service.dart';
import 'package:flutter_lokasi2/services/backend/app_services.dart';
import 'package:flutter_lokasi2/services/backend/local_repositories.dart';
import 'package:flutter_lokasi2/services/follow_service.dart';
import 'package:flutter_lokasi2/services/leaderboard_service.dart';
import 'package:flutter_test/flutter_test.dart';

const String _url = 'https://abcdefgh.supabase.co';
const String _key = 'sb_publishable_abc123';

final DateTime _now = DateTime(2026, 11, 30, 12);

Future<LocalDb> _openDb() async {
  final db = LocalDb(now: () => _now, random: Random(1));
  await db.init(store: MemoryStore(), seed: false);
  return db;
}

Activity _draft(String uid, String name, double distanceM, {DateTime? at}) {
  return Activity(
    id: 'x',
    userId: uid,
    userName: name,
    title: 'Lari $name',
    type: ActivityType.run,
    distanceM: distanceM,
    durationS: 600,
    startTime: at ?? _now,
  );
}

void main() {
  group('SupabaseConfig.validate', () {
    test('flag mati -> selalu lolos, apa pun isinya', () {
      expect(SupabaseConfig.validate(use: false, url: '', key: ''), isNull);
    });

    test('flag aktif tanpa url atau key -> pesan masalah', () {
      expect(SupabaseConfig.validate(use: true, url: '', key: _key), isNotNull);
      expect(SupabaseConfig.validate(use: true, url: _url, key: ' '), isNotNull);
    });

    test('url harus https dan berhost', () {
      expect(
        SupabaseConfig.validate(use: true, url: 'http://a.co', key: _key),
        isNotNull,
      );
      expect(
        SupabaseConfig.validate(use: true, url: 'bukan url', key: _key),
        isNotNull,
      );
    });

    test('key rahasia ditolak', () {
      expect(
        SupabaseConfig.validate(use: true, url: _url, key: 'sb_secret_abc'),
        contains('RAHASIA'),
      );
      expect(
        SupabaseConfig.validate(use: true, url: _url, key: 'xx service_role'),
        contains('RAHASIA'),
      );
    });

    test('konfigurasi benar -> lolos', () {
      expect(SupabaseConfig.validate(use: true, url: _url, key: _key), isNull);
    });

    test('tanpa --dart-define, Supabase mati', () {
      expect(SupabaseConfig.useSupabase, isFalse);
      expect(SupabaseConfig.enabled, isFalse);
    });
  });

  group('AppServices', () {
    test('fromConfig memilih lokal bila flag mati', () {
      final services = AppServices.fromConfig();
      expect(services.mode, BackendMode.local);
    });

    test('supabase() gagal jelas, tidak diam-diam jatuh ke lokal', () {
      expect(AppServices.supabase, throwsA(isA<UnimplementedError>()));
    });
  });

  group('repository lokal meneruskan ke LocalDb', () {
    test('auth: register, currentUser, logout', () async {
      final db = await _openDb();
      final auth = LocalAuthRepository(service: AuthService(db: db));

      final me = await auth.register(
        name: 'Ani',
        email: 'ani@mail.com',
        password: 'rahasia1',
      );
      expect(auth.currentUser?.uid, me.uid);

      await auth.logout();
      expect(auth.currentUser, isNull);
    });

    test('activity: create lalu muncul di watchFeed', () async {
      final db = await _openDb();
      final auth = LocalAuthRepository(service: AuthService(db: db));
      final repo = LocalActivityRepository(service: ActivityService(db: db));

      final me = await auth.register(
        name: 'Ani',
        email: 'ani@mail.com',
        password: 'rahasia1',
      );
      final id = await repo.create(_draft(me.uid, 'Ani', 5000));

      final feed = await repo.watchFeed().first;
      expect(feed.map((a) => a.id), <String>[id]);
      expect(feed.single.distanceM, 5000);
    });

    test('leaderboard: urut jarak, dan onlyFollowing = saya + yang diikuti',
        () async {
      final db = await _openDb();
      final auth = AuthService(db: db);

      final ani = await auth.register(
        name: 'Ani',
        email: 'ani@mail.com',
        password: 'rahasia1',
      );
      final budi = await auth.register(
        name: 'Budi',
        email: 'budi@mail.com',
        password: 'rahasia1',
      );
      final cici = await auth.register(
        name: 'Cici',
        email: 'cici@mail.com',
        password: 'rahasia1',
      );

      await db.addActivity(_draft(ani.uid, 'Ani', 1000));
      await db.addActivity(_draft(budi.uid, 'Budi', 9000));
      await db.addActivity(_draft(cici.uid, 'Cici', 5000));
      await db.addActivity(
        _draft(
          ani.uid,
          'Ani',
          99000,
          at: _now.subtract(const Duration(days: 60)),
        ),
      );

      // Sesi terakhir = Cici. Cici mengikuti Ani saja.
      await FollowService(db: db).follow(cici.uid, ani.uid);

      final repo = LocalLeaderboardRepository(
        service: LeaderboardService(db: db),
        db: db,
      );
      final since = _now.subtract(const Duration(days: 7));

      final all = await repo.watchRanking(since: since).first;
      expect(all.map((e) => e.userName), <String>['Budi', 'Cici', 'Ani']);

      final mine = await repo
          .watchRanking(since: since, onlyFollowing: true)
          .first;
      expect(mine.map((e) => e.userName), <String>['Cici', 'Ani']);
    });
  });
}
