import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme/bootstrap_theme.dart';
import '../core/supabase_config.dart';
import '../data/local_db.dart';
import '../services/user_service.dart';

/// Avatar bulat. Bila [uid] diberikan dan pengguna itu punya foto profil,
/// foto ditampilkan. Selain itu, tampil huruf pertama nama.
class UserAvatar extends StatefulWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.radius = 20,
    this.uid,
  });

  final String name;
  final double radius;

  /// ID pengguna, untuk mengambil foto profilnya. Boleh kosong.
  final String? uid;

  static const List<Color> _palette = [
    BsColors.primary,
    BsColors.success,
    BsColors.danger,
    BsColors.secondary,
    BsColors.dark,
    BsColors.purple,
  ];

  // Hasil decode disimpan supaya foto tidak di-decode ulang tiap build.
  static final Map<String, Uint8List> _decoded = <String, Uint8List>{};

  @override
  State<UserAvatar> createState() => _UserAvatarState();

  static Uint8List? _decode(String? base64Text) {
    if (base64Text == null || base64Text.isEmpty) return null;
    final cached = _decoded[base64Text];
    if (cached != null) return cached;
    try {
      final bytes = base64Decode(base64Text);
      if (_decoded.length >= 40) _decoded.clear();
      _decoded[base64Text] = bytes;
      return bytes;
    } on FormatException {
      return null;
    }
  }
}

class _UserAvatarState extends State<UserAvatar> {
  Stream<String?>? _stream;
  String? _initial;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void didUpdateWidget(covariant UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) _setup();
  }

  // Stream dibuat sekali per uid, bukan tiap build.
  void _setup() {
    final id = widget.uid;
    if (id == null) {
      _stream = null;
      _initial = null;
      return;
    }
    if (SupabaseConfig.useSupabase) {
      _initial = null;
      _stream = UserService().watchUser(id).map((u) => u?.photo);
    } else {
      final db = LocalDb.instance;
      _initial = db.userById(id)?.photo;
      _stream = db.watch<String?>(() => db.userById(id)?.photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    if (stream == null) return _initials();
    return StreamBuilder<String?>(
      initialData: _initial,
      stream: stream,
      builder: (context, snap) {
        final bytes = UserAvatar._decode(snap.data);
        if (bytes == null) return _initials();
        return CircleAvatar(
          radius: widget.radius,
          backgroundColor: BsColors.secondary,
          backgroundImage: MemoryImage(bytes),
        );
      },
    );
  }

  Widget _initials() {
    final trimmed = widget.name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    final seed = trimmed.codeUnits.fold<int>(0, (sum, c) => sum + c);

    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: UserAvatar._palette[seed % UserAvatar._palette.length],
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: widget.radius * 0.9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}