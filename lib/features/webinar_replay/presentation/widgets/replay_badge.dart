import 'dart:async';

import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:exim_lab/features/webinar_replay/data/services/replay_service.dart';
import 'package:exim_lab/features/webinar_replay/data/services/replay_video_cache.dart';
import 'package:exim_lab/features/webinar_replay/presentation/screens/replay_player_screen.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Small floating video of the recorded webinar on the home screen, labelled
/// as a replay. Renders nothing when there is no replay.
///
/// Kept cheap on purpose: one muted player, from the file on disk, paused
/// whenever it isn't on screen and released while the full player is open.
class ReplayBadge extends StatefulWidget {
  const ReplayBadge({super.key});

  @override
  State<ReplayBadge> createState() => _ReplayBadgeState();
}

class _ReplayBadgeState extends State<ReplayBadge> with WidgetsBindingObserver {
  static const _width = 128.0;
  static const _height = 80.0;

  /// Closed by the user: stays hidden until the app is restarted.
  static String? _dismissedId;

  final _cache = ReplayVideoCache();
  ReplayData? _data;
  VideoPlayerController? _preview;
  String? _previewUrl;
  Timer? _endTimer;
  bool _fetching = false;
  bool _visible = true;
  bool _foreground = true;
  bool _playerOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _fetch();
    if (state == AppLifecycleState.paused) _endTimer?.cancel();
    _syncPlayback();
  }

  @override
  void dispose() {
    _endTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _releasePreview();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    final data = await ReplayService().current();
    _fetching = false;
    if (mounted) _show(data);
  }

  /// Shows [data] and hides it again once `endsAt` passes.
  void _show(ReplayData? data) {
    _endTimer?.cancel();
    final now = DateTime.now();
    final ended = data?.webinar.hasEnded(now) ?? true;
    final endsAt = data?.webinar.endsAt;
    if (!ended && endsAt != null) {
      _endTimer = Timer(endsAt.difference(now), () {
        if (!mounted) return;
        _releasePreview();
        setState(() => _data = null);
      });
    }
    final shown = ended || data!.webinar.id == _dismissedId ? null : data;
    setState(() => _data = shown);
    if (shown == null) {
      _releasePreview();
    } else {
      _loadPreview(shown.webinar);
    }
  }

  Future<void> _loadPreview(ReplayWebinar webinar) async {
    if (_playerOpen || _previewUrl == webinar.videoUrl) return;
    _releasePreview();
    // A YouTube recording gets a still: no video decoder needed on home.
    if (webinar.youtubeId != null || webinar.videoUrl.isEmpty) return;
    _previewUrl = webinar.videoUrl;

    // Download first, so home never streams the same video over and over.
    var file = await _cache.fileFor(webinar);
    if (file == null && webinar.checksum.isNotEmpty) {
      await _cache.download(webinar);
      file = await _cache.fileFor(webinar);
    }
    if (!mounted || _previewUrl != webinar.videoUrl) return;

    // Muted, and without stopping whatever the user is listening to.
    final options = VideoPlayerOptions(mixWithOthers: true);
    final c = file != null
        ? VideoPlayerController.file(file, videoPlayerOptions: options)
        : VideoPlayerController.networkUrl(
            Uri.parse(webinar.videoUrl),
            videoPlayerOptions: options,
          );
    try {
      await c.initialize();
      await c.setVolume(0);
      await c.setLooping(true);
    } catch (_) {
      await c.dispose();
      return; // the placeholder stays; tapping it still opens the player
    }
    if (!mounted || _previewUrl != webinar.videoUrl) {
      await c.dispose();
      return;
    }
    setState(() => _preview = c);
    _syncPlayback();
  }

  void _releasePreview() {
    _preview?.dispose();
    _preview = null;
    _previewUrl = null;
  }

  void _syncPlayback() {
    final c = _preview;
    if (c == null) return;
    _visible && _foreground ? c.play() : c.pause();
  }

  Future<void> _open(ReplayData data) async {
    context.read<AnalyticsService>().logEvent('webinar_badge_tap');
    // Only one video decoder at a time.
    _playerOpen = true;
    setState(_releasePreview);
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ReplayPlayerScreen(data: data)));
    _playerOpen = false;
    // Back on home: the replay may have been switched off meanwhile.
    if (mounted) _fetch();
  }

  void _dismiss(ReplayData data) {
    _dismissedId = data.webinar.id;
    _releasePreview();
    setState(() => _data = null);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final c = _preview;
    final label = AppLocalizations.of(context).translate('webinar_replay_pill');
    final thumbnail = data.webinar.previewImageUrl;

    return VisibilityDetector(
      key: const Key('webinar-replay-preview'),
      onVisibilityChanged: (info) {
        _visible = info.visibleFraction > 0.5;
        if (mounted) _syncPlayback();
      },
      child: RepaintBoundary(
        child: Material(
          color: Colors.black,
          elevation: 8,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: _width,
            height: _height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (c != null)
                  FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: c.value.size.width,
                      height: c.value.size.height,
                      child: VideoPlayer(c),
                    ),
                  )
                else if (thumbnail.isNotEmpty)
                  Image.network(
                    thumbnail,
                    fit: BoxFit.cover,
                    cacheWidth:
                        (_width * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                if (c == null)
                  const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 34,
                  ),
                InkWell(onTap: () => _open(data)),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC8151B),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      // An Icon, not "▶": Android draws that as an emoji.
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_arrow_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _dismiss(data),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.close, size: 12, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
