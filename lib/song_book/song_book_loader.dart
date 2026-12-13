import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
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

  /// Piosenki z [webSongRepository]; co kilkanaście milisekund oddajemy
  /// wątek, żeby strona nie zamarzła.
  static Future<List<SongBookSong>> _load({Duration slice = const Duration(milliseconds: 12)}) async {
    final SongRepository repository = await openWebSongRepository();

    final List<SongBookSong> songs = [];
    final Stopwatch sw = Stopwatch()..start();
    for(final SongSummary summary in repository.summaries(SongPool.official)){
      final SongRaw? raw = await songRawOf(repository, summary.id);
      if(raw != null) songs.add(SongBookSong(raw));
      if(sw.elapsed >= slice){
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
    return songs;
  }

}
