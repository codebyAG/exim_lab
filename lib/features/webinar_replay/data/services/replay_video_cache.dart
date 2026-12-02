import 'dart:developer' as developer;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:path_provider/path_provider.dart';

/// Keeps one replay video on disk, named by its checksum, so it is downloaded
/// again only when the checksum changes.
///
/// Uses its own folder: the App Content cache deletes any file that isn't in
/// its manifest.
class ReplayVideoCache {
  static final Set<String> _downloading = {};

  Future<File?> _target(ReplayWebinar webinar) async {
    final name = webinar.checksum.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    if (name.isEmpty) return null; // nothing to judge freshness by
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/webinar_replay');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$name.mp4');
  }

  Future<File?> fileFor(ReplayWebinar webinar) async {
    try {
      final file = await _target(webinar);
      return file != null && await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// Why the last [download] failed, for the "couldn't play" screen.
  String? lastError;

  /// Downloads the video and returns the saved copy, or null on failure (the
  /// reason is in [lastError]). Callers that only want a warm cache may ignore
  /// the result.
  Future<File?> download(ReplayWebinar webinar) async {
    File? target;
    try {
      target = await _target(webinar);
      if (target == null) return null;
      if (await target.exists()) return target;
      if (!_downloading.add(target.path)) return null;

      final part = File('${target.path}.part');
      try {
        await Dio().download(webinar.videoUrl, part.path);
        await part.rename(target.path);
        await _deleteOthers(target);
        return target;
      } finally {
        _downloading.remove(target.path);
        if (await part.exists()) await part.delete();
      }
    } catch (e) {
      lastError = e.toString();
      developer.log('Replay download failed: $e', name: 'WEBINAR');
      return null;
    }
  }

  Future<void> remove(ReplayWebinar webinar) async {
    try {
      await (await fileFor(webinar))?.delete();
    } catch (_) {}
  }

  Future<void> _deleteOthers(File keep) async {
    final keepName = keep.uri.pathSegments.last;
    await for (final e in keep.parent.list()) {
      if (e is File && e.uri.pathSegments.last != keepName) {
        // Leave other in-progress downloads alone.
        if (!e.path.endsWith('.part')) await e.delete();
      }
    }
  }
}
