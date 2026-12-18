import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:harcapp_core/logger.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/idb.dart';
import 'package:harcapp_web/songs/utils/page_hidden.dart';
import 'package:idb_shim/idb_shim.dart';

final Random _keyRandom = Random.secure();

/// Klucz piosenki w warsztacie: dostaje go, gdy do warsztatu trafia, i trzyma,
/// dopóki w nim jest. Nie zależy od tytułu ani od id — id zmienia się razem
/// z tytułem, a warsztat dopuszcza powtórzone id. 128 losowych bitów jako
/// base64url bez dopełnienia (22 znaki), bo trafi też do adresu strony.
String newWorkshopSongKey() => base64Url
    .encode(List<int>.generate(16, (_) => _keyRandom.nextInt(256)))
    .replaceAll('=', '');

/// Piosenka warsztatu w przeglądarce: ona sama i to, czy jest niejawna.
/// Zapisywana i czytana po kluczu z [newWorkshopSongKey].
typedef WorkshopSongEntry = ({SongDraft song, bool isHidden});

/// Piosenki warsztatu w przeglądarce (IndexedDB): po jednym rekordzie na
/// piosenkę, pod jej kluczem z [newWorkshopSongKey]. Dzięki temu zmiana
/// jednej piosenki zapisuje tylko ją, a dwie otwarte karty nie nadpisują
/// sobie nawzajem całego śpiewnika.
///
/// Rekord niesie to samo, co wpis w pliku z warsztatu (razem ze śladem
/// piosenkomatu), plus id i przynależność. Jak wygląda rekord, wie tylko ta
/// klasa; kiedy pisać, decyduje [WorkshopSongSaver].
class WorkshopSongStore{

  static const String storeName = IDB.storeNameWorkshopSongs;

  final Database database;

  WorkshopSongStore(this.database);

  static const String _paramId = 'id';
  static const String _paramSong = 'song';
  static const String _paramIsHidden = 'isConf';

  /// Rekord piosenki. Piosenka jako tekst JSON tej samej mapy, co w pliku
  /// (`SongDraft.toMap` ze śladem piosenkomatu), więc i czytamy ją tak samo jak
  /// import pliku. Przeglądarka nie musi wtedy niczego tłumaczyć na swoje
  /// obiekty i z powrotem.
  static Map<String, Object> _recordOf(SongDraft song, bool isHidden) => {
      _paramId: song.id,
      _paramSong: jsonEncode(song.toMap(withPiosenkomatData: true)),
      _paramIsHidden: isHidden,
  };

  /// Piosenka z rekordu — jak w imporcie pliku (`HrcpsngFile.decodeDrafts`): ta sama
  /// `SongDraft.fromMap` na mapie prosto z `jsonDecode`. Id zostaje,
  /// jakie było — to stan warsztatu, nie plik do poprawiania.
  static WorkshopSongEntry _entryOf(Object record){
    Map map = record as Map;
    SongDraft song = SongDraft.fromMap(map[_paramId] as String, jsonDecode(map[_paramSong] as String) as Map);
    return (song: song, isHidden: map[_paramIsHidden] as bool);
  }

  /// Cały zapisany warsztat. Rekord, którego nie da się odczytać, pomijamy
  /// (i zostaje w bazie) — jedna zepsuta piosenka nie może zabrać reszty.
  Future<Map<String, WorkshopSongEntry>> loadAll() async {
    Transaction txn = database.transaction(storeName, idbModeReadOnly);
    ObjectStore store = txn.objectStore(storeName);
    List<Object> keys = await store.getAllKeys();
    List<Object> records = await store.getAll();
    await txn.completed;

    Map<String, WorkshopSongEntry> result = {};
    for(int i = 0; i < keys.length; i++)
      try {
        result[keys[i] as String] = _entryOf(records[i]);
      } catch(e, s){
        logger.w('Pominięto piosenkę z warsztatu (${keys[i]}): $e', stackTrace: s);
      }
    return result;
  }

  /// Zapisuje [songs] (po kluczu) w jednej transakcji, w ich obecnej treści.
  Future<void> putAll(Map<String, WorkshopSongEntry> songs){
    // Treść teraz, przed czekaniem na bazę — zapisuje się to, co jest w chwili
    // zapisu.
    Map<String, Object> records = {
      for(MapEntry<String, WorkshopSongEntry> e in songs.entries)
        e.key: _recordOf(e.value.song, e.value.isHidden)
    };
    return _write((store) => [for(MapEntry<String, Object> e in records.entries) store.put(e.value, e.key)]);
  }

  Future<void> deleteAll(Iterable<String> keys) =>
      _write((store) => [for(String key in keys) store.delete(key)]);

  /// Jedna transakcja do zapisu. Zapytania idą od razu, bez czekania na
  /// każde z osobna; o powodzeniu mówi koniec transakcji (nieudane zapytanie
  /// ją przerywa), więc błędy samych zapytań wyciszamy, żeby nie wisiały
  /// jako nieobsłużone.
  Future<void> _write(List<Future> Function(ObjectStore store) requests) async {
    Transaction txn = database.transaction(storeName, idbModeReadWrite);
    for(Future request in requests(txn.objectStore(storeName)))
      request.ignore();
    await txn.completed;
  }

}

extension WorkshopSongStoreStartup on WorkshopSongStore{

  /// [loadAll] na start strony. Gdy warsztatu nie da się odczytać — pusty:
  /// strona ma działać i bez niego.
  Future<Map<String, WorkshopSongEntry>> loadAllOrEmpty() async {
    try {
      return await loadAll();
    } catch(e, s){
      logger.w('Nie udało się wczytać warsztatu piosenek z przeglądarki: $e', stackTrace: s);
      return {};
    }
  }

}

/// Kiedy pisać do [WorkshopSongStore]. Zapis zawsze w tle, po jednej
/// piosence: edycja treści czeka [delay] po ostatniej zmianie tej piosenki
/// (przy pisaniu nie zapisujemy z każdym znakiem), reszta idzie od razu.
/// Czekające zapisy dopisujemy, gdy strona się chowa albo zamyka — na ile
/// przeglądarka zdąży.
///
/// Błąd zapisu ląduje w logach i nic więcej: nieudany zapis w przeglądarce
/// nie może wywrócić warsztatu.
class WorkshopSongSaver{

  static const Duration defaultDelay = Duration(milliseconds: 500);

  final WorkshopSongStore store;
  final Duration delay;

  /// Piosenki czekające na zapis, po kluczu. Treść czytamy dopiero przy
  /// zapisie — zapisuje się to, co jest wtedy, a nie w chwili zmiany.
  final Map<String, WorkshopSongEntry> _pending = {};
  final Map<String, Timer> _timers = {};

  final Set<Future<void>> _running = {};

  late final void Function() _stopListening;
  late final void Function() _stopSavingBeforeHandOver;

  WorkshopSongSaver(this.store, {this.delay = defaultDelay}){
    _stopListening = onPageHidden(flush);
    // Nowsza wersja strony w innej karcie bierze bazę — najpierw dopisujemy
    // swoje.
    _stopSavingBeforeHandOver = IDB.saveBeforeHandOver((){
      flush();
      return idle;
    });
  }

  /// Zapis [song] po [delay] od ostatniego wołania dla tego klucza.
  void saveLater(String key, SongDraft song, bool isHidden){
    _pending[key] = (song: song, isHidden: isHidden);
    _timers.remove(key)?.cancel();
    _timers[key] = Timer(delay, () => save({key: _pending[key]!}));
  }

  /// Zapis od razu, w jednej transakcji. Czekające zapisy tych piosenek
  /// stają się zbędne.
  void save(Map<String, WorkshopSongEntry> songs){
    if(songs.isEmpty) return;
    _forget(songs.keys);
    _run('zapis', () => store.putAll(songs));
  }

  void delete(Iterable<String> keys){
    List<String> list = keys.toList();
    if(list.isEmpty) return;
    _forget(list);
    _run('usunięcie', () => store.deleteAll(list));
  }

  /// Wszystko, co czeka, zapisane od razu.
  void flush() => save(Map.of(_pending));

  /// Kończy się, gdy skończą się wszystkie rozpoczęte zapisy.
  Future<void> get idle async {
    while(_running.isNotEmpty) await Future.wait(_running.toList());
  }

  /// Dopisuje to, co czeka, i przestaje słuchać strony.
  void dispose(){
    flush();
    _stopListening();
    _stopSavingBeforeHandOver();
  }

  void _forget(Iterable<String> keys){
    for(String key in keys.toList()){
      _pending.remove(key);
      _timers.remove(key)?.cancel();
    }
  }

  void _run(String what, Future<void> Function() write){
    late Future<void> running;
    running = () async {
      try {
        await write();
      } catch(e, s){
        logger.w('Nie udało się zapisać warsztatu w przeglądarce ($what): $e', stackTrace: s);
      }
    }().whenComplete(() => _running.remove(running));
    _running.add(running);
  }

}
