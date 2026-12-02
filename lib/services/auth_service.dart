import '../core/app_exception.dart';
import '../data/local_db.dart';
import '../models/session_user.dart';

class AuthService {
  AuthService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;

  SessionUser? get currentUser => _db.currentUser;

  Future<SessionUser> register({
    required String name,
    required String email,
    required String password,
  }) {
    return _db.register(name: name, email: email, password: password);
  }

  Future<SessionUser> login({required String email, required String password}) {
    return _db.login(email: email, password: password);
  }

  Future<void> logout() => _db.logout();

  Future<void> updateDisplayName(String name) => _db.updateDisplayName(name);


  Future<void> resetLocalData() => _db.resetAll();

  static bool isValidEmail(String value) => LocalDb.isValidEmail(value);

  static String messageFor(Object error) {
    if (error is AppException) return error.message;
    return 'Terjadi kesalahan: $error';
  }
}
