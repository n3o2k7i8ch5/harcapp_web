import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_core/song_book/song_search.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

import 'published_song.dart';

/// Oficjalne piosenki śpiewnika apki, w kolejności z pliku. Wczytywane raz,
/// przy pierwszym wejściu do śpiewnika — nie przy starcie strony.
class PublishedSongsLoader{

  PublishedSongsLoader._();

  static List<PublishedSong>? loaded;
  static Future<List<PublishedSong>>? _loading;

  // Z map piosenek, nie z [SongRaw] — piosenka ma wyglądać jak w apce, bez
  // poprawek, które edytor nanosi przy zapisie.
  static Future<List<PublishedSong>> load() => _loading ??= () async {
    final List<PublishedSong> songs = await readPublishedSongs(
      await publishedSongRepository(),
      const [SongPool.official],
      PublishedSong.fromSongMap,
    );
    return loaded = songs;
  }();

  /// Oficjalne piosenki pasujące do [phrase] — szuka baza śpiewnika, jak
  /// w apce ([SongRepository.search]).
  static Future<Map<String, SongSearchMatch>> search(String phrase) async =>
      (await publishedSongRepository()).search(phrase, pools: const {SongPool.official});

}
