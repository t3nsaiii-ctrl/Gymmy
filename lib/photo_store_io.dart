import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'photo_store.dart';

PhotoStore createPhotoStore() => _FilePhotoStore();

class _FilePhotoStore extends PhotoStore {
  late Directory _root;

  @override
  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory('${docs.path}/progress_photos');
    if (!_root.existsSync()) _root.createSync(recursive: true);
  }

  File _f(String id, String pose) => File('${_root.path}/$id/$pose.jpg');

  @override
  Future<List<CheckIn>> list() async {
    final items = <(String, String)>[];
    for (final d in _root.listSync().whereType<Directory>()) {
      final id = d.path.split(Platform.pathSeparator).last;
      for (final f in d.listSync().whereType<File>()) {
        final name = f.path.split(Platform.pathSeparator).last;
        if (name.endsWith('.jpg'))
          items.add((id, name.substring(0, name.length - 4)));
      }
    }
    return PhotoStore.group(items);
  }

  @override
  Future<void> save(String id, String pose, Uint8List bytes) async {
    final f = _f(id, pose);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List?> read(String id, String pose) async {
    final f = _f(id, pose);
    return f.existsSync() ? f.readAsBytes() : null;
  }

  @override
  Future<void> deletePose(String id, String pose) async {
    final f = _f(id, pose);
    if (f.existsSync()) await f.delete();
    final d = f.parent;
    if (d.existsSync() && d.listSync().isEmpty) await d.delete();
  }

  @override
  Future<void> delete(String id) async {
    final d = Directory('${_root.path}/$id');
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
