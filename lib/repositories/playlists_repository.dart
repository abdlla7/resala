import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/playlist_model.dart';

abstract interface class PlaylistsRepository {
  Future<List<PlaylistModel>> getPlaylistsByGrade(String grade);

  Future<List<PlaylistModel>> getAllPlaylists();
}

class LocalPlaylistsRepository implements PlaylistsRepository {
  LocalPlaylistsRepository({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  static const _assetPath = 'assets/data/playlists.json';

  final AssetBundle _assetBundle;
  Future<List<PlaylistModel>>? _cache;

  Future<List<PlaylistModel>> _load() => _cache ??= _loadAsset();

  Future<List<PlaylistModel>> _loadAsset() async {
    try {
      final jsonString = await _assetBundle.loadString(_assetPath);
      final topList = jsonDecode(jsonString) as List<dynamic>;
      final wrapper = topList.first as Map<String, dynamic>;
      final rawPlaylists = wrapper['playlists'] as List<dynamic>;
      return List.unmodifiable(
        rawPlaylists.map(
          (value) => PlaylistModel.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      _cache = null;
      rethrow;
    }
  }

  @override
  Future<List<PlaylistModel>> getPlaylistsByGrade(String grade) async {
    final playlists = await _load();
    return playlists
        .where((playlist) => playlist.grade == grade)
        .toList(growable: false);
  }

  @override
  Future<List<PlaylistModel>> getAllPlaylists() => _load();
}
