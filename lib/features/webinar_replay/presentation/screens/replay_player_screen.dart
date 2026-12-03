import 'dart:async';
import 'dart:math' as math;

import 'package:exim_lab/core/functions/api_call.dart';
import 'package:exim_lab/core/widgets/floating_help_button.dart';
import 'package:exim_lab/core/navigation/app_navigator.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/core/services/internal_link_router.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:exim_lab/features/webinar_replay/data/services/replay_service.dart';
import 'package:exim_lab/features/webinar_replay/data/services/replay_video_cache.dart';
import 'package:exim_lab/features/webinar_replay/presentation/widgets/replay_chat_panel.dart';
import 'package:exim_lab/features/welcome/presentation/screens/welcome_screen.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

/// Plays a recorded webinar on loop, with its chat replayed in sync.
class ReplayPlayerScreen extends StatefulWidget {
  final ReplayData data;

  const ReplayPlayerScreen({super.key, required this.data});

  @override
  State<ReplayPlayerScreen> createState() => _ReplayPlayerScreenState();
}

class _ReplayPlayerScreenState extends State<ReplayPlayerScreen>
    with WidgetsBindingObserver {
  final _cache = ReplayVideoCache();
  final _watched = Stopwatch();
  late final ChatTimeline _timeline = ChatTimeline(
    widget.data.comments,
    showAll: _webinar.durationSeconds > 0 && _webinar.durationSeconds < 60,
  );
  late final AnalyticsService _analytics = context.read<AnalyticsService>();
  late bool _commentsAllowed = widget.data.webinar.allowViewerComments;

  VideoPlayerController? _controller;

  /// Set instead of [_controller] when the recording is on YouTube.
  YoutubePlayerController? _yt;
  bool _youtubeFailed = false;
  bool _youtubeSeeked = false;
  bool _failed = false;

  /// What went wrong, shown small under the error so a tester can report it.
  String _failReason = '';
  final _reasons = <String>[];
  bool _ctaVisible = false;
  bool _playing = false;
  // Keeps the half-typed comment when the phone is rotated.
  final _chatKey = GlobalKey();
  bool _resumeOnForeground = false;
  Timer? _commentTimer;

  ReplayWebinar get _webinar => widget.data.webinar;

  bool get _hasVideo => _controller != null || _yt != null;

  /// A YouTube recording's length is typed in by the admin and may be wrong:
  /// trust the player's own once it knows it.
  int get _durationSeconds {
    final real = _yt?.metadata.duration.inSeconds ?? 0;
    return real > 0 ? real : _webinar.durationSeconds;
  }

  bool get _isPlaying =>
      _yt?.value.isPlaying ?? _controller?.value.isPlaying ?? false;

  double get _position =>
      ((_yt?.value.position ?? _controller?.value.position)?.inMilliseconds ??
          0) /
      1000;

  void _pauseVideo() {
    _yt?.pause();
    _controller?.pause();
  }

  @override
  void initState() {
    super.initState();
    _analytics; // resolve now: context is unusable in dispose()
    WidgetsBinding.instance.addObserver(this);
    // The app is portrait-locked; the player alone allows landscape.
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // The floating help button would sit on top of the chat. Deferred:
    // it can't be rebuilt while this screen is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FloatingHelpButton.visible.value = false;
    });
    _init();
    _refreshComments();
    _startCommentPolling();
  }

  void _startCommentPolling() {
    _commentTimer?.cancel();
    _commentTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshComments(),
    );
  }

  /// The data passed in may be old: comments approved since then only
  /// arrive with a new fetch.
  Future<void> _refreshComments() async {
    final latest = await ReplayService().current();
    if (!mounted || latest == null || latest.webinar.id != _webinar.id) return;
    if (_timeline.merge(latest.comments)) setState(() {});
  }

  @override
  void dispose() {
    _commentTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FloatingHelpButton.visible.value = true;
    });
    _watched.stop();
    if (_watched.elapsed.inSeconds > 0) {
      _analytics.logEvent(
        'webinar_play_seconds',
        parameters: {'seconds': _watched.elapsed.inSeconds},
      );
    }
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    _yt?.removeListener(_onYoutubeTick);
    _yt?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshComments();
      _startCommentPolling();
    } else if (state == AppLifecycleState.paused) {
      _commentTimer?.cancel();
    }
    if (!_hasVideo) return;
    if (state == AppLifecycleState.resumed) {
      if (_resumeOnForeground) {
        _yt?.play();
        _controller?.play();
      }
      _resumeOnForeground = false;
    } else if (_isPlaying) {
      _resumeOnForeground = true;
      _pauseVideo();
    }
  }

  /// YouTube plays on every phone that plays the rest of the app's videos; our
  /// own mp4 needs the phone's hardware decoder, which some old phones lack.
  void _initYoutube(String id) {
    final start = widget.data.startSecond(DateTime.now());
    final yt = YoutubePlayerController(
      initialVideoId: id,
      flags: YoutubePlayerFlags(
        autoPlay: true,
        loop: true,
        startAt: start,
        hideControls: _webinar.synced,
        disableDragSeek: _webinar.synced,
      ),
    )..addListener(_onYoutubeTick);
    setState(() => _yt = yt);
  }

  void _onYoutubeTick() {
    final yt = _yt;
    if (yt == null || !mounted) return;
    if (yt.value.hasError) {
      if (_youtubeFailed) return; // the error is announced more than once
      _youtubeFailed = true;
      _reasons.add('youtube: error ${yt.value.errorCode}');
      // Never dispose a controller from inside its own notification.
      yt.removeListener(_onYoutubeTick);
      setState(() => _yt = null);
      WidgetsBinding.instance.addPostFrameCallback((_) => yt.dispose());
      // Private, removed or embedding switched off: use our own copy.
      _webinar.videoUrl.isEmpty ? _giveUp() : _initFile();
      return;
    }
    // The embed buffers for a second or two, so the server's start point is
    // already behind: seek once when the player is ready.
    if (!_youtubeSeeked && yt.value.isReady && _webinar.synced) {
      _youtubeSeeked = true;
      yt.play(); // autoplay is not honoured everywhere
      final start = widget.data.startSecond(
        DateTime.now(),
        durationSeconds: _durationSeconds,
      );
      if (start > 0) yt.seekTo(Duration(seconds: start));
    }
    _onTick();
  }

  bool _youtubeIdle(YoutubePlayerController yt) =>
      yt.value.playerState != PlayerState.playing &&
      yt.value.playerState != PlayerState.buffering;

  Future<void> _init() async {
    final id = _webinar.youtubeId;
    if (id != null) {
      _initYoutube(id);
      return;
    }
    await _initFile();
  }

  void _giveUp() {
    final reason = _reasons.join(' | ');
    _analytics.logEvent(
      'webinar_video_error',
      parameters: {
        'reason': reason.length > 100 ? reason.substring(0, 100) : reason,
      },
    );
    setState(() {
      _failed = true;
      _failReason = reason.length > 400 ? reason.substring(0, 400) : reason;
    });
  }

  Future<void> _initFile() async {
    final local = await _cache.fileFor(_webinar);
    VideoPlayerController? c;
    if (local != null) {
      c = await _open(VideoPlayerController.file(local), 'saved copy');
      // Corrupt copy: drop it so it is downloaded again.
      if (c == null) await _cache.remove(_webinar);
    }
    if (c == null) {
      c = await _open(
        VideoPlayerController.networkUrl(Uri.parse(_webinar.videoUrl)),
        'stream',
      );
      if (c != null) {
        unawaited(_cache.download(_webinar));
      } else {
        // The phone's own player could not stream it: fetch it with the app's
        // downloader and play the saved copy instead.
        final file = await _cache.download(_webinar);
        if (file != null) {
          c = await _open(VideoPlayerController.file(file), 'download');
        } else {
          _reasons.add('download: ${_cache.lastError ?? 'failed'}');
        }
      }
    }
    if (!mounted) {
      await c?.dispose();
      return;
    }
    if (c == null) {
      _giveUp();
      return;
    }

    await c.setLooping(true);
    final start = widget.data.startSecond(DateTime.now());
    if (start > 0) await c.seekTo(Duration(seconds: start));
    if (!mounted) {
      await c.dispose();
      return;
    }
    c.addListener(_onTick);
    setState(() => _controller = c);
    await c.play();
  }

  Future<VideoPlayerController?> _open(
    VideoPlayerController c,
    String step,
  ) async {
    try {
      await c.initialize();
      return c;
    } catch (e) {
      _reasons.add('$step: ${_short(e)}');
      await c.dispose();
      return null;
    }
  }

  /// The useful part of a player error, without the plugin's wrapper text.
  static String _short(Object e) => e
      .toString()
      .replaceAll('PlatformException(VideoError, Video player had error ', '')
      .replaceAll('androidx.media3.exoplayer.', '')
      .replaceAll(', null, null)', '');

  void _retry() {
    _youtubeFailed = false;
    _youtubeSeeked = false;
    setState(() {
      _failed = false;
      _failReason = '';
    });
    _init();
  }

  void _onTick() {
    if (!_hasVideo || !mounted) return;
    _isPlaying ? _watched.start() : _watched.stop();

    final t = _position;
    final chatChanged = _timeline.update(t);
    final cta = _webinar.cta?.isVisibleAt(t) ?? false;
    final playing = _isPlaying;
    if (chatChanged || cta != _ctaVisible || playing != _playing) {
      setState(() {
        _ctaVisible = cta;
        _playing = playing;
      });
    }
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null) return;
    setState(() => c.value.isPlaying ? c.pause() : c.play());
  }

  Future<void> _openCta() async {
    final url = _webinar.cta!.url;
    _analytics.logEvent('webinar_cta_tap');
    if (InternalLinkRouter.isInternalLink(url)) {
      _pauseVideo();
      if (mounted) InternalLinkRouter.tryOpen(context, url);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Returns true when the comment was accepted (so the input can clear).
  Future<bool> _postComment(String text) async {
    try {
      final comment = await ReplayService().postComment(
        webinarId: _webinar.id,
        text: text,
        // A comment on the very last second would never be reached again
        // before the video loops.
        atSecond: _durationSeconds > 1
            ? math.min(_position.floor(), _durationSeconds - 1)
            : _position.floor(),
      );
      if (!mounted) return false;
      _analytics.logEvent('webinar_comment_post');
      setState(() => _timeline.addOwn(comment));
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      _handlePostError(e);
      return false;
    }
  }

  void _handlePostError(ApiException e) {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (e.statusCode == 401) {
      _pauseVideo();
      _askToLogInAgain();
    } else if (e.code == 'COMMENTS_DISABLED') {
      setState(() => _commentsAllowed = false);
    } else if (e.code == 'NOT_FOUND') {
      messenger.showSnackBar(
        SnackBar(content: Text(t.translate('webinar_removed'))),
      );
      Navigator.of(context).pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _askToLogInAgain() async {
    final t = AppLocalizations.of(context);
    final auth = context.read<AuthProvider>();
    final login = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(t.translate('webinar_session_expired')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.translate('webinar_log_in')),
          ),
        ],
      ),
    );
    if (login != true) return;
    await auth.logout();
    if (mounted) AppNavigator.clearAndGo(context, const WelcomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final loggedIn = context.select<AuthProvider, bool>((a) => a.user != null);

    // No room for the CTA while the keyboard is up.
    final typing = MediaQuery.of(context).viewInsets.bottom > 0;

    final chat = ReplayChatPanel(
      key: _chatKey,
      comments: _timeline.visible,
      canComment: _commentsAllowed && loggedIn && _hasVideo,
      showLoginHint: _commentsAllowed && !loggedIn,
      onSend: _postComment,
    );
    final cta = _ctaVisible && !typing && _webinar.cta != null
        ? _ctaButton()
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFF020C28),
      body: SafeArea(
        child: landscape
            ? Row(
                children: [
                  Expanded(flex: 3, child: Center(child: _video())),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        ?cta,
                        Expanded(child: chat),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  _header(),
                  _video(),
                  ?cta,
                  Expanded(child: chat),
                ],
              ),
      ),
    );
  }

  Widget _header() {
    final t = AppLocalizations.of(context);
    final recorded = _webinar.recordedAt;
    return Row(
      children: [
        const BackButton(color: Colors.white),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _webinar.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (recorded != null)
                  Text(
                    t.translate(
                      'webinar_recorded_on',
                      args: {
                        'date': DateFormat(
                          'd MMM yyyy',
                          t.locale.languageCode,
                        ).format(recorded),
                      },
                    ),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _video() {
    final c = _controller;
    final yt = _yt;
    return AspectRatio(
      aspectRatio: c?.value.aspectRatio ?? 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (yt != null)
              YoutubePlayer(
                controller: yt,
                aspectRatio: 16 / 9,
                showVideoProgressIndicator: !_webinar.synced,
                progressIndicatorColor: const Color(0xFFFFD000),
              )
            else if (c != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _togglePlay,
                child: VideoPlayer(c),
              )
            else if (_failed)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppLocalizations.of(
                          context,
                        ).translate('webinar_video_error'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (_failReason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          _failReason,
                          maxLines: 8,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                          ),
                        ),
                      ],
                      TextButton(
                        onPressed: _retry,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: Text(
                          AppLocalizations.of(
                            context,
                          ).translate('coupon_retry'),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_webinar.previewImageUrl.isNotEmpty)
              Image.network(
                _webinar.previewImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            if (c == null && yt == null && !_failed)
              const Center(child: CircularProgressIndicator()),
            // An old phone's WebView may refuse to autoplay; synced mode hides
            // the embed's own controls, so give a way to start.
            if (yt != null && yt.value.isReady && _youtubeIdle(yt))
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: yt.play,
                  child: const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white,
                      size: 72,
                    ),
                  ),
                ),
              ),
            if (c != null && !c.value.isPlaying)
              const IgnorePointer(
                child: Center(
                  child: Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 64,
                  ),
                ),
              ),
            // Synced mode keeps everyone at the same point: no scrubbing.
            if (c != null && !_webinar.synced)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  c,
                  allowScrubbing: true,
                  padding: const EdgeInsets.only(top: 12),
                ),
              ),
            Positioned(left: 10, top: 10, child: _replayPill()),
            if (MediaQuery.of(context).orientation == Orientation.landscape)
              const Positioned(
                right: 4,
                top: 4,
                child: CloseButton(color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }

  Widget _replayPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFC8151B),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '● ${AppLocalizations.of(context).translate('webinar_replay_pill')}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _ctaButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFFD000),
            foregroundColor: const Color(0xFF020C28),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onPressed: _openCta,
          child: Text(
            _webinar.cta!.label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}
