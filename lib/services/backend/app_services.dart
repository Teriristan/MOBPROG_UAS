import '../../core/supabase_config.dart';
import 'local_repositories.dart';
import 'repositories.dart';

enum BackendMode { local, supabase }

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

  factory AppServices.supabase() {
    throw UnimplementedError(
      'Implementasi Supabase belum ditulis. Nonaktifkan USE_SUPABASE.',
    );
  }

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
