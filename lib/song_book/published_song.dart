import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/comm_widgets/chord_shifter.dart';
import 'package:harcapp_core/song_book/parse_song.dart';
import 'package:harcapp_core/song_book/song_rate.dart';
import 'package:harcapp_core/song_book/song_reading.dart';
import 'package:harcapp_core/song_book/song_search.dart';

String _shaPrefChordShift(String songId) => 'SHA_PREF_SONG_BOOK_CHORD_SHIFT_$songId';

/// Piosenka śpiewnika na stronie: tylko do czytania, za to z transpozycją
/// chwytów, zapamiętywaną w przeglądarce osobno dla każdej piosenki.
///
/// Strona trzyma cały śpiewnik u siebie, więc nagłówek, treść i pola do
/// szukania liczone są raz, przy wczytaniu.
class PublishedSong implements SongReaderState{

  final SongHeader header;
  final SongContent content;
  final SongSearchFields searchFields;

  PublishedSong(this.header, this.content, this.searchFields);

  /// Piosenka z mapy (jak w `.hrcpsng`). Rzuca, gdy to nie piosenka.
  factory PublishedSong.fromSongMap(String id, Map map){
    final (:header, :content) = parseSong(id, SongPool.ofId(id), map);
    return PublishedSong(header, content, SongSearchFields.of(header, content));
  }

  String get id => header.id;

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
