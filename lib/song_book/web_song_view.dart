import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/comm_widgets/chord_shifter.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_reading.dart';

String _shaPrefChordShift(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

/// Piosenka śpiewnika na stronie: tylko do czytania, za to z transpozycją
/// chwytów, zapamiętywaną w przeglądarce osobno dla każdej piosenki.
///
/// Strona trzyma cały śpiewnik u siebie, więc piosenka wczytywana jest raz.
/// Szuka baza śpiewnika (`PublishedSongsLoader.search`).
class WebSongView implements SongReaderState{

  final Song song;

  WebSongView(this.song);

  SongHeader get header => song.header;
  SongContent get content => song.content;
  String get id => song.id;

  /// Fragment adresu: id bez przedrostka oficjalnej piosenki.
  String get slug => SongPool.official.withoutIdPrefix(id);

  /// Piosenka do pokazania; transpozycję czyta na bieżąco z tej piosenki.
  late final SongReading reading = SongReading(header, content, this);

  @override
  SongRate? get rate => null;

  @override
  int get chordShift => ShaPref.getInt(_shaPrefChordShift(id), 0);
  set chordShift(int value){
    value %= 12;
    if(value == 0) ShaPref.remove(_shaPrefChordShift(id));
    else ShaPref.setInt(_shaPrefChordShift(id), value);
  }

  void shiftChordsUp() => chordShift = ChordShifter.shiftToneUp(chordShift);
  void shiftChordsDown() => chordShift = ChordShifter.shiftToneDown(chordShift);

}
