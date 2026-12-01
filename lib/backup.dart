import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'food.dart';
import 'program.dart';
import 'store.dart';
import 'theme.dart';

const _appId = 'gym_tracker_backup';

/// Everything in one .zip: data.json (all saved settings and logs) + photos/<checkIn>/<pose>.jpg
Future<Uint8List> buildBackup(AppStore store) async {
  final prefs = await SharedPreferences.getInstance();
  final data = <String, Object?>{
    for (final k in prefs.getKeys())
      if (k != 'lastBackup') k: prefs.get(k),
  };
  final arch = Archive();
  final json = utf8.encode(
    jsonEncode({
      'app': _appId,
      'version': 1,
      'created': DateTime.now().toIso8601String(),
      'prefs': data,
    }),
  );
  arch.addFile(ArchiveFile.bytes('data.json', json));
  for (final c in store.checkIns()) {
    for (final p in c.poses) {
      final bytes = await store.photos.read(c.id, p);
      if (bytes != null)
        arch.addFile(ArchiveFile.bytes('photos/${c.id}/$p.jpg', bytes));
    }
  }
  return ZipEncoder().encodeBytes(arch);
}

class RestoreSummary {
  final int photosAdded, photosSkipped;
  final DateTime? created;
  RestoreSummary(this.photosAdded, this.photosSkipped, this.created);
}

/// Restores a backup made by [buildBackup]. Logs, weights and program progress
/// are replaced by the backup's; photos are added (existing ones are kept).
Future<RestoreSummary> restoreBackup(
  Uint8List zip,
  AppStore store,
  Programs prog,
) async {
  final arch = ZipDecoder().decodeBytes(zip);
  final dataFile = arch.findFile('data.json');
  if (dataFile == null)
    throw const FormatException('This file is not a Gymmy backup.');
  final meta =
      jsonDecode(utf8.decode(dataFile.content)) as Map<String, dynamic>;
  if (meta['app'] != _appId)
    throw const FormatException('This file is not a Gymmy backup.');

  final prefs = await SharedPreferences.getInstance();
  for (final k in [
    'workouts',
    'weights',
    'restSeconds',
    'goalWeight',
    'activeProgram',
    'dayNotes',
    'weighReminderOn',
    'weighReminderMinutes',
    for (final m in programs) ...[
      m.logsKey,
      '${m.logsKey}_swaps',
      '${m.logsKey}_pairs',
    ],
    ...FoodStore.keys,
  ]) {
    await prefs.remove(k);
  }
  final data = (meta['prefs'] as Map<String, dynamic>);
  for (final e in data.entries) {
    final v = e.value;
    if (v is String) {
      await prefs.setString(e.key, v);
    } else if (v is bool) {
      await prefs.setBool(e.key, v);
    } else if (v is int) {
      await prefs.setInt(e.key, v);
    } else if (v is double) {
      await prefs.setDouble(e.key, v);
    } else if (v is List) {
      await prefs.setStringList(e.key, v.cast<String>());
    }
  }

  final existing = {
    for (final c in store.checkIns())
      for (final p in c.poses) '${c.id}/$p',
  };
  var added = 0, skipped = 0;
  for (final f in arch.files) {
    final m = RegExp(r'^photos/([^/]+)/([a-z]+)\.jpg$').firstMatch(f.name);
    if (m == null || !f.isFile) continue;
    final key = '${m.group(1)}/${m.group(2)}';
    if (existing.contains(key)) {
      skipped++;
      continue;
    }
    await store.photos.save(m.group(1)!, m.group(2)!, f.content);
    added++;
  }
  await store.reload();
  await prog.reload();
  return RestoreSummary(
    added,
    skipped,
    DateTime.tryParse(meta['created'] as String? ?? ''),
  );
}

/// Bottom sheet with "Save backup" and "Restore from backup".
Future<void> showBackupSheet(
  BuildContext context,
  AppStore store,
  Programs prog,
) {
  return showModalBottomSheet(
    useSafeArea: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _BackupSheet(store: store, prog: prog),
  );
}

class _BackupSheet extends StatefulWidget {
  final AppStore store;
  final Programs prog;
  const _BackupSheet({required this.store, required this.prog});
  @override
  State<_BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<_BackupSheet> {
  String? _busy;
  String? _message;
  bool _error = false;

  Future<void> _export() async {
    setState(() {
      _busy = 'Packing your data and photos…';
      _message = null;
    });
    try {
      final bytes = await buildBackup(widget.store);
      final name =
          'gymmy-backup-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.zip';
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final res = await SharePlus.instance.share(
        ShareParams(
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
          files: [
            XFile.fromData(bytes, mimeType: 'application/zip', name: name),
          ],
          fileNameOverrides: [name],
          title: 'Gymmy backup',
          downloadFallbackEnabled: true,
        ),
      );
      if (res.status != ShareResultStatus.dismissed)
        widget.store.markBackedUp();
      setState(() {
        _error = false;
        _message = res.status == ShareResultStatus.dismissed
            ? 'Backup not saved. The share sheet was closed.'
            : 'Backup ready (${(bytes.length / 1024 / 1024).toStringAsFixed(1)} MB). '
                  'Save it to Files, Google Drive or iCloud Drive.';
      });
    } catch (e) {
      setState(() {
        _error = true;
        _message = 'Could not create the backup: $e';
      });
    } finally {
      setState(() => _busy = null);
    }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore from backup?'),
        content: const Text(
          'Your workout logs, weights and program progress on this device will be replaced by the backup. '
          'Photos from the backup are added; photos already here are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Choose backup file'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (picked.isEmpty) return;
    setState(() {
      _busy = 'Restoring…';
      _message = null;
    });
    try {
      final bytes = await picked.first.readAsBytes();
      final r = await restoreBackup(bytes, widget.store, widget.prog);
      setState(() {
        _error = false;
        _message =
            'Restored${r.created == null ? '' : ' backup from ${DateFormat('d MMM yyyy').format(r.created!)}'}. '
            '${r.photosAdded} photo${r.photosAdded == 1 ? '' : 's'} added'
            '${r.photosSkipped > 0 ? ', ${r.photosSkipped} already here' : ''}.';
      });
    } on FormatException catch (e) {
      setState(() {
        _error = true;
        _message = e.message;
      });
    } catch (e) {
      setState(() {
        _error = true;
        _message = 'Could not restore this file: $e';
      });
    } finally {
      setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final last = widget.store.lastBackup;
    final photos = widget.store.checkIns().fold<int>(
      0,
      (a, c) => a + c.poses.length,
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Backup and restore', style: tt.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'A backup is one .zip file with your workouts, program progress, weights, settings and all $photos progress photos. '
              'Use it to keep a safe copy, or to move everything to another phone or browser.',
              style: tt.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(
              last == null
                  ? 'No backup made yet.'
                  : 'Last backup: ${DateFormat('EEE d MMM yyyy, h:mm a').format(last)}',
              style: tt.labelMedium?.copyWith(
                color: last == null ? C.yellow : C.dust,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: C.green,
              ),
              onPressed: _busy == null ? _export : null,
              icon: const Icon(Icons.save_alt),
              label: const Text('Save backup'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy == null ? _import : null,
              icon: const Icon(Icons.restore),
              label: const Text('Restore from backup'),
            ),
            if (_busy != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text(_busy!),
                  ],
                ),
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _message!,
                  style: tt.bodyMedium?.copyWith(
                    color: _error ? C.red : C.chalk,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
