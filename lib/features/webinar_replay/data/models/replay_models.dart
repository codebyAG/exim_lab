// Models and playback rules for GET /webinar-replay/current.

String _str(dynamic v) => v == null ? '' : '$v';
int _int(dynamic v) => v is num ? v.toInt() : int.tryParse(_str(v)) ?? 0;
DateTime? _date(dynamic v) => DateTime.tryParse(_str(v))?.toLocal();

class ReplayCta {
  final String label;
  final String url;
  final int atSecond;

  const ReplayCta({
    required this.label,
    required this.url,
    required this.atSecond,
  });

  bool isVisibleAt(double seconds) => seconds >= atSecond;
}

class ReplayComment {
  final String id;
  final int atSecond;
  final String authorName;
  final String text;

  /// `original_session` or `viewer`.
  final String source;

  /// The poster's own comment, still waiting for moderation.
  final bool pending;

  const ReplayComment({
    required this.id,
    required this.atSecond,
    required this.authorName,
    required this.text,
    required this.source,
    this.pending = false,
  });

  bool get fromOriginalSession => source == 'original_session';

  factory ReplayComment.fromJson(Map json) => ReplayComment(
    id: _str(json['id']),
    atSecond: _int(json['atSecond']),
    authorName: _str(json['authorName']),
    text: _str(json['text']),
    source: _str(json['source']),
    pending: json['status'] == 'pending',
  );
}

class ReplayWebinar {
  final String id;
  final String title;
  final String badgeText;
  final DateTime? recordedAt;
  final String videoUrl;

  /// Set when `video.source` is "youtube": the recording plays there, the way
  /// every other video in the app does. Some phones cannot decode our own mp4.
  /// Such a recording is never cached, and its duration is typed in by the
  /// admin, so it may be wrong.
  final String? youtubeId;
  final String thumbnailUrl;
  final String checksum;
  final int durationSeconds;
  final bool synced;
  final ReplayCta? cta;
  final bool allowViewerComments;
  final DateTime? endsAt;

  const ReplayWebinar({
    required this.id,
    required this.title,
    required this.badgeText,
    required this.recordedAt,
    required this.videoUrl,
    this.youtubeId,
    required this.thumbnailUrl,
    required this.checksum,
    required this.durationSeconds,
    required this.synced,
    required this.cta,
    required this.allowViewerComments,
    required this.endsAt,
  });

  bool hasEnded(DateTime now) => endsAt != null && !now.isBefore(endsAt!);

  /// A still for the home preview and the player before it starts.
  String get previewImageUrl => thumbnailUrl.isNotEmpty
      ? thumbnailUrl
      : youtubeId != null
      ? 'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg'
      : '';


  /// The admin text shown after the "WEBINAR REPLAY" label. Text claiming the
  /// session is live is dropped: this is a recording.
  String get safeBadgeText {
    final claimsLive = RegExp(
      r'\blive\b|लाइव',
      caseSensitive: false,
    ).hasMatch(badgeText);
    return claimsLive ? '' : badgeText.trim();
  }

  /// Null when there is nothing playable.
  static ReplayWebinar? tryParse(dynamic json) {
    if (json is! Map) return null;
    final video = json['video'] is Map ? json['video'] as Map : const {};
    final id = _str(json['id']);
    final url = _str(video['url']);
    // The server parses the link: `youtubeId` is used as it comes.
    final ytId = _str(video['youtubeId']).trim();
    final youtubeId = _str(video['source']) == 'youtube' && ytId.isNotEmpty
        ? ytId
        : null;
    if (id.isEmpty || (url.isEmpty && youtubeId == null)) return null;

    final playback = json['playback'] is Map ? json['playback'] as Map : {};
    final cta = json['cta'] is Map ? json['cta'] as Map : null;

    return ReplayWebinar(
      id: id,
      title: _str(json['title']),
      badgeText: _str(json['badgeText']),
      recordedAt: _date(json['recordedAt']),
      videoUrl: url,
      youtubeId: youtubeId,
      thumbnailUrl: _str(video['thumbnailUrl']),
      checksum: _str(video['checksum']),
      durationSeconds: _int(video['durationSeconds']),
      synced: playback['mode'] == 'synced',
      cta: cta == null || _str(cta['label']).isEmpty || _str(cta['url']).isEmpty
          ? null
          : ReplayCta(
              label: _str(cta['label']),
              url: _str(cta['url']),
              atSecond: _int(cta['atSecond']),
            ),
      allowViewerComments: json['allowViewerComments'] != false,
      endsAt: _date(json['endsAt']),
    );
  }
}

class ReplayData {
  final ReplayWebinar webinar;
  final List<ReplayComment> comments;
  final int startAtSecond;

  /// Device time of the fetch, to account for a late "play" in synced mode.
  final DateTime fetchedAt;

  const ReplayData({
    required this.webinar,
    required this.comments,
    required this.startAtSecond,
    required this.fetchedAt,
  });

  /// Null means "nothing to show": hide the badge.
  static ReplayData? fromResponse(dynamic json, {DateTime? now}) {
    final data = json is Map ? json['data'] : null;
    if (data is! Map) return null;
    final webinar = ReplayWebinar.tryParse(data['webinar']);
    if (webinar == null) return null;
    final raw = data['comments'] is List ? data['comments'] as List : const [];
    return ReplayData(
      webinar: webinar,
      comments: raw.whereType<Map>().map(ReplayComment.fromJson).toList()
        ..sort((a, b) => a.atSecond.compareTo(b.atSecond)),
      startAtSecond: _int(data['startAtSecond']),
      fetchedAt: now ?? DateTime.now(),
    );
  }

  /// Where playback should begin.
  ///
  /// [durationSeconds] is the player's own length when it knows it; the
  /// admin-typed one can be wrong for a YouTube recording.
  int startSecond(DateTime now, {int? durationSeconds}) {
    if (!webinar.synced) return 0;
    final duration = durationSeconds ?? webinar.durationSeconds;
    final start = startAtSecond + now.difference(fetchedAt).inSeconds;
    return duration > 0 ? start % duration : startAtSecond;
  }
}

/// Reveals comments as the video reaches their timestamp.
class ChatTimeline {
  static const maxVisible = 100;
  static const maxOnJoin = 30;

  /// Backward movement larger than this is a loop or a rewind, not jitter.
  static const _rewindTolerance = 1.0;

  final List<ReplayComment> _all;
  final List<ReplayComment> visible = [];
  int _next = 0;
  double _position = 0;
  bool _started = false;

  /// Show every comment all the time instead of following the video. On a
  /// very short loop a comment would otherwise flash by and be cleared.
  final bool showAll;

  /// [comments] must be sorted by `atSecond`.
  ChatTimeline(List<ReplayComment> comments, {this.showAll = false})
    : _all = List.of(comments) {
    if (showAll) update(double.infinity);
  }

  /// Returns true when [visible] changed.
  bool update(double seconds) {
    if (showAll) seconds = double.infinity;
    var changed = false;
    if (seconds < _position - _rewindTolerance) {
      changed = visible.isNotEmpty;
      visible.clear();
      _next = 0;
    }
    _position = seconds;

    while (_next < _all.length && _all[_next].atSecond <= seconds) {
      visible.add(_all[_next++]);
      changed = true;
    }

    // Joining part-way through shows only the recent "chat so far".
    final limit = _started ? maxVisible : maxOnJoin;
    _started = true;
    if (visible.length > limit) {
      visible.removeRange(0, visible.length - limit);
    }
    return changed;
  }

  /// Adds a comment while playing (the viewer's own, or a newly approved one).
  void addOwn(ReplayComment comment) {
    var i = _all.indexWhere((c) => c.atSecond > comment.atSecond);
    if (i == -1) i = _all.length;
    _all.insert(i, comment);
    // Already passed: show it now, in time order.
    if (i < _next || comment.atSecond <= _position) {
      _next++;
      var v = visible.indexWhere((c) => c.atSecond > comment.atSecond);
      if (v == -1) v = visible.length;
      visible.insert(v, comment);
    }
  }

  /// Takes a fresh server list: adds unseen comments and replaces ones that
  /// changed (a pending comment that is now approved). Returns true if the
  /// timeline changed.
  bool merge(List<ReplayComment> latest) {
    var changed = false;
    for (final comment in latest) {
      if (comment.id.isEmpty) continue;
      final i = _all.indexWhere((c) => c.id == comment.id);
      if (i == -1) {
        addOwn(comment);
        changed = true;
      } else if (_all[i].pending && !comment.pending) {
        final v = visible.indexWhere((c) => c.id == comment.id);
        if (v != -1) visible[v] = comment;
        _all[i] = comment;
        changed = true;
      }
    }
    return changed;
  }
}
