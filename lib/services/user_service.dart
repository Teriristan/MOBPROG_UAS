import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../data/local_db.dart';
import '../models/app_user.dart';

class UserService {
  UserService({LocalDb? db}) : _db = db ?? LocalDb.instance;

  final LocalDb _db;
  bool get _remote => SupabaseConfig.useSupabase;
  SupabaseClient get _sb => Supabase.instance.client;

  AppUser _fromRow(Map<String, dynamic> r) => AppUser(
        uid: r['id'] as String,
        displayName: (r['display_name'] as String?) ?? 'Pengguna',
        bio: (r['bio'] as String?) ?? '',
        photo: r['photo'] as String?,
        createdAt: DateTime.tryParse((r['created_at'] as String?) ?? ''),
      );

  Future<AppUser?> getUser(String uid) async {
    if (!_remote) return _db.userById(uid);
    final row = await _sb.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : _fromRow(row);
  }

  Stream<AppUser?> watchUser(String uid) {
    if (!_remote) return _db.watch<AppUser?>(() => _db.userById(uid));
    return _sb
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((rows) => rows.isEmpty ? null : _fromRow(rows.first));
  }

  Future<List<AppUser>> search(String keyword) async {
    if (!_remote) return _db.searchUsers(keyword);
    final q = keyword.trim().replaceAll(RegExp(r'[%,()]'), '');
    var query = _sb.from('profiles').select();
    if (q.isNotEmpty) query = query.ilike('display_name', '%$q%');
    final rows = await query
        .order(q.isEmpty ? 'created_at' : 'display_name', ascending: q.isNotEmpty)
        .limit(20);
    return rows.map<AppUser>(_fromRow).toList();
  }

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required String bio,
  }) async {
    if (!_remote) {
      return _db.updateProfile(uid: uid, displayName: displayName, bio: bio);
    }
    await _sb
        .from('profiles')
        .update({'display_name': displayName.trim(), 'bio': bio.trim()})
        .eq('id', uid);
  }

  Future<void> updatePhoto(String uid, Uint8List bytes) async {
    if (!_remote) return _db.setUserPhoto(uid, base64Encode(bytes));
    await _sb.from('profiles').update({'photo': base64Encode(bytes)}).eq('id', uid);
  }

  Future<void> removePhoto(String uid) async {
    if (!_remote) return _db.setUserPhoto(uid, null);
    await _sb.from('profiles').update({'photo': null}).eq('id', uid);
  }
}