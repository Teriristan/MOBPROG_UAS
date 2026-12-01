import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../data/local_db.dart';
import '../models/activity.dart';
import '../models/activity_type.dart';
import 'activity_service.dart';
import 'backend/live_query.dart';

/// Satu baris papan peringkat.
class LeaderboardEntry {
  LeaderboardEntry({required this.userId, required this.userName});

  final String userId;
  final String userName;
  double distanceM = 0;
  int durationS = 0;
  int count = 0;
}

/// Papan peringkat jarak. Data diambil per periode, lalu dijumlah per
/// pengguna di aplikasi.
class LeaderboardService {
  LeaderboardService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;
  bool get _remote => SupabaseConfig.useSupabase;
  SupabaseClient get _sb => Supabase.instance.client;

  /// Semua aktivitas sejak [since].
  Stream<List<Activity>> watchSince(DateTime since) {
    if (!_remote) {
      return _db.watch<List<Activity>>(
        () => _db
            .allActivities()
            .where((a) => !a.startTime.isBefore(since))
            .toList(),
      );
    }
    return liveQuery(() async {
      // Rute tidak perlu untuk peringkat, jadi tidak ikut diambil.
      final rows = await _sb
          .from('activity_feed')
          .select(
            'id,user_id,user_name,title,type,description,distance_m,'
            'duration_s,started_at,comments_count',
          )
          .gte('started_at', since.toUtc().toIso8601String())
          .order('started_at', ascending: false)
          .limit(1000);
      return [for (final r in rows) ActivityService.fromFeedRow(r)];
    });
  }

  /// Menjumlah jarak per pengguna, urut dari yang terjauh.
  /// [type] membatasi jenis aktivitas, [onlyUsers] membatasi pengguna.
  static List<LeaderboardEntry> rank(
    List<Activity> activities, {
    ActivityType? type,
    Set<String>? onlyUsers,
  }) {
    final byUser = <String, LeaderboardEntry>{};

    for (final a in activities) {
      if (type != null && a.type != type) continue;
      if (onlyUsers != null && !onlyUsers.contains(a.userId)) continue;

      final entry = byUser.putIfAbsent(
        a.userId,
        () => LeaderboardEntry(userId: a.userId, userName: a.userName),
      );
      entry.distanceM += a.distanceM;
      entry.durationS += a.durationS;
      entry.count += 1;
    }

    final list = byUser.values.toList()
      ..sort((a, b) => b.distanceM.compareTo(a.distanceM));
    return list;
  }
}