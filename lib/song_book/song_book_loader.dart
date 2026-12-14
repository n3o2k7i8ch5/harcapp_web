import 'package:harcapp_web/songs/utils/song_loader.dart';

import 'song_book_song.dart';

/// Oficjalne piosenki śpiewnika apki, w kolejności z pliku. Wczytywane raz,
/// przy pierwszym wejściu do śpiewnika — nie przy starcie strony.
class SongBookLoader{

  SongBookLoader._();

  static List<SongBookSong>? loaded;
  static Future<List<SongBookSong>>? _loading;

  static Future<List<SongBookSong>> load() =>
      _loading ??= _load().then((songs) => loaded = songs);

  static Future<List<SongBookSong>> _load() async => [
    for(final raw in await loadPublishedSongs())
      if(raw.isOfficial) SongBookSong(raw),
  ];

}
