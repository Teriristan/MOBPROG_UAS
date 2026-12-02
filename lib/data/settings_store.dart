import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../models/activity_type.dart';
import '../models/app_settings.dart';

/// Membaca dan menulis [AppSettings].
///
/// * Jenis aktivitas bawaan dan mode simulasi: SharedPreferences (per perangkat).
/// * Target mingguan: kalau mode Supabase nyala dan pengguna sudah masuk,
///   disimpan di tabel `weekly_goals` (ikut akun, di perangkat mana pun).
///   Kalau tidak, di SharedPreferences seperti sebelumnya.
class SettingsStore {
  SettingsStore([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static const String keyDefaultType = 'lariku_setting_default_type';
  static const String keySimulate = 'lariku_setting_simulate';
  static const String keyWeeklyGoalKm = 'lariku_setting_weekly_goal_km';

  /// UID pengguna bila target mingguan harus disimpan di Supabase, selain itu null.
  String? get _remoteUid {
    if (!SupabaseConfig.useSupabase) return null;
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null; // Supabase belum diinisialisasi
    }
  }

  SupabaseClient get _sb => Supabase.instance.client;

  /// Membaca pengaturan. Nilai yang belum ada, atau bertipe salah karena
  /// penyimpanan diubah manual, diganti nilai bawaan.
  Future<AppSettings> load() async {
    const defaults = AppSettings();

    final type = await _tryRead<String>(() => _prefs.getString(keyDefaultType));
    final simulate = await _tryRead<bool>(() => _prefs.getBool(keySimulate));

    int? goal;
    final uid = _remoteUid;
    if (uid != null) {
      try {
        final row = await _sb
            .from('weekly_goals')
            .select('goal_km')
            .eq('user_id', uid)
            .maybeSingle();
        goal = (row?['goal_km'] as num?)?.toInt();
      } catch (_) {
        goal = await _tryRead<int>(() => _prefs.getInt(keyWeeklyGoalKm));
      }
    } else {
      goal = await _tryRead<int>(() => _prefs.getInt(keyWeeklyGoalKm));
    }

    return AppSettings(
      defaultType: type == null
          ? defaults.defaultType
          : ActivityType.fromKey(type),
      simulateByDefault: simulate ?? defaults.simulateByDefault,
      weeklyGoalKm: goal == null
          ? defaults.weeklyGoalKm
          : AppSettings.clampGoal(goal),
    );
  }

  Future<void> saveDefaultType(ActivityType type) =>
      _prefs.setString(keyDefaultType, type.name);

  Future<void> saveSimulate(bool value) => _prefs.setBool(keySimulate, value);

  Future<void> saveWeeklyGoalKm(int km) async {
    final clamped = AppSettings.clampGoal(km);
    final uid = _remoteUid;
    if (uid == null) {
      await _prefs.setInt(keyWeeklyGoalKm, clamped);
      return;
    }
    await _sb.from('weekly_goals').upsert({
      'user_id': uid,
      'goal_km': clamped,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  /// Menghapus semua pengaturan, sehingga [load] memberi nilai bawaan.
  Future<void> clear() async {
    await _prefs.remove(keyDefaultType);
    await _prefs.remove(keySimulate);
    await _prefs.remove(keyWeeklyGoalKm);
    final uid = _remoteUid;
    if (uid != null) {
      await _sb.from('weekly_goals').delete().eq('user_id', uid);
    }
  }

  static Future<T?> _tryRead<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }
}