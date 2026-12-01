import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

import 'photo_store.dart';

PhotoStore createPhotoStore() => _IdbPhotoStore();

/// Browser storage: one IndexedDB object store, key "<checkInId>/<pose>".
class _IdbPhotoStore extends PhotoStore {
  static const _store = 'photos';
  late Database _db;

  @override
  Future<void> init() async {
    _db = await idbFactoryBrowser.open(
      'gym_tracker_photos',
      version: 1,
      onUpgradeNeeded: (VersionChangeEvent e) {
        if (!e.database.objectStoreNames.contains(_store)) {
          e.database.createObjectStore(_store);
        }
      },
    );
  }

  @override
  Future<List<CheckIn>> list() async {
    final tx = _db.transaction(_store, idbModeReadOnly);
    final keys = await tx.objectStore(_store).getAllKeys();
    await tx.completed;
    final items = <(String, String)>[];
    for (final k in keys) {
      final parts = k.toString().split('/');
      if (parts.length == 2) items.add((parts[0], parts[1]));
    }
    return PhotoStore.group(items);
  }

  @override
  Future<void> save(String id, String pose, Uint8List bytes) async {
    final tx = _db.transaction(_store, idbModeReadWrite);
    await tx.objectStore(_store).put(bytes, '$id/$pose');
    await tx.completed;
  }

  @override
  Future<Uint8List?> read(String id, String pose) async {
    final tx = _db.transaction(_store, idbModeReadOnly);
    final v = await tx.objectStore(_store).getObject('$id/$pose');
    await tx.completed;
    if (v == null) return null;
    if (v is Uint8List) return v;
    if (v is ByteBuffer) return v.asUint8List();
    if (v is List) return Uint8List.fromList(v.cast<int>());
    return null;
  }

  @override
  Future<void> deletePose(String id, String pose) async {
    final tx = _db.transaction(_store, idbModeReadWrite);
    await tx.objectStore(_store).delete('$id/$pose');
    await tx.completed;
  }

  @override
  Future<void> delete(String id) async {
    final tx = _db.transaction(_store, idbModeReadWrite);
    final s = tx.objectStore(_store);
    for (final k in await s.getAllKeys()) {
      if (k.toString().startsWith('$id/')) await s.delete(k);
    }
    await tx.completed;
  }
}
