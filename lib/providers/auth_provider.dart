import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/supabase_config.dart';
import '../models/session_user.dart';
import '../services/auth_service.dart';
import '../services/backend/local_repositories.dart';
import '../services/backend/repositories.dart';
import '../services/backend/supabase_auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService, AuthRepository? repository})
    : _local = authService ?? AuthService(),
      _auth =
          repository ??
          (SupabaseConfig.enabled
              ? SupabaseAuthRepository()
              : LocalAuthRepository(service: authService)) {
    _user = _auth.currentUser;
    _sub = _auth.changes.listen(_onRemoteChange);
  }

  final AuthRepository _auth;

  final AuthService _local;

  StreamSubscription<SessionUser?>? _sub;
  SessionUser? _user;

  SessionUser? get user => _user;
  bool get isLoggedIn => _user != null;

  String get displayName {
    final u = _user;
    if (u == null) return 'Pengguna';
    final name = u.displayName.trim();
    if (name.isNotEmpty) return name;
    return u.email.split('@').first;
  }

  String get email => _user?.email ?? '';

  Future<void> login(String email, String password) async {
    _user = await _auth.login(email: email, password: password);
    notifyListeners();
  }

  Future<void> register(String name, String email, String password) async {
    _user = await _auth.register(name: name, email: email, password: password);
    notifyListeners();
  }

  Future<void> updateDisplayName(String name) async {
    await _auth.updateDisplayName(name);
    _user = _auth.currentUser;
    notifyListeners();
  }

  Future<void> logout() async {
    await _auth.logout();
    _user = null;
    notifyListeners();
  }

  Future<void> resetLocalData() async {
    try {
      await _local.resetLocalData();
    } finally {
      syncSession();
    }
  }

  void syncSession() {
    _user = _auth.currentUser;
    notifyListeners();
  }

  void _onRemoteChange(SessionUser? next) {
    final prev = _user;
    if (prev?.uid == next?.uid &&
        prev?.email == next?.email &&
        prev?.displayName == next?.displayName) {
      return;
    }
    _user = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> forceRequireLogin() async {
    await _auth.logout();
    _user = null;
    notifyListeners();
  }
}