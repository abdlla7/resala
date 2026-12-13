import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resala/repositories/playlists_repository.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this.payload);

  final String payload;
  int loadCount = 0;
  int failuresRemaining = 0;
  Duration delay = Duration.zero;

  @override
  Future<ByteData> load(String key) => throw UnimplementedError();

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    loadCount++;
    if (delay > Duration.zero) await Future.delayed(delay);
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw StateError('Asset unavailable');
    }
    return payload;
  }
}

const _payload = '''
[
  {
    "playlists": [
      {
        "playlist_title": "Prep",
        "playlist_url": "",
        "videos_count": 0,
        "grade": "3rd_prep",
        "videos": []
      },
      {
        "playlist_title": "Secondary",
        "playlist_url": "",
        "videos_count": 0,
        "grade": "1st_sec",
        "videos": []
      }
    ]
  }
]
''';

void main() {
  test('concurrent loads share one asset read', () async {
    final bundle = _FakeAssetBundle(_payload)
      ..delay = const Duration(milliseconds: 10);
    final repository = LocalPlaylistsRepository(assetBundle: bundle);

    final results = await Future.wait([
      repository.getAllPlaylists(),
      repository.getAllPlaylists(),
    ]);

    expect(bundle.loadCount, 1);
    expect(results[0], hasLength(2));
    expect(identical(results[0], results[1]), isTrue);
  });

  test('filters by normalized grade', () async {
    final repository = LocalPlaylistsRepository(
      assetBundle: _FakeAssetBundle(_payload),
    );

    final playlists = await repository.getPlaylistsByGrade('1st_secondary');

    expect(playlists, hasLength(1));
    expect(playlists.single.playlistTitle, 'Secondary');
  });

  test('failed asset reads can be retried', () async {
    final bundle = _FakeAssetBundle(_payload)..failuresRemaining = 1;
    final repository = LocalPlaylistsRepository(assetBundle: bundle);

    await expectLater(repository.getAllPlaylists(), throwsStateError);
    expect(await repository.getAllPlaylists(), hasLength(2));
    expect(bundle.loadCount, 2);
  });
}
