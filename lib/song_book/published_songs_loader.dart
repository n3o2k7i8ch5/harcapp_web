import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_core/song_book/song_search.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

import 'web_song_view.dart';

/// Oficjalne piosenki śpiewnika apki, w kolejności z pliku. Wczytywane raz,
/// przy pierwszym wejściu do śpiewnika — nie przy starcie strony.
class PublishedSongsLoader{

  PublishedSongsLoader._();

  static List<WebSongView>? loaded;
  static Future<List<WebSongView>>? _loading;

  // Z piosenek śpiewnika, nie z [SongRaw] — piosenka ma wyglądać jak
  // w apce, bez poprawek, które edytor nanosi przy zapisie.
  static Future<List<WebSongView>> load() => _loading ??= () async {
    final List<WebSongView> songs = await readPublishedSongs(
      await publishedSongBook(),
      const [SongPool.official],
      WebSongView.new,
    );
    return loaded = songs;
  }();

  /// Oficjalne piosenki pasujące do [phrase] — szuka baza śpiewnika, jak
  /// w apce (`SongBook.search`).
  static Future<Map<String, SongSearchMatch>> search(String phrase) async =>
      (await publishedSongBook()).search(phrase, pools: const {SongPool.official});

}
