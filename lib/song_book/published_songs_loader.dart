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
  // Porcjami, jak [readPublishedSongs] — treść i pola do szukania ~3 tys.
  // piosenek naraz zamroziłyby stronę.
  static Future<List<PublishedSong>> _load() async {
    final List<PublishedSong> songs = [];
    final Stopwatch sw = Stopwatch()..start();
    // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
    // klamer z `await` w środku po pierwszym obrocie.
    for(final (:map, :raw) in await loadPublishedSongs()){
      if(raw.isOfficial){
        final PublishedSong? song = _songOf(raw.id, map);
        if(song != null) songs.add(song);
      }
      if(sw.elapsed >= loadSlice){
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
    return songs;
  }

  static PublishedSong? _songOf(String id, Map map){
    try {
      return PublishedSong.fromSongMap(id, map);
    } on Object catch(e, s){
      debugPrint('Pominięto piosenkę $id: $e\n$s');
      return null;
    }
  }

}
