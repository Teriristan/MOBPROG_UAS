import 'dart:async';

import 'package:flutter/foundation.dart';

/// Pemicu "data berubah" yang dipakai bersama oleh semua service Supabase.
/// Setelah menulis data (aktivitas, kudos, komentar), service memanggil
/// [notify] supaya layar yang sedang terbuka langsung mengambil data baru.
class RemoteBus {
  RemoteBus._();

  static final StreamController<void> _c = StreamController<void>.broadcast();

  static Stream<void> get changes => _c.stream;
  static void notify() => _c.add(null);
}

/// Mengubah satu query Supabase menjadi Stream yang diperbarui:
///   * langsung saat ada yang mendengarkan,
///   * setiap [every] (supaya perubahan dari pengguna lain ikut muncul),
///   * setiap [RemoteBus.notify] (perubahan dari perangkat ini).
///
/// View seperti `activity_feed` tidak mendukung realtime, jadi pakai cara ini.
Stream<T> liveQuery<T>(
  Future<T> Function() fetch, {
  Duration every = const Duration(seconds: 8),
}) {
  late final StreamController<T> c;
  Timer? timer;
  StreamSubscription<void>? sub;
  var busy = false;
  var dirty = false;
  var hasValue = false;

  Future<void> load() async {
    if (c.isClosed) return;
    if (busy) {
      dirty = true;
      return;
    }
    busy = true;
    try {
      do {
        dirty = false;
        try {
          final v = await fetch();
          if (!c.isClosed) {
            c.add(v);
            hasValue = true;
          }
        } catch (e, st) {
          debugPrint('liveQuery error: $e');
          // Error hanya diteruskan bila belum ada data sama sekali.
          if (!hasValue && !c.isClosed) c.addError(e, st);
        }
      } while (dirty && !c.isClosed);
    } finally {
      busy = false;
    }
  }

  c = StreamController<T>(
    onListen: () {
      load();
      timer = Timer.periodic(every, (_) => load());
      sub = RemoteBus.changes.listen((_) => load());
    },
    onCancel: () {
      timer?.cancel();
      sub?.cancel();
    },
  );
  return c.stream;
}