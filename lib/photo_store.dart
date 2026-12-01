import 'dart:typed_data';

import 'package:intl/intl.dart';

import 'photo_store_io.dart'
    if (dart.library.js_interop) 'photo_store_web.dart'
    as impl;

final checkInIdFmt = DateFormat('yyyy-MM-dd_HHmmss');

/// Parse "yyyy-MM-dd_HHmmss" (intl can't parse the run-together time digits).
DateTime? parseCheckInId(String id) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})_(\d{2})(\d{2})(\d{2})$')
      .firstMatch(id);
  if (m == null) return null;
  final n = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
  return DateTime(n[0], n[1], n[2], n[3], n[4], n[5]);
}

/// One progress-photo session (front / side / back).
class CheckIn {
  final String id; // yyyy-MM-dd_HHmmss
  final DateTime date;
  final Set<String> poses;
  CheckIn(this.id, this.date, this.poses);
  bool has(String pose) => poses.contains(pose);
}

/// Where photos live: files on Android/iOS, IndexedDB in the browser.
abstract class PhotoStore {
  Future<void> init();
  Future<List<CheckIn>> list();
  Future<void> save(String id, String pose, Uint8List bytes);
  Future<Uint8List?> read(String id, String pose);
  Future<void> deletePose(String id, String pose);
  Future<void> delete(String id);

  static PhotoStore create() => impl.createPhotoStore();

  static List<CheckIn> group(Iterable<(String id, String pose)> items) {
    final m = <String, Set<String>>{};
    for (final (id, pose) in items) {
      m.putIfAbsent(id, () => {}).add(pose);
    }
    final out = <CheckIn>[];
    m.forEach((id, poses) {
      final d = parseCheckInId(id);
      if (d != null) out.add(CheckIn(id, d, poses));
    });
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }
}
