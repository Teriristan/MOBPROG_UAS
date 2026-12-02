class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://wqzcdumzqxqdtnpwezyh.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_f-On3LvdsOMI8qCk7PWikA_MJxGdA1Q',
  );

  static const bool useSupabase = bool.fromEnvironment(
    'USE_SUPABASE',
    defaultValue: true,
  );

  static String? validate({
    required bool use,
    required String url,
    required String key,
  }) {
    if (!use) return null;

    final cleanUrl = url.trim();
    final cleanKey = key.trim();

    if (cleanUrl.isEmpty ||
        cleanKey.isEmpty ||
        cleanKey == 'PASTE_KEY_PUBLISHABLE_DI_SINI') {
      return 'USE_SUPABASE aktif, tetapi SUPABASE_URL atau '
          'SUPABASE_PUBLISHABLE_KEY belum diisi. Isi defaultValue di '
          'supabase_config.dart atau jalankan dengan '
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

    final lower = cleanKey.toLowerCase();
    if (lower.startsWith('sb_secret_') || lower.contains('service_role')) {
      return 'Key yang diisi adalah key RAHASIA (secret/service_role). '
          'Jangan dipakai di aplikasi. Pakai key berawalan sb_publishable_.';
    }

    return null;
  }

  static String? get problem =>
      validate(use: useSupabase, url: url, key: publishableKey);

  static bool get enabled => useSupabase && problem == null;
}