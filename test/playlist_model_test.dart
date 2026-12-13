import 'package:flutter_test/flutter_test.dart';
import 'package:resala/models/playlist_model.dart';

void main() {
  group('VideoModel', () {
    test('extracts IDs from supported YouTube URLs', () {
      const urls = [
        'https://www.youtube.com/watch?v=snhN7rRVBk0',
        'https://youtu.be/snhN7rRVBk0',
        'https://www.youtube.com/embed/snhN7rRVBk0',
        'https://www.youtube.com/shorts/snhN7rRVBk0',
        'https://www.youtube.com/live/snhN7rRVBk0',
      ];

      for (final url in urls) {
        final video = VideoModel(title: '', url: url, durationSeconds: 0);
        expect(video.videoId, 'snhN7rRVBk0', reason: url);
      }
    });

    test('rejects invalid hosts and identifiers', () {
      const urls = [
        'https://example.com/watch?v=snhN7rRVBk0',
        'https://www.youtube.com/watch?v=short',
        'not a URL',
      ];

      for (final url in urls) {
        final video = VideoModel(title: '', url: url, durationSeconds: 0);
        expect(video.videoId, isEmpty, reason: url);
      }
    });

    test('formats short and long durations', () {
      const short = VideoModel(title: '', url: '', durationSeconds: 65);
      const long = VideoModel(title: '', url: '', durationSeconds: 3661);
      expect(short.formattedDuration, '01:05');
      expect(long.formattedDuration, '1:01:01');
    });
  });

  test('normalizes legacy grade keys and compares video content', () {
    final first = PlaylistModel.fromJson({
      'playlist_title': 'Algebra',
      'playlist_url': '',
      'videos_count': 1,
      'grade': '2st_sec',
      'videos': [
        {'title': 'One', 'url': '', 'duration': 10},
      ],
    });
    final second = PlaylistModel.fromJson({
      'playlist_title': 'Algebra',
      'playlist_url': '',
      'videos_count': 1,
      'grade': '2nd_secondary',
      'videos': [
        {'title': 'Two', 'url': '', 'duration': 20},
      ],
    });

    expect(first.grade, '2nd_secondary');
    expect(first, isNot(second));
  });
}
