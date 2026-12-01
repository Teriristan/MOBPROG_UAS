import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../data/local_db.dart';
import '../models/comment.dart';
import 'backend/live_query.dart';

/// Kudos dan komentar.
/// Mode Supabase: tabel `kudos` dan `comments`. Mode lokal: LocalDb.
class SocialService {
  SocialService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;
  bool get _remote => SupabaseConfig.useSupabase;
  SupabaseClient get _sb => Supabase.instance.client;

  /// Memberi ([give] = true) atau mencabut kudos.
  Future<void> setKudos({
    required String activityId,
    required String uid,
    required bool give,
  }) async {
    if (!_remote) {
      return _db.setKudos(activityId: activityId, uid: uid, give: give);
    }
    if (give) {
      await _sb.from('kudos').upsert(
        {'activity_id': activityId, 'user_id': uid},
        onConflict: 'activity_id,user_id',
        ignoreDuplicates: true,
      );
    } else {
      await _sb
          .from('kudos')
          .delete()
          .eq('activity_id', activityId)
          .eq('user_id', uid);
    }
    RemoteBus.notify();
  }

  /// Komentar sebuah aktivitas, yang terlama di atas.
  Stream<List<Comment>> watchComments(String activityId) {
    if (!_remote) {
      return _db.watch<List<Comment>>(() => _db.commentsFor(activityId));
    }
    return liveQuery(() async {
      final rows = await _sb
          .from('comments')
          .select('id,user_id,body,created_at,profiles(display_name)')
          .eq('activity_id', activityId)
          .order('created_at', ascending: true);
      return [
        for (final r in rows)
          Comment(
            id: r['id'] as String,
            userId: r['user_id'] as String,
            userName:
                ((r['profiles'] as Map<String, dynamic>?)?['display_name']
                    as String?) ??
                'Pengguna',
            text: (r['body'] as String?) ?? '',
            createdAt:
                DateTime.tryParse((r['created_at'] as String?) ?? '')
                    ?.toLocal() ??
                DateTime.fromMillisecondsSinceEpoch(0),
          ),
      ];
    });
  }

  Future<void> addComment({
    required String activityId,
    required String userId,
    required String userName,
    required String text,
  }) async {
    if (!_remote) {
      return _db.addComment(
        activityId: activityId,
        userId: userId,
        userName: userName,
        text: text,
      );
    }
    await _sb.from('comments').insert({
      'activity_id': activityId,
      'user_id': userId,
      'body': text.trim(),
    });
    RemoteBus.notify();
  }

  Future<void> deleteComment({
    required String activityId,
    required String commentId,
  }) async {
    if (!_remote) {
      return _db.deleteComment(activityId: activityId, commentId: commentId);
    }
    await _sb.from('comments').delete().eq('id', commentId);
    RemoteBus.notify();
  }
}