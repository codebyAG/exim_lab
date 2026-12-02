import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _response({
  String mode = 'loop',
  String badgeText = '',
  List<Map<String, dynamic>> comments = const [],
}) => {
  'success': true,
  'data': {
    'webinar': {
      'id': 'w1',
      'title': 'Title',
      'badgeText': badgeText,
      'video': {'url': 'https://x/v.mp4', 'durationSeconds': 100},
      'playback': {'mode': mode},
      'cta': {'label': 'Book', 'url': 'https://x', 'atSecond': 50},
    },
    'comments': comments,
    'startAtSecond': mode == 'synced' ? 90 : 0,
  },
};

ReplayComment _comment(int at) => ReplayComment(
  id: '$at',
  atSecond: at,
  authorName: 'A',
  text: 't',
  source: 'viewer',
);

void main() {
  mergeTests();
  final fetched = DateTime(2026, 11, 30, 10);

  test('no webinar means nothing to show', () {
    expect(
      ReplayData.fromResponse({
        'data': {'webinar': null, 'comments': []},
      }),
      isNull,
    );
  });

  test('comments are sorted and the CTA appears at its second', () {
    final data = ReplayData.fromResponse(
      _response(
        comments: [
          {'atSecond': 20},
          {'atSecond': 5},
        ],
      ),
    )!;
    expect(data.comments.map((c) => c.atSecond), [5, 20]);
    expect(data.webinar.cta!.isVisibleAt(49), isFalse);
    expect(data.webinar.cta!.isVisibleAt(50), isTrue);
  });

  test('loop starts at 0; synced adds elapsed time and wraps', () {
    final later = fetched.add(const Duration(seconds: 15));
    expect(
      ReplayData.fromResponse(_response(), now: fetched)!.startSecond(later),
      0,
    );
    expect(
      ReplayData.fromResponse(
        _response(mode: 'synced'),
        now: fetched,
      )!.startSecond(later),
      5,
    );
  });

  test('badge text claiming the session is live is not shown', () {
    String badge(String text) => ReplayData.fromResponse(
      _response(badgeText: text),
    )!.webinar.safeBadgeText;

    expect(badge('We are live'), '');
    expect(badge('LIVE now'), '');
    expect(badge('Watch the recording'), 'Watch the recording');
    expect(badge('Delivery tips'), 'Delivery tips');
  });

  group('youtube recording', () {
    const id = 'jNQXAC9IpQ0';

    ReplayData? parse(Map<String, dynamic> video, {String mode = 'loop'}) =>
        ReplayData.fromResponse({
          'data': {
            'webinar': {
              'id': 'w1',
              'title': 'T',
              'video': video,
              'playback': {'mode': mode},
            },
            'comments': [],
            'startAtSecond': 100,
          },
        });

    test('source "youtube" plays the youtube id, with no file at all', () {
      final data = parse({
        'source': 'youtube',
        'url': null,
        'youtubeId': id,
        'embedUrl': 'https://www.youtube.com/embed/$id',
        'thumbnailUrl': 'https://img.youtube.com/vi/$id/hqdefault.jpg',
        'checksum': null,
        'fileSizeBytes': null,
        'durationSeconds': 2710,
      });
      expect(data?.webinar.youtubeId, id);
      expect(data?.webinar.videoUrl, isEmpty);
      expect(data?.webinar.checksum, isEmpty);
      expect(
        data?.webinar.previewImageUrl,
        'https://img.youtube.com/vi/$id/hqdefault.jpg',
      );
    });

    test('a missing thumbnail falls back to the youtube still', () {
      final data = parse({'source': 'youtube', 'youtubeId': id});
      expect(
        data?.webinar.previewImageUrl,
        'https://img.youtube.com/vi/$id/hqdefault.jpg',
      );
    });

    test('source "upload" ignores any youtube id and plays the file', () {
      final data = parse({
        'source': 'upload',
        'url': 'https://x/v.mp4',
        'youtubeId': id,
      });
      expect(data?.webinar.youtubeId, isNull);
      expect(data?.webinar.videoUrl, 'https://x/v.mp4');
    });

    test('an old response without "source" still plays the file', () {
      final data = parse({'url': 'https://x/v.mp4'});
      expect(data?.webinar.youtubeId, isNull);
      expect(data?.webinar.videoUrl, 'https://x/v.mp4');
    });

    test('youtube with an empty id and no file is nothing to show', () {
      expect(parse({'source': 'youtube', 'youtubeId': ''}), isNull);
      expect(parse({'source': 'youtube', 'youtubeId': null}), isNull);
    });

    test('a wrong typed duration can be replaced by the real one', () {
      final data = parse({
        'source': 'youtube',
        'youtubeId': id,
        'durationSeconds': 0,
      }, mode: 'synced')!;
      final now = data.fetchedAt;
      // Typed duration 0: the server's start point is used as is.
      expect(data.startSecond(now), 100);
      // The player knows it is 60 s long: 100 s in wraps to 40 s.
      expect(data.startSecond(now, durationSeconds: 60), 40);
    });
  });

  group('chat timeline', () {
    test('reveals in order and restarts when the video loops', () {
      final chat = ChatTimeline([_comment(1), _comment(10)]);
      chat.update(0);
      expect(chat.visible, isEmpty);
      chat.update(2);
      expect(chat.visible.length, 1);
      chat.update(12);
      expect(chat.visible.length, 2);
      chat.update(0);
      expect(chat.visible, isEmpty);
    });

    test('joining late shows only the recent comments', () {
      final chat = ChatTimeline([for (var i = 0; i < 60; i++) _comment(i)]);
      chat.update(59);
      expect(chat.visible.length, ChatTimeline.maxOnJoin);
      expect(chat.visible.last.atSecond, 59);
    });

    test('own comment appears once, even after a loop', () {
      final chat = ChatTimeline([_comment(1), _comment(30)]);
      chat.update(5);
      chat.addOwn(_comment(5));
      expect(chat.visible.map((c) => c.atSecond), [1, 5]);
      chat.update(5.5);
      expect(chat.visible.length, 2);
      chat.update(0);
      chat.update(40);
      expect(chat.visible.map((c) => c.atSecond), [1, 5, 30]);
    });
  });
}

// Comments approved after the player opened.
void mergeTests() {
  test('a short video keeps every comment on screen, also after a loop', () {
    final chat = ChatTimeline([_comment(11)], showAll: true);
    expect(chat.visible.length, 1);
    chat.update(0);
    chat.merge([_comment(3)]);
    expect(chat.visible.map((c) => c.atSecond), [3, 11]);
  });

  test('newly approved comments appear, in time order, without duplicates', () {
    final chat = ChatTimeline([_comment(1), _comment(10)]);
    chat.update(12);
    expect(chat.merge([_comment(1), _comment(5), _comment(10)]), isTrue);
    expect(chat.visible.map((c) => c.atSecond), [1, 5, 10]);
    expect(chat.merge([_comment(5)]), isFalse);
  });

  test('a comment ahead of the playhead waits for its second', () {
    final chat = ChatTimeline([_comment(1)]);
    chat.update(2);
    chat.merge([_comment(8)]);
    expect(chat.visible.map((c) => c.atSecond), [1]);
    chat.update(9);
    expect(chat.visible.map((c) => c.atSecond), [1, 8]);
  });
}
