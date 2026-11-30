// Kontrak (interface) untuk akses data Lariku.
//
// Bentuk method sengaja SAMA dengan service lokal yang sekarang dipakai
// (AuthService, ActivityService, dst.), supaya layar bisa dipindah ke kontrak
// ini nanti tanpa mengubah cara pakainya. Ada dua implementasi:
//   * lokal    -> local_repositories.dart (membungkus LocalDb, sudah ada)
//   * Supabase -> belum ditulis (tahap berikutnya, setelah fondasi direview)
//
// Catatan perbedaan perilaku yang perlu diingat saat menulis versi Supabase:
//   * Pembacaan lokal bersifat sinkron di memori; Supabase selalu asinkron.
//     Karena itu semua pembacaan di sini berbentuk Future atau Stream.
//   * Foto profil: lokal menyimpan base64 di AppUser.photo; Supabase
//     menyimpannya di bucket "avatars" dan hanya mencatat avatar_path.

import 'dart:typed_data';

import '../../models/activity.dart';
import '../../models/activity_type.dart';
import '../../models/app_user.dart';
import '../../models/comment.dart';
import '../../models/session_user.dart';
import '../leaderboard_service.dart' show LeaderboardEntry;

/// Akun dan sesi login.
abstract interface class AuthRepository {
  SessionUser? get currentUser;

  /// Perubahan sesi yang terjadi di luar aksi login/logout pada objek ini,
  /// misalnya token Supabase kedaluwarsa. Versi lokal tidak pernah mengirim.
  Stream<SessionUser?> get changes;

  Future<SessionUser> register({
    required String name,
    required String email,
    required String password,
  });

  Future<SessionUser> login({required String email, required String password});

  Future<void> logout();

  Future<void> updateDisplayName(String name);
}

/// Aktivitas (lari, sepeda, jalan).
abstract interface class ActivityRepository {
  Future<String> create(Activity activity);

  Stream<List<Activity>> watchFeed({int limit = 30});

  /// Feed "Mengikuti": aktivitas milik [userIds].
  Stream<List<Activity>> watchFeedOf(Set<String> userIds, {int limit = 50});

  Stream<List<Activity>> watchByUser(String uid);

  /// Bernilai null bila aktivitas sudah dihapus.
  Stream<Activity?> watchOne(String id);

  /// Menghapus aktivitas beserta komentarnya.
  Future<void> delete(String id);
}

/// Kudos dan komentar.
abstract interface class SocialRepository {
  Future<void> setKudos({
    required String activityId,
    required String uid,
    required bool give,
  });

  Stream<List<Comment>> watchComments(String activityId);

  Future<void> addComment({
    required String activityId,
    required String userId,
    required String userName,
    required String text,
  });

  Future<void> deleteComment({
    required String activityId,
    required String commentId,
  });
}

/// Mengikuti / diikuti.
abstract interface class FollowRepository {
  Future<void> follow(String me, String target);

  Future<void> unfollow(String me, String target);

  Stream<Set<String>> watchFollowingIds(String uid);

  Stream<Set<String>> watchFollowerIds(String uid);

  Stream<int> watchFollowersCount(String uid);

  Stream<int> watchFollowingCount(String uid);
}

/// Profil pengguna.
abstract interface class UserRepository {
  Future<AppUser?> getUser(String uid);

  Stream<AppUser?> watchUser(String uid);

  Future<List<AppUser>> search(String keyword);

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required String bio,
  });

  Future<void> updatePhoto(String uid, Uint8List bytes);

  Future<void> removePhoto(String uid);
}

/// Peringkat. Versi Supabase memanggil fungsi `leaderboard(...)` di server;
/// versi lokal menghitung dari aktivitas di memori.
abstract interface class LeaderboardRepository {
  /// Peringkat sejak [since], urut jarak terbesar. [type] null = semua jenis.
  /// [onlyFollowing] true = hanya saya dan orang yang saya ikuti.
  Stream<List<LeaderboardEntry>> watchRanking({
    required DateTime since,
    ActivityType? type,
    bool onlyFollowing = false,
  });
}
