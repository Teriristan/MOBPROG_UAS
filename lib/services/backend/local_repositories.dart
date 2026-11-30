// Implementasi lokal dari kontrak di repositories.dart.
//
// Hanya pembungkus tipis di atas service yang sudah ada. Tidak ada logika
// baru dan LocalDb tidak diubah, jadi perilaku aplikasi sekarang tetap sama.

import 'dart:typed_data';

import '../../data/local_db.dart';
import '../../models/activity.dart';
import '../../models/activity_type.dart';
import '../../models/app_user.dart';
import '../../models/comment.dart';
import '../../models/session_user.dart';
import '../activity_service.dart';
import '../auth_service.dart';
import '../follow_service.dart';
import '../leaderboard_service.dart';
import '../social_service.dart';
import '../user_service.dart';
import 'repositories.dart';

class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository({AuthService? service})
    : _service = service ?? AuthService();

  final AuthService _service;

  @override
  SessionUser? get currentUser => _service.currentUser;

  @override
  Stream<SessionUser?> get changes => const Stream<SessionUser?>.empty();

  @override
  Future<SessionUser> register({
    required String name,
    required String email,
    required String password,
  }) {
    return _service.register(name: name, email: email, password: password);
  }

  @override
  Future<SessionUser> login({required String email, required String password}) {
    return _service.login(email: email, password: password);
  }

  @override
  Future<void> logout() => _service.logout();

  @override
  Future<void> updateDisplayName(String name) =>
      _service.updateDisplayName(name);
}

class LocalActivityRepository implements ActivityRepository {
  LocalActivityRepository({ActivityService? service})
    : _service = service ?? ActivityService();

  final ActivityService _service;

  @override
  Future<String> create(Activity activity) => _service.create(activity);

  @override
  Stream<List<Activity>> watchFeed({int limit = 30}) =>
      _service.watchFeed(limit: limit);

  @override
  Stream<List<Activity>> watchFeedOf(Set<String> userIds, {int limit = 50}) =>
      _service.watchFeedOf(userIds, limit: limit);

  @override
  Stream<List<Activity>> watchByUser(String uid) => _service.watchByUser(uid);

  @override
  Stream<Activity?> watchOne(String id) => _service.watchOne(id);

  @override
  Future<void> delete(String id) => _service.delete(id);
}

class LocalSocialRepository implements SocialRepository {
  LocalSocialRepository({SocialService? service})
    : _service = service ?? SocialService();

  final SocialService _service;

  @override
  Future<void> setKudos({
    required String activityId,
    required String uid,
    required bool give,
  }) {
    return _service.setKudos(activityId: activityId, uid: uid, give: give);
  }

  @override
  Stream<List<Comment>> watchComments(String activityId) =>
      _service.watchComments(activityId);

  @override
  Future<void> addComment({
    required String activityId,
    required String userId,
    required String userName,
    required String text,
  }) {
    return _service.addComment(
      activityId: activityId,
      userId: userId,
      userName: userName,
      text: text,
    );
  }

  @override
  Future<void> deleteComment({
    required String activityId,
    required String commentId,
  }) {
    return _service.deleteComment(
      activityId: activityId,
      commentId: commentId,
    );
  }
}

class LocalFollowRepository implements FollowRepository {
  LocalFollowRepository({FollowService? service})
    : _service = service ?? FollowService();

  final FollowService _service;

  @override
  Future<void> follow(String me, String target) => _service.follow(me, target);

  @override
  Future<void> unfollow(String me, String target) =>
      _service.unfollow(me, target);

  @override
  Stream<Set<String>> watchFollowingIds(String uid) =>
      _service.watchFollowingIds(uid);

  @override
  Stream<Set<String>> watchFollowerIds(String uid) =>
      _service.watchFollowerIds(uid);

  @override
  Stream<int> watchFollowersCount(String uid) =>
      _service.watchFollowersCount(uid);

  @override
  Stream<int> watchFollowingCount(String uid) =>
      _service.watchFollowingCount(uid);
}

class LocalUserRepository implements UserRepository {
  LocalUserRepository({UserService? service})
    : _service = service ?? UserService();

  final UserService _service;

  @override
  Future<AppUser?> getUser(String uid) => _service.getUser(uid);

  @override
  Stream<AppUser?> watchUser(String uid) => _service.watchUser(uid);

  @override
  Future<List<AppUser>> search(String keyword) => _service.search(keyword);

  @override
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required String bio,
  }) {
    return _service.updateProfile(
      uid: uid,
      displayName: displayName,
      bio: bio,
    );
  }

  @override
  Future<void> updatePhoto(String uid, Uint8List bytes) =>
      _service.updatePhoto(uid, bytes);

  @override
  Future<void> removePhoto(String uid) => _service.removePhoto(uid);
}

class LocalLeaderboardRepository implements LeaderboardRepository {
  LocalLeaderboardRepository({LeaderboardService? service, LocalDb? db})
    : _db = db ?? LocalDb.instance,
      _service = service ?? LeaderboardService(db: db);

  final LeaderboardService _service;
  final LocalDb _db;

  @override
  Stream<List<LeaderboardEntry>> watchRanking({
    required DateTime since,
    ActivityType? type,
    bool onlyFollowing = false,
  }) {
    return _service.watchSince(since).map((activities) {
      Set<String>? onlyUsers;
      if (onlyFollowing) {
        // Sama dengan layar leaderboard sekarang: saya + yang saya ikuti.
        final me = _db.currentUser?.uid;
        onlyUsers = me == null
            ? <String>{}
            : <String>{me, ..._db.followingOf(me)};
      }
      return LeaderboardService.rank(
        activities,
        type: type,
        onlyUsers: onlyUsers,
      );
    });
  }
}
