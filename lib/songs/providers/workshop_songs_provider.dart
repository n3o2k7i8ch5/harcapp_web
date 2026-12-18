import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/hrcpsng_file.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/songs/workshop_song_store.dart';
import 'package:provider/provider.dart';

/// Piosenki z pliku `.hrcpsng` do okna importu: ukryte, potem oficjalne,
/// z położeniem przełącznika oficjalna/niejawna ([hiddenMap]) i zdublowanymi
/// id — te wczytują się jako osobne piosenki, ale blokują zapis.
typedef WorkshopSongFile = ({List<SongDraft> songs, Map<SongDraft, bool> hiddenMap, List<String> duplicateIds});

/// [WorkshopSongFile] z bajtów pliku: zip albo stary JSON
/// ([HrcpsngFile.decodeDrafts]). Rzuca [HrcpsngImportError].
WorkshopSongFile readWorkshopSongFile(List<int> bytes){
  final HrcpsngSongs<SongDraft> file = HrcpsngFile.decodeDrafts(bytes);
  return (
    songs: [...file.hidden, ...file.official],
    hiddenMap: {
      for(SongDraft song in file.hidden) song: true,
      for(SongDraft song in file.official) song: false,
    },
    duplicateIds: file.duplicateIds,
  );
}

/// Wszystko, co czyta `SongSimilarityProfile` — po tym poznajemy, że piosenka
/// zmieniła się naprawdę, a nie tylko ktoś coś powiadomił.
String songContentSignature(SongDraft s) => [
  s.id, s.title, s.hidTitles.join('\x00'), s.origins.map((o) => o.text).join('\x00'),
  s.authors.join('\x00'), s.composers.join('\x00'), s.performers.join('\x00'),
  s.releaseDate?.toIso8601String() ?? '', s.youtubeVideoId ?? '',
  s.tags.join('\x00'), s.chords, s.text,
].join('\x01');

/// Warsztat — i **jedyne źródło wiadomości o tym, że coś się w nim
/// zmieniło**. Każda zmiana składu i każda zmiana treści piosenki podbija
/// [revision]; zmiana treści dodatkowo [revisionOf] tej jednej piosenki.
/// Kto liczy coś z warsztatu (indeks podobnych), porównuje numery zamiast
/// czytać teksty — i przelicza tylko piosenki, które się zmieniły.
///
/// Zmiany treści przychodzą dwiema drogami:
/// * z edytora — [followEditor] patrzy na [CurrentItemProvider], przez który
///   idzie każda edycja w edytorze;
/// * spoza edytora (id, kod piosenki, oficjalna/niejawna) — przez [set]
///   albo [edited].
///
/// Z magazynem ([WorkshopSongStore]) warsztat przetrwa odświeżenie strony:
/// każda piosenka ma swój rekord pod kluczem z [keyOf], a każda zmiana
/// zapisuje tylko te piosenki, których dotyczy — edycja treści po chwili
/// ciszy, reszta od razu.
class WorkshopSongsProvider extends ChangeNotifier{

  static WorkshopSongsProvider of(BuildContext context) => Provider.of<WorkshopSongsProvider>(context, listen: false);

  List<SongDraft> _songs;
  Map<SongDraft, bool> _hiddenMap;

  int _revision = 0;
  final Expando<int> _songRevisions = Expando();

  /// Rośnie przy każdej zmianie warsztatu: składu albo treści którejś piosenki.
  int get revision => _revision;

  /// Rośnie przy każdej zmianie treści tej jednej piosenki.
  int revisionOf(SongDraft song) => _songRevisions[song] ?? 0;

  int get length => _songs.length;

  List<SongDraft> get songs => _songs;

  /// Warsztat z [songs], bez zapisu w przeglądarce (np. w testach).
  /// Przynależność z przedrostka id.
  WorkshopSongsProvider(List<SongDraft> songs): this._(
    songs,
    hiddenMap: {for (SongDraft song in songs) song: song.isHidden},
    keys: const {},
    saver: null,
  );

