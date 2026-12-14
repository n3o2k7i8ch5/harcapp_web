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

  static Future<List<PublishedSong>> _load() async => [
    for(final raw in await loadPublishedSongs())
      if(raw.isOfficial) PublishedSong(raw),
  ];

}
