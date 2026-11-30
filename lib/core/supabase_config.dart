/// Konfigurasi Supabase, dibaca saat build lewat `--dart-define`.
///
/// Nilai TIDAK ditulis di kode. Cara pakai (lihat `dart_define.example.json`):
///
///   flutter run --dart-define-from-file=dart_define.json
///
/// Tanpa flag `USE_SUPABASE=true`, aplikasi berjalan seperti biasa dengan
/// LocalDb dan Supabase tidak disentuh sama sekali.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Saklar utama. Default mati.
  static const bool useSupabase = bool.fromEnvironment('USE_SUPABASE');

  /// Mengembalikan pesan masalah (Bahasa Indonesia), atau null bila konfigurasi
  /// layak dipakai. Dipisah dari konstanta agar bisa dites.
  static String? validate({
    required bool use,
    required String url,
    required String key,
  }) {
    if (!use) return null;

    final cleanUrl = url.trim();
    final cleanKey = key.trim();

    if (cleanUrl.isEmpty || cleanKey.isEmpty) {
      return 'USE_SUPABASE aktif, tetapi SUPABASE_URL atau '
          'SUPABASE_PUBLISHABLE_KEY belum diisi. Jalankan dengan '
          '--dart-define-from-file=dart_define.json.';
    }

    final uri = Uri.tryParse(cleanUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      return 'SUPABASE_URL tidak valid. Harus berbentuk '
          'https://<project>.supabase.co.';
    }

    // Key rahasia tidak boleh masuk ke aplikasi klien.
    final lower = cleanKey.toLowerCase();
    if (lower.startsWith('sb_secret_') || lower.contains('service_role')) {
      return 'Key yang diisi adalah key RAHASIA (secret/service_role). '
          'Jangan dipakai di aplikasi. Pakai key berawalan sb_publishable_.';
    }

    return null;
  }

  /// Validasi atas nilai build saat ini.
  static String? get problem =>
      validate(use: useSupabase, url: url, key: publishableKey);

  /// True bila Supabase diminta dan konfigurasinya layak.
  static bool get enabled => useSupabase && problem == null;
}