  /// Warsztat taki, jaki został w przeglądarce ([WorkshopSongStore.loadAll]),
  /// dalej w niej zapisywany.
  WorkshopSongsProvider.restored(Map<String, WorkshopSongEntry> stored, {
    required WorkshopSongStore store,
    Duration saveDelay = WorkshopSongSaver.defaultDelay,
  }): this._(
    [for (WorkshopSongEntry e in stored.values) e.song]..sort(_byTitle),
    hiddenMap: Map.identity()..addEntries(stored.values.map((e) => MapEntry(e.song, e.isHidden))),
    keys: Map.identity()..addEntries(stored.entries.map((e) => MapEntry(e.value.song, e.key))),
    saver: WorkshopSongSaver(store, delay: saveDelay),
  );

  /// Piosenki bez klucza w [keys] dostają nowy.
  WorkshopSongsProvider._(List<SongDraft> songs, {
    required Map<SongDraft, bool> hiddenMap,
    required Map<SongDraft, String> keys,
    required WorkshopSongSaver? saver,
  }): _songs = songs, _hiddenMap = hiddenMap, _saver = saver {
    for(SongDraft song in songs) _keys[song] = keys[song] ?? newWorkshopSongKey();
  }

  /// Porządek listy: po tytule — tak jak w pliku.
  static int _byTitle(SongDraft a, SongDraft b) => compareText(a.title, b.title);

  /// Skład się zmienił. Lista wraca do porządku po tytule — tak jak w pliku
  /// i po odświeżeniu strony.
  void _changed(){
    _songs.sort(_byTitle);
    _revision++;
    notifyListeners();
  }

  /// Treść [song] zmieniła się w miejscu. Zapis samej tej piosenki, po
  /// chwili ciszy — przy pisaniu nie zapisujemy z każdym znakiem.
  void edited(SongDraft song){
    _songRevisions[song] = revisionOf(song) + 1;
    _editorSeen[song] = songContentSignature(song);
    _revision++;
    // Piosenka spoza warsztatu (np. usunięta, a wciąż w edytorze) się nie zapisuje.
    if(_keys[song] case final key?) _saver?.saveLater(key, song, _isHiddenOf(song));
    notifyListeners();
  }

  /// Usuwa wszystkie piosenki — tylko te z tego warsztatu: piosenki dodane
  /// w innej otwartej karcie zostają w przeglądarce.
  void clear() => removeAll(List.of(_songs));

  void addOff(SongDraft song){
    _songs.add(song);
    _hiddenMap[song] = false;
    _assignKeysAndSave([song]);
    _changed();
  }

  void addConf(SongDraft song){
    _songs.add(song);
    _hiddenMap[song] = true;
    _assignKeysAndSave([song]);
    _changed();
  }

  void remove(SongDraft? song) => removeAll([if(song != null) song]);

  void removeAll(List<SongDraft> songs){
    List<String> removedKeys = [];
    for(SongDraft song in songs){
      // `removeWhere`, a nie `remove`: gdyby ten sam obiekt trafił na listę
      // więcej niż raz, `remove` zdjęłoby tylko pierwsze wystąpienie i piosenka
      // zostałaby na liście (z fałszywym alarmem o powtórzonej nazwie).
      _songs.removeWhere((s) => identical(s, song));
      _hiddenMap.remove(song);
      String? key = _keys[song];
      if(key == null) continue;
      removedKeys.add(key);
      _keys[song] = null;
    }
    _saver?.delete(removedKeys);
    _changed();
  }

  void addAll(List<SongDraft> songs, Map<SongDraft, bool> hiddenMap){
    _songs.addAll(songs);
    _hiddenMap.addAll(hiddenMap);
    _assignKeysAndSave(songs);
    _changed();
  }

  /// Ile piosenek faktycznie wchodzi do śpiewnika. Przy przeglądzie
  /// piosenkomatem resztę zgasiłeś przełącznikiem; poza przeglądem
  /// równe [length].
  int get goingInCount =>
      _songs.where((s) => s.piosenkomatData?.rejected != true).length;

  bool? isHidden(SongDraft song) => _hiddenMap[song];

