import '../../core/supabase_config.dart';
import 'local_repositories.dart';
import 'repositories.dart';

enum BackendMode { local, supabase }

/// Kumpulan repository yang dipakai aplikasi. Satu flag (USE_SUPABASE) memilih
/// implementasi lokal atau Supabase.
///
/// Status sekarang: baru implementasi lokal yang ada. Layar belum memakai
/// kelas ini, jadi mengaktifkan flag belum mengubah perilaku aplikasi.
class AppServices {
  AppServices({
    required this.mode,
    required this.auth,
    required this.activities,
    required this.social,
    required this.follows,
    required this.users,
    required this.leaderboard,
  });

  /// Semua repository memakai LocalDb.
  factory AppServices.local() {
    return AppServices(
      mode: BackendMode.local,
      auth: LocalAuthRepository(),
      activities: LocalActivityRepository(),
      social: LocalSocialRepository(),
      follows: LocalFollowRepository(),
      users: LocalUserRepository(),
      leaderboard: LocalLeaderboardRepository(),
    );
  }

  /// Belum ditulis. Dilempar dengan sengaja supaya tidak diam-diam jatuh ke
  /// data lokal ketika orang mengira sedang memakai Supabase.
  factory AppServices.supabase() {
    throw UnimplementedError(
      'Implementasi Supabase belum ditulis. Nonaktifkan USE_SUPABASE.',
    );
  }

  /// Memilih berdasarkan konfigurasi build.
  factory AppServices.fromConfig() {
    return SupabaseConfig.enabled
        ? AppServices.supabase()
        : AppServices.local();
  }

  final BackendMode mode;
  final AuthRepository auth;
  final ActivityRepository activities;
  final SocialRepository social;
  final FollowRepository follows;
  final UserRepository users;
  final LeaderboardRepository leaderboard;
}
