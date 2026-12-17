import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_header.dart';

const String pathSongBook = '/song_book';
const String pathSongBookItem = '/song_book/:song';

/// Adres piosenki w śpiewniku: id bez przedrostka oficjalnej piosenki.
String songBookPathOf(SongHeader song) =>
    '$pathSongBook/${Uri.encodeComponent(SongPool.official.withoutIdPrefix(song.id))}';

/// Oficjalna piosenka spod fragmentu adresu [slug] ([songBookPathOf]); pełne
/// id też działa. `null`, gdy takiej w spisie nie ma — także dla piosenki
/// ukrytej, choćby podać jej pełne id.
SongHeader? songBookSongOf(SongBook book, String slug){
  final SongHeader? song = book.header('${SongPool.official.idPrefix}$slug') ?? book.header(slug);
  return song?.pool == SongPool.official? song: null;
}