  /// [song] zmieniła się w miejscu (kod piosenki, przełącznik oficjalna/
  /// niejawna) i należy do [isHidden]. Z zapisem do pamięci — to pojedyncza,
  /// zamknięta czynność, a nie pisanie.
  void set(SongDraft song, bool isHidden){
    _hiddenMap[song] = isHidden;
    _songRevisions[song] = revisionOf(song) + 1;
    _editorSeen[song] = songContentSignature(song);
    _saver?.save(_entriesOf([song]));
    _changed();
  }

  CurrentItemProvider? _editor;

  /// Ostatnio widziana treść piosenki w edytorze — po niej odróżniamy
  /// edycję od samego powiadomienia (przełączenie piosenki, odświeżenie
  /// widoku), które niczego nie zmienia.
  final Expando<String> _editorSeen = Expando();

  /// Edytor zmienia piosenkę w miejscu i daje znać tylko przez
  /// [CurrentItemProvider]. Tu tłumaczymy to na [edited] — wyłącznie wtedy,
  /// gdy treść naprawdę się zmieniła. Przełączenie na inną piosenkę to nie
  /// edycja i niczego nie unieważnia.
  void followEditor(CurrentItemProvider editor){
    _editor?.removeListener(_onEditorChanged);
    _editor = editor;
    _editorSeen[editor.song] = songContentSignature(editor.song);
    editor.addListener(_onEditorChanged);
  }

  void _onEditorChanged(){
    SongDraft song = _editor!.song;
    String signature = songContentSignature(song);
    String? seen = _editorSeen[song];
    _editorSeen[song] = signature;
    if(seen != null && seen != signature) edited(song);
  }

  /// Zapis w przeglądarce; `null` — warsztat bez zapisu (testy).
  final WorkshopSongSaver? _saver;

  /// Klucz każdej piosenki w warsztacie, po tożsamości. Jest, dopóki
  /// piosenka jest w warsztacie — po nim poznajemy też, że w nim jest.
  final Expando<String> _keys = Expando();

  /// Stały klucz [song] w warsztacie (pod nim leży jej rekord w przeglądarce)
  /// albo `null`, gdy piosenki w warsztacie nie ma. Nie zmienia się razem
  /// z tytułem ani id.
  String? keyOf(SongDraft song) => _keys[song];

  /// Piosenka warsztatu pod kluczem [key] albo `null`, gdy takiej nie ma.
  SongDraft? songByKey(String key){
    for(SongDraft song in _songs)
      if(_keys[song] == key) return song;
    return null;
  }

  /// [songs] właśnie weszły do warsztatu: dostają klucze i rekordy. Ten sam
  /// obiekt dodany drugi raz zostaje przy swoim kluczu — jeden rekord.
  void _assignKeysAndSave(List<SongDraft> songs){
    for(SongDraft song in songs) _keys[song] ??= newWorkshopSongKey();
    _saver?.save(_entriesOf(songs));
  }

  bool _isHiddenOf(SongDraft song) => _hiddenMap[song] ?? song.isHidden;

  /// Wpisy do zapisu dla tych z [songs], które są w warsztacie.
  Map<String, WorkshopSongEntry> _entriesOf(Iterable<SongDraft> songs) => {
    for(SongDraft song in songs)
      if(_keys[song] case final key?) key: (song: song, isHidden: _isHiddenOf(song)),
  };

  /// Kończy się, gdy skończą się rozpoczęte zapisy do przeglądarki.
  @visibleForTesting
  Future<void> get savesDone => _saver?.idle ?? Future.value();

  @override
  void dispose(){
    _saver?.dispose();
    _editor?.removeListener(_onEditorChanged);
    super.dispose();
  }

  /// Plik piosenek (zip YAML-i) z całego warsztatu. Folder w pliku wynika
  /// z przedrostka id — zgodność z przełącznikiem pilnuje `SongIdErrProvider`.
  /// Zdublowane id to [HrcpsngDuplicateIdError], id bez przedrostka —
  /// [HrcpsngUnprefixedIdError]: takiego pliku nie zapisujemy.
  Uint8List toHrcpsng() =>
    // Z uwagami piosenkomatu: to ten plik wraca do narzędzia jako
    // `reviewed-*.hrcpsng` i po nich poznaje, co zostało ogarnięte.
    HrcpsngFile.encode([
      for(SongDraft song in _songs) (song.id, song.toMap(withPiosenkomatData: true)),
    ]);

}
