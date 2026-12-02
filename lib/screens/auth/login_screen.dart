import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/supabase_config.dart';
import '../../core/theme/bootstrap_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/bs/bs_alert.dart';
import '../../widgets/bs/bs_button.dart';
import '../../widgets/bs/bs_card.dart';
import '../../widgets/bs/bs_text_field.dart';
import '../../widgets/reset_data.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailC = TextEditingController();
  final _passC = TextEditingController();

  bool _loading = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailC.dispose();
    _passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await context.read<AuthProvider>().login(_emailC.text, _passC.text);
      // Kalau berhasil, AuthGate otomatis pindah ke halaman utama.
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const onBlue = Colors.white;
    final onBlueSoft = Colors.white.withValues(alpha: 0.88);

    return Scaffold(
      backgroundColor: _loginBlue,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: _Bubble(size: 240, color: Colors.white.withValues(alpha: 0.08)),
          ),
          Positioned(
            bottom: -110,
            left: -80,
            child: _Bubble(size: 260, color: Colors.black.withValues(alpha: 0.12)),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/logo_foreground.png',
                          width: 88,
                          height: 88,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        AppConstants.appName,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          color: onBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rekam aktivitas, bagikan, dan saling menyemangati.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: onBlueSoft),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: Material(
                          color: Colors.white,
                          elevation: 8,
                          shadowColor: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: BsCard(
                            padding: const EdgeInsets.all(20),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'Masuk',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (_error != null) ...[
                                    BsAlert(
                                      message: _error!,
                                      variant: BsVariant.danger,
                                      icon: Icons.error_outline,
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  BsTextField(
                                    controller: _emailC,
                                    label: 'Email',
                                    hint: 'nama@email.com',
                                    prefixIcon: Icons.email_outlined,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    validator: (v) {
                                      final value = v?.trim() ?? '';
                                      if (value.isEmpty) {
                                        return 'Email wajib diisi';
                                      }
                                      if (!AuthService.isValidEmail(value)) {
                                        return 'Format email tidak valid';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  BsTextField(
                                    controller: _passC,
                                    label: 'Kata sandi',
                                    hint: 'Masukkan kata sandi',
                                    prefixIcon: Icons.lock_outline,
                                    obscureText: _hidePassword,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    suffix: IconButton(
                                      icon: Icon(
                                        _hidePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                      ),
                                      onPressed: () => setState(
                                        () => _hidePassword = !_hidePassword,
                                      ),
                                    ),
                                    validator: (v) => (v == null || v.isEmpty)
                                        ? 'Kata sandi wajib diisi'
                                        : null,
                                  ),
                                  const SizedBox(height: 20),
                                  BsButton(
                                    label: 'Masuk',
                                    block: true,
                                    loading: _loading,
                                    onPressed: _submit,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Belum punya akun?',
                            style: TextStyle(color: onBlueSoft),
                          ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const RegisterScreen(),
                                    ),
                                  ),
                            child: const Text(
                              'Daftar',
                              style: TextStyle(
                                color: onBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        SupabaseConfig.enabled
                            ? 'Akun Anda disimpan aman di server Supabase.'
                            : 'Tanpa server: akun dan aktivitas disimpan di '
                                  'localStorage perangkat ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                      // Tombol ini hanya relevan di mode lokal.
                      if (!SupabaseConfig.enabled)
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => confirmAndResetLocalData(context),
                          child: const Text(
                            'Atur ulang data lokal',
                            style: TextStyle(fontSize: 12, color: onBlue),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Warna latar layar masuk.
const Color _loginBlue = Color(0xFF1565C0);

/// Lingkaran dekoratif di sudut layar masuk.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}