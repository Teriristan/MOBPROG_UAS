import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../data/local_db.dart';

/// Relasi mengikuti antar pengguna.
/// Mode Supabase: tabel public.follows (follower_id, followee_id).
/// Mode lokal: LocalDb seperti sebelumnya.
class FollowService {
  FollowService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;
  bool get _remote => SupabaseConfig.useSupabase;
  SupabaseClient get _sb => Supabase.instance.client;

  Future<void> follow(String me, String target) async {
    if (!_remote) {
      return _db.setFollow(me: me, target: target, follow: true);
    }
    await _sb.from('follows').upsert(
      {'follower_id': me, 'followee_id': target},
      onConflict: 'follower_id,followee_id',
      ignoreDuplicates: true,
    );
  }

  Future<void> unfollow(String me, String target) async {
    if (!_remote) {
      return _db.setFollow(me: me, target: target, follow: false);
    }
    await _sb
        .from('follows')
        .delete()
        .eq('follower_id', me)
        .eq('followee_id', target);
  }

  /// Daftar UID yang diikuti oleh [uid].
  Stream<Set<String>> watchFollowingIds(String uid) {
    if (!_remote) return _db.watch<Set<String>>(() => _db.followingOf(uid));
    return _sb
        .from('follows')
        .stream(primaryKey: ['follower_id', 'followee_id'])
        .eq('follower_id', uid)
        .map((rows) => {for (final r in rows) r['followee_id'] as String});
  }

  /// Daftar UID yang mengikuti [uid].
  Stream<Set<String>> watchFollowerIds(String uid) {
    if (!_remote) return _db.watch<Set<String>>(() => _db.followersOf(uid));
    return _sb
        .from('follows')
        .stream(primaryKey: ['follower_id', 'followee_id'])
        .eq('followee_id', uid)
        .map((rows) => {for (final r in rows) r['follower_id'] as String});
  }

  /// Jumlah pengikut [uid].
  Stream<int> watchFollowersCount(String uid) {
    if (!_remote) return _db.watch<int>(() => _db.followersCount(uid));
    return watchFollowerIds(uid).map((ids) => ids.length);
  }

  /// Jumlah orang yang diikuti [uid].
  Stream<int> watchFollowingCount(String uid) {
    if (!_remote) return _db.watch<int>(() => _db.followingCount(uid));
    return watchFollowingIds(uid).map((ids) => ids.length);
  }
}