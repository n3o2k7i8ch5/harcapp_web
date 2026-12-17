import 'dart:async';

import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/correction_target.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';
import 'package:harcapp_web/songs/utils/song_search.dart';
import 'package:harcapp_web/songs/workshop_song_store.dart';
import 'package:provider/provider.dart';


class BindTitleFileNameProvider extends ChangeNotifier{

  static BindTitleFileNameProvider of(BuildContext context) => Provider.of<BindTitleFileNameProvider>(context, listen: false);

  static const bool DEF_VAL = true;

  late bool _bindTitle;
  late bool _bindPerformer;

  BindTitleFileNameProvider(){
    _bindTitle = DEF_VAL;
    _bindPerformer = DEF_VAL;
  }

  bool get bindTitle => _bindTitle;
  set bindTitle(bool value){
    _bindTitle = value;
    notifyListeners();
  }

  bool get bindPerformer => _bindPerformer;
  set bindPerformer(bool value){
    _bindPerformer = value;
    notifyListeners();
  }

  void setSetBasedOnSong(SongDraft song){
    bindTitle = song.id.split('@')[0] == song.idFromTitle(withPerformer: false);

    bindPerformer = song.id == song.idFromTitle(withPerformer: true);
    notifyListeners();
  }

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

  /// Plik piosenek z całego warsztatu. Zdublowane id to
  /// [HrcpsngDuplicateIdError] — pliku z duplikatami nie zapisujemy.
  String toHrcpsng(){

    _songs.sort(_byTitle);

    // Z uwagami piosenkomatu: to ten plik wraca do narzędzia jako
    // `reviewed-*.hrcpsng` i po nich poznaje, co zostało ogarnięte.
    (String, Map) entryOf(SongDraft song) =>
        (song.id, song.toMap(withPiosenkomatData: true));

    return encodeHrcpsngEntries(
      official: [for(SongDraft song in _songs) if(!isHidden(song)!) entryOf(song)],
      hidden: [for(SongDraft song in _songs) if(isHidden(song)!) entryOf(song)],
    );
  }

}

/// Powtórzone nazwy plików (id) piosenek warsztatu. Liczone od nowa przy
/// każdej zmianie warsztatu ([WorkshopSongsProvider]), więc nikt nie musi o nie
/// prosić.
class SongIdDupErrProvider extends ChangeNotifier{

  static SongIdDupErrProvider of(BuildContext context) => Provider.of<SongIdDupErrProvider>(context, listen: false);
  static notify_(BuildContext context) => of(context).notify();

  final WorkshopSongsProvider _workshop;

  final Map<String, List<SongDraft>> _map = {};

  SongIdDupErrProvider(this._workshop){
    _check();
    _workshop.addListener(_onWorkshopChanged);
  }

  void _onWorkshopChanged(){
    _check();
    notifyListeners();
  }

  @override
  void dispose(){
    _workshop.removeListener(_onWorkshopChanged);
    super.dispose();
  }

  List<String> get songIds => _map.keys.toList();
  List<String> get duplicateIds => songIds.where((id) => _map[id]!.length > 1).toList();

  List<SongDraft> get(SongDraft song) => _map[song.id]??[];

  int get count{
    int num = 0;
    for(String songId in _map.keys)
      if(_map[songId]!.length > 1)
        num += _map[songId]!.length;

    return num;
  }

  bool hasDup(SongDraft song) => _map[song.id] != null && _map[song.id]!.length > 1;

  void _check(){
    _map.clear();
    for(SongDraft song in _workshop.songs)
      _map.putIfAbsent(song.id, () => []).add(song);
  }

  void notify() => notifyListeners();

}

class SongPreviewProvider extends ChangeNotifier{

  static SongPreviewProvider of(BuildContext context) => Provider.of<SongPreviewProvider>(context, listen: false);

  late bool _showJson;
  late bool _showSong;

  SongPreviewProvider(){
    _showJson = false;
    _showSong = false;
  }

  /// Podgląd JSON-a piosenki zamiast piosenki.
  bool get showJson => _showJson;
  set showJson(bool value){
    _showJson = value;
    notifyListeners();
  }

  bool get showSong => _showSong;
  set showSong(bool value){
    if(_showSong == value) return;
    _showSong = value;
    notifyListeners();
  }

}

class EmailSongUnlockProvider extends ChangeNotifier{

  static EmailSongUnlockProvider of(BuildContext context) => Provider.of<EmailSongUnlockProvider>(context, listen: false);

  static const int _unlockClickCount = 4;
  static const Duration _resetTimeout = Duration(seconds: 2);

  int _clickCount = 0;
  DateTime? _lastClickTime;
  bool _unlocked = false;

  bool get unlocked => _unlocked;

  void registerClick(){
    if(_unlocked) return;

    DateTime now = DateTime.now();
    if(_lastClickTime != null && now.difference(_lastClickTime!) > _resetTimeout)
      _clickCount = 0;

    _lastClickTime = now;
    _clickCount++;

    if(_clickCount >= _unlockClickCount){
      _unlocked = true;
      notifyListeners();
    }
  }

}

class SongEditorPanelProvider extends ChangeNotifier{

  static SongEditorPanelProvider of(BuildContext context) => Provider.of<SongEditorPanelProvider>(context, listen: false);
  static void notify_(BuildContext context) => of(context).notify();

  void notify() => notifyListeners();

}

/// Podobne piosenki dla edytora: śpiewnik apki (raz, porcjami w tle; same
/// nagłówki z odciskami) plus warsztat (szkice, przebudowywany, gdy zmieni się
/// cokolwiek, co odcisk czyta). Trafienia z obu idą na jedną listę — stąd
/// `SongMatch<Object>`: piosenka to [SongHeader] albo [SongDraft].
///
/// Wyniki są cache'owane po **tożsamości** piosenki i sygnaturze jej treści:
/// o to samo pyta kilku konsumentów naraz (belka, padding edytora, lista),
/// a `CurrentItemProvider.notify()` leci z każdym znakiem. Sygnatura, nie
/// `hashCode` — `SongDraft` jest mutowalny i nie nadpisuje `==`.
///
/// Dwie części osobno: porównanie ze śpiewnikiem apki zależy **tylko** od
/// samej piosenki, więc znak wpisany w innej piosence warsztatu go nie
/// unieważnia — liczy się od nowa tylko mała część „warsztat”. Inaczej każdy
/// znak kazałby wszystkim widocznym kafelkom przeszukiwać cały śpiewnik.
///
/// Przy pisaniu nie liczymy z każdym znakiem: dopóki piosenka albo warsztat
/// zmieniły się mniej niż [settle] temu, oddajemy poprzedni wynik, a po
/// chwili ciszy liczymy od nowa i dajemy znać słuchaczom. Pierwszy wynik dla
/// piosenki liczy się od razu.
class SimilarSongProvider extends ChangeNotifier{

  static SimilarSongProvider of(BuildContext context) => Provider.of<SimilarSongProvider>(context, listen: false);

  SimilarityIndex<SongHeader>? _app;

  /// Warsztat, z którym porównujemy. O jego zmianach mówi nam on sam
  /// ([WorkshopSongsProvider.revision]) — nie czytamy jego tekstów, żeby je wykryć.
  final WorkshopSongsProvider workshop;

  /// Ile ciszy po ostatniej zmianie, zanim policzymy od nowa.
  final Duration settle;

  /// Zmiana warsztatu to możliwa zmiana wyników — dajemy znać dalej, więc
  /// słuchającym wystarcza ten provider, bez osobnego słuchania warsztatu.
  SimilarSongProvider({required this.workshop, this.settle = const Duration(milliseconds: 300)}){
    workshop.addListener(notifyListeners);
  }

  /// Do testów: gotowy indeks zamiast ładowania z assetów; domyślnie bez
  /// czekania na ciszę, żeby każda zmiana od razu dawała nowy wynik.
  @visibleForTesting
  SimilarSongProvider.withIndex(SimilarityIndex<SongHeader> app, {WorkshopSongsProvider? workshop, this.settle = Duration.zero}):
        _app = app,
        workshop = workshop ?? WorkshopSongsProvider([]){
    this.workshop.addListener(notifyListeners);
  }

  /// Czy śpiewnik apki już jest. Przed tym nic nie porównujemy — lepiej
  /// przez chwilę nie ostrzegać, niż ostrzegać „nic nie znaleziono”.
  bool get loaded => _app != null;

  SimilarityIndex<SongDraft>? _workshopIndex;
  int? _workshopIndexRevision;

  /// Odciski piosenek z warsztatu, każdy z numerem wersji piosenki, z której
  /// powstał. To one są prawie całym kosztem indeksu — trzymamy je między
  /// odbudowami, więc po zmianie jednej piosenki liczy się jeden odcisk.
  final Expando<(int, SongSimilarityProfile)> _profiles = Expando();

  /// Po tożsamości piosenki; `Expando`, żeby usunięte z warsztatu nie
  /// wisiały w pamięci.
  final Expando<_SimilarCache> _cache = Expando();
  final Expando<_PublishedSongsComparison> _publishedSongsComparisons = Expando();

  /// Ostatnio widziany stan piosenki (jej sygnatura + wersja warsztatu)
  /// — po nim poznajemy, że właśnie coś się zmieniło.
  final Expando<String> _seen = Expando();
  Timer? _settleTimer;
  bool _settling = false;

  /// Czy stan [key] piosenki [song] jest świeży, a więc trzeba jeszcze
  /// poczekać. Każda nowa zmiana odsuwa przeliczenie o [settle].
  bool _stillChanging(SongDraft song, String key){
    if(settle == Duration.zero) return false;
    if(_seen[song] != key){
      _seen[song] = key;
      _settling = true;
      _settleTimer?.cancel();
      _settleTimer = Timer(settle, (){
        _settling = false;
        notifyListeners();
      });
    }
    return _settling;
  }

  @override
  void dispose(){
    _settleTimer?.cancel();
    workshop.removeListener(notifyListeners);
    super.dispose();
  }

  /// Czemu śpiewnik apki się nie wczytał — np. przeglądarka bez bazy.
  /// Wtedy nic nie porównujemy, a lista piosenek pokazuje ten błąd.
  String? appError;

  void init() async {
    try {
      _app = await loadPublishedSongsSimilarityIndex();
    } on Object catch(e){
      appError = 'Śpiewnik apki się nie wczytał ($e). Do tego czasu nie ma porównań.';
    }
    notifyListeners();
  }

  /// Nagłówek piosenki z apki po id (także bez członu `@wykonawca`).
  SongHeader? byId(String id) => _app?.byId(id);

  /// Indeks warsztatu w jego obecnej wersji. Odbudowa tylko po zmianie
  /// [WorkshopSongsProvider.revision], a i wtedy liczą się odciski wyłącznie
  /// tych piosenek, które się zmieniły — reszta przychodzi z [_profiles].
  SimilarityIndex<SongDraft> _currentWorkshopIndex(){
    if(_workshopIndex == null || _workshopIndexRevision != workshop.revision){
      _workshopIndex = SimilarityIndex([
        for(SongDraft song in workshop.songs) (song: song, profile: _profileOf(song)),
      ]);
      _workshopIndexRevision = workshop.revision;
    }
    return _workshopIndex!;
  }

  /// Odcisk [song] w indeksie warsztatu w jego obecnej wersji.
  @visibleForTesting
  SongSimilarityProfile workshopProfileOf(SongDraft song){
    SimilarityIndex<SongDraft> index = _currentWorkshopIndex();
    return index.profiles[index.songs.indexWhere((s) => identical(s, song))];
  }

  SongSimilarityProfile _profileOf(SongDraft song){
    int revision = workshop.revisionOf(song);
    if(_profiles[song] case (final cachedRevision, final profile) when cachedRevision == revision)
      return profile;

    SongSimilarityProfile profile = SongSimilarityProfile.of(song.asEntered());
    _profiles[song] = (revision, profile);
    return profile;
  }

  /// Wszystko, co zależy tylko od [song] i śpiewnika apki: odcisk, pierwowzór
  /// w apce i trafienia w apce.
  _PublishedSongsComparison _publishedSongsComparisonOf(SongDraft song, String sig, SimilarityIndex<SongHeader> app){
    _PublishedSongsComparison? cached = _publishedSongsComparisons[song];
    if(cached != null && cached.signature == sig) return cached;

    SongSimilarityProfile profile = SongSimilarityProfile.of(song.asEntered());
    final target = correctionTargetLookupOf(song, app);
    SongHeader? original = target?.song;
    // Odcisk pierwowzoru jest tylko w indeksie (treści nie trzymamy), więc
    // porównanie bierzemy stamtąd — po id znalezionego nagłówka, które
    // w śpiewniku apki jest jedno.
    SongMatch<SongHeader>? originalMatch = original == null? null: app.matchTo(original.id, profile);
    _PublishedSongsComparison result = _PublishedSongsComparison(
      signature: sig,
      profile: profile,
      original: originalMatch == null? null: OriginalMatch(originalMatch, guessed: target!.guessed),
      matches: app.matches(profile, source: MatchSource.published, exclude: (s) => identical(s, original)),
    );
    _publishedSongsComparisons[song] = result;
    return result;
  }

  /// Pierwowzór poprawki jako trafienie z dowodami, albo `null`, gdy [song]
  /// niczego nie poprawia albo pierwowzoru nie ma ani w apce, ani w warsztacie.
  OriginalMatch? originalMatchOf(SongDraft song) => _compute(song).original;

  /// Wszystkie podobne piosenki z apki i z warsztatu, od najsilniejszej.
  /// Bez samej [song] i bez jej pierwowzoru — ten idzie osobno,
  /// przez [originalMatchOf].
  List<SongMatch<Object>> matchesFor(SongDraft song) => _compute(song).matches;

  /// Najsilniejsze trafienie — do ikonki na liście i koloru belki.
  MatchLevel? strongestLevelFor(SongDraft song) => matchesFor(song).firstOrNull?.level;

  _SimilarCache _compute(SongDraft song){
    SimilarityIndex<SongHeader>? app = _app;
    if(app == null) return const _SimilarCache.empty();

    // Sygnatura tylko pytanej piosenki — ona bywa spoza warsztatu (piosenka
    // z maila), więc jej wersji warsztat nie zna. Jedna piosenka to tanio.
    int workshopRevision = workshop.revision;
    String sig = songContentSignature(song);
    _SimilarCache? cached = _cache[song];
    if(cached != null && cached.signature == sig && cached.workshopRevision == workshopRevision)
      return cached;
    // Właśnie piszesz: poprzedni wynik, przeliczenie po chwili ciszy.
    if(cached != null && _stillChanging(song, '$sig\x03$workshopRevision'))
      return cached;

    SimilarityIndex<SongDraft> workshopIndex = _currentWorkshopIndex();

    _PublishedSongsComparison publishedSongsComparison = _publishedSongsComparisonOf(song, sig, app);
    SongSimilarityProfile profile = publishedSongsComparison.profile;

    // Pierwowzór, który [song] **deklaruje**, że poprawia — najpierw w apce,
    // potem w warsztacie (po „zachowaj obie” oryginał leży obok poprawki).
    // W warsztacie id się powtarza, więc porównujemy ze znalezioną piosenką,
    // a nie z tym, co dałoby ponowne szukanie po jej id.
    OriginalMatch? originalMatch = publishedSongsComparison.original;
    if(originalMatch == null)
      if(correctionTargetLookupOf(song, workshopIndex) case final found?)
        originalMatch = OriginalMatch(
          SongMatch.of(profile, found.song, _profileOf(found.song), source: MatchSource.workshop),
          guessed: found.guessed,
        );

    Object? original = originalMatch?.match.song;
    bool skip(SongDraft s) => identical(s, song) || identical(s, original);
    List<SongMatch<Object>> matches = [
      ...publishedSongsComparison.matches,
      ...workshopIndex.matches(profile, source: MatchSource.workshop, exclude: skip),
    ]..sort(compareSongMatches);

    _SimilarCache result = _SimilarCache(sig, workshopRevision, originalMatch, matches);
    _cache[song] = result;
    return result;
  }

}

/// Pierwowzór poprawki. [guessed]: to domysł — piosenkomat sam zgadł, którą
/// piosenkę autor poprawiał, albo id pasuje dopiero bez członu `@wykonawca`.
class OriginalMatch{

  final SongMatch<Object> match;
  final bool guessed;

  const OriginalMatch(this.match, {required this.guessed});

  /// Dopisek do podpisu, gdy [guessed]. Bez powodu — bywają dwa, a „inny
  /// wykonawca” przy celu zgadniętym przez piosenkomat kłamał.
  static const String guessedText = 'zgadnięta';

}

/// Porównanie piosenki z warsztatu ze śpiewnikiem: jej odcisk, pierwowzór
/// w śpiewniku (gdy to poprawka) i podobne piosenki ze śpiewnika. Liczone od
/// nowa dopiero, gdy zmieni się ta piosenka ([signature]).
class _PublishedSongsComparison{

  final String signature;
  final SongSimilarityProfile profile;
  final OriginalMatch? original;
  final List<SongMatch<SongHeader>> matches;

  const _PublishedSongsComparison({required this.signature, required this.profile, required this.original, required this.matches});

}

class _SimilarCache{

  final String? signature;
  final int? workshopRevision;
  final OriginalMatch? original;
  final List<SongMatch<Object>> matches;

  const _SimilarCache(this.signature, this.workshopRevision, this.original, this.matches);
  const _SimilarCache.empty(): this(null, null, null, const []);

}

class SearchListProvider extends ChangeNotifier{

  static SearchListProvider of(BuildContext context) => Provider.of<SearchListProvider>(context, listen: false);

  late bool anySearchPhrase;

  late List<SongDraft> currSongList;

  late String searchPhrase;

  /// Wyniki liczone od nowa przy każdej zmianie warsztatu.
  final WorkshopSongsProvider _workshop;

  List<SongDraft> get allSongs => _workshop.songs;

  SearchListProvider(this._workshop){
    searchPhrase = '';
    anySearchPhrase = false;
    currSongList = [];
    _workshop.addListener(research);
  }

  @override
  void dispose(){
    _workshop.removeListener(research);
    super.dispose();
  }

  void changeSearchPhrase(String text){
    searchPhrase = text;
    anySearchPhrase = text.length!=0;
    currSongList = filterSongDrafts(allSongs, text);

    notifyListeners();

  }

  void research() => changeSearchPhrase(searchPhrase);

  int get length{
    if(anySearchPhrase)
      return currSongList.length;
    else
      return allSongs.length;
  }

  SongDraft? get(int index){
    if(anySearchPhrase)
      return currSongList[index];
    else
      return allSongs[index];
  }

}