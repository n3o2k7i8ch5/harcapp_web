import 'package:flutter/foundation.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

import 'published_song.dart';

/// Oficjalne piosenki śpiewnika apki, w kolejności z pliku. Wczytywane raz,
/// przy pierwszym wejściu do śpiewnika — nie przy starcie strony.
class PublishedSongsLoader{

  PublishedSongsLoader._();

  static List<PublishedSong>? loaded;
  static Future<List<PublishedSong>>? _loading;

  static Future<List<PublishedSong>> load() =>
      _loading ??= _load().then((songs) => loaded = songs);

  // Z map piosenek, nie z [SongRaw] — piosenka ma wyglądać jak w apce, bez
  // poprawek, które edytor nanosi przy zapisie.
  static Future<List<PublishedSong>> _load() async => [
    for(final (:map, :raw) in await loadPublishedSongs())
      if(raw.isOfficial)
        if(_songOf(raw.id, map) case final PublishedSong song) song,
  ];

  static PublishedSong? _songOf(String id, Map map){
    try {
      return PublishedSong.fromSongMap(id, map);
    } on Object catch(e, s){
      debugPrint('Pominięto piosenkę $id: $e\n$s');
      return null;
    }
  }

}
