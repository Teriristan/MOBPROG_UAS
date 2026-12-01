import 'package:latlong2/latlong.dart' show LatLng;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../data/local_db.dart';
import '../models/activity.dart';
import '../models/activity_type.dart';
import 'backend/live_query.dart';

/// Membaca dan menulis aktivitas.
///
/// Mode Supabase: tabel `activities` + view `activity_feed`.
/// Mode lokal: LocalDb seperti sebelumnya.
///
/// Semua `watch...` mengirim daftar terbaru setiap kali data berubah
/// (misalnya setelah ada yang memberi kudos), tanpa perlu menarik ulang.
class ActivityService {
  ActivityService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;
  bool get _remote => SupabaseConfig.useSupabase;
  SupabaseClient get _sb => Supabase.instance.client;

  static const String _feedColumns =
      'id,user_id,user_name,title,type,description,distance_m,duration_s,'
      'started_at,route,kudos_count,comments_count';

  // ---- Pemetaan baris Supabase <-> model --------------------------------

  /// Rute disimpan sebagai [[lat,lng], ...] di kolom jsonb `route`.
  static List<List<double>> _encodeRoute(List<LatLng> route) => [
    for (final p in route) [p.latitude, p.longitude],
  ];

  static List<LatLng> _decodeRoute(dynamic raw) {
    if (raw is! List) return const <LatLng>[];
    final out = <LatLng>[];
    for (final p in raw) {
      if (p is List && p.length >= 2) {
        out.add(LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()));
      }
    }
    return out;
  }

  /// Baris `activity_feed` -> [Activity]. [kudosBy] diisi terpisah.
  static Activity fromFeedRow(
    Map<String, dynamic> r, {
    List<String> kudosBy = const <String>[],
  }) {
    return Activity(
      id: r['id'] as String,
      userId: r['user_id'] as String,
      userName: (r['user_name'] as String?) ?? 'Pengguna',
      title: (r['title'] as String?) ?? 'Aktivitas',
      type: ActivityType.fromKey(r['type'] as String?),
      description: (r['description'] as String?) ?? '',
      distanceM: ((r['distance_m'] as num?) ?? 0).toDouble(),
      durationS: ((r['duration_s'] as num?) ?? 0).toInt(),
      startTime:
          DateTime.tryParse((r['started_at'] as String?) ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      route: _decodeRoute(r['route']),
      kudosBy: kudosBy,
      commentsCount: ((r['comments_count'] as num?) ?? 0).toInt(),
    );
  }

  /// Mengubah baris feed jadi [Activity], lengkap dengan daftar pemberi kudos.
  Future<List<Activity>> _withKudos(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return const <Activity>[];
    final ids = [for (final r in rows) r['id'] as String];
    final kudosRows = await _sb
        .from('kudos')
        .select('activity_id,user_id')
        .inFilter('activity_id', ids);

    final byActivity = <String, List<String>>{};
    for (final k in kudosRows) {
      byActivity
          .putIfAbsent(k['activity_id'] as String, () => <String>[])
          .add(k['user_id'] as String);
    }
    return [
      for (final r in rows)
        fromFeedRow(r, kudosBy: byActivity[r['id'] as String] ?? const []),
    ];
  }

  // ---- API publik --------------------------------------------------------

  /// Menyimpan aktivitas baru. Mengembalikan ID-nya.
  Future<String> create(Activity activity) async {
    if (!_remote) return _db.addActivity(activity);

    final me = _sb.auth.currentUser;
    if (me == null) throw StateError('Belum masuk.');

    final row = await _sb
        .from('activities')
        .insert({
          'user_id': me.id,
          'title': activity.title.trim().isEmpty
              ? 'Aktivitas'
              : activity.title.trim(),
          'type': activity.type.name,
          'description': activity.description.trim(),
          'distance_m': activity.distanceM,
          'duration_s': activity.durationS,
          'started_at': activity.startTime.toUtc().toIso8601String(),
          'route': _encodeRoute(activity.route),
        })
        .select('id')
        .single();
    RemoteBus.notify();
    return row['id'] as String;
  }

  /// Feed "Semua": aktivitas terbaru dari semua pengguna.
  Stream<List<Activity>> watchFeed({int limit = 30}) {
    if (!_remote) {
      return _db.watch<List<Activity>>(
        () => _db.allActivities().take(limit).toList(),
      );
    }
    return liveQuery(() async {
      final rows = await _sb
          .from('activity_feed')
          .select(_feedColumns)
          .order('started_at', ascending: false)
          .limit(limit);
      return _withKudos(rows);
    });
  }

  /// Feed "Mengikuti": aktivitas milik [userIds].
  Stream<List<Activity>> watchFeedOf(Set<String> userIds, {int limit = 50}) {
    if (!_remote) {
      return _db.watch<List<Activity>>(
        () => _db
            .allActivities()
            .where((a) => userIds.contains(a.userId))
            .take(limit)
            .toList(),
      );
    }
    return liveQuery(() async {
      if (userIds.isEmpty) return const <Activity>[];
      final rows = await _sb
          .from('activity_feed')
          .select(_feedColumns)
          .inFilter('user_id', userIds.toList())
          .order('started_at', ascending: false)
          .limit(limit);
      return _withKudos(rows);
    });
  }

  /// Semua aktivitas milik satu pengguna, terbaru di atas.
  Stream<List<Activity>> watchByUser(String uid) {
    if (!_remote) {
      return _db.watch<List<Activity>>(
        () => _db.allActivities().where((a) => a.userId == uid).toList(),
      );
    }
    return liveQuery(() async {
      final rows = await _sb
          .from('activity_feed')
          .select(_feedColumns)
          .eq('user_id', uid)
          .order('started_at', ascending: false);
      return _withKudos(rows);
    });
  }

  /// Satu aktivitas. Bernilai null bila sudah dihapus.
  Stream<Activity?> watchOne(String id) {
    if (!_remote) return _db.watch<Activity?>(() => _db.activityById(id));
    return liveQuery<Activity?>(() async {
      final row = await _sb
          .from('activity_feed')
          .select(_feedColumns)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      return (await _withKudos([row])).first;
    });
  }

  /// Menghapus aktivitas beserta semua komentar dan kudosnya
  /// (di database memakai ON DELETE CASCADE).
  Future<void> delete(String id) async {
    if (!_remote) return _db.deleteActivity(id);
    await _sb.from('activities').delete().eq('id', id);
    RemoteBus.notify();
  }
}