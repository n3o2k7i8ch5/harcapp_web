import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/piosenkomat/piosenkomat_data.dart';
import 'package:harcapp_core/song_book/piosenkomat/song_issue.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_element.dart';
import 'package:harcapp_web/idb.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/workshop_song_store.dart';
import 'package:idb_shim/idb_client_memory.dart';
import 'package:idb_shim/idb_shim.dart';

SongRaw song(String id, String title, {String lyrics = 'Płonie ognisko i szumią knieje'}){
  final s = SongRaw.empty(id: id);
  s.title = title;
  s.performers = ['Zespół'];
  s.hasRefren = false;
  s.songParts = [SongPart.from(SongElement(lyrics, 'a d e', false))];
  return s;
}

/// Piosenka ze wszystkim, co niesie plik z warsztatu: tytuły ukryte, refren,
/// ślad piosenkomatu (z odrzuceniem i rozmową), pierwowzór poprawki.
SongRaw fullSong(String id, String title){
  final s = song(id, title);
  s.hidTitles = ['Ukryty tytuł', 'Drugi ukryty'];
  s.authors = ['Autor'];
  s.composers = ['Kompozytor'];
  s.tags = ['#harcerskie'];
  s.releaseDate = DateTime(1999, 5, 3);
  s.youtubeVideoId = 'dQw4w9WgXcQ';
  s.basedOnSongId = 'o!_pierwowzor';
  s.hasRefren = true;
  s.refrenPart = SongPart.from(SongElement('Refren leci tak', 'C G', true));
  s.songParts = [
    SongPart.from(SongElement('Zwrotka pierwsza', 'a d', false)),
    SongPart.from(s.refrenPart.element),
  ];
  s.piosenkomatData = PiosenkomatData(
    kind: SubmissionKind.correction,
    sender: 'ktos@example.com',
    sentAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    conversation: [PiosenkomatMessage('Dzień dobry', isOurs: true, at: DateTime.utc(2026, 1, 3))],
    correctionTarget: 'o!_pierwowzor',
    correctionTargetGuessed: true,
    threadId: 'thread-1',
    run: 'run-7',
    issues: const [PiosenkomatIssue(SongIssue.missingChords, detail: 'w drugiej zwrotce')],
    rejected: true,
    reviewNote: 'do poprawy',
  );
  return s;
}

/// To, co zapisywał dotychczasowy cache (wpis pliku z warsztatu).
String fileEntryOf(SongRaw s) => jsonEncode(s.toApiJsonMap(withId: false, withPiosenkomatData: true));

/// Co trafiło do zapisu: treść piosenki w chwili zapisu i przynależność.
typedef PutSong = ({String json, bool isHidden});

/// Zapis spisujący wołania, bez bazy — do sprawdzania, kiedy i co się pisze.
class RecordingStore implements WorkshopSongStore{

  final List<Map<String, PutSong>> puts = [];
  final List<List<String>> deletes = [];

  List<String> get putKeys => [for(final p in puts) ...p.keys];

  @override
  Database get database => throw UnimplementedError();

  @override
  Future<Map<String, WorkshopSongEntry>> loadAll() async => {};

  @override
  Future<void> putAll(Map<String, WorkshopSongEntry> songs) async => puts.add({
    for(final e in songs.entries) e.key: (json: fileEntryOf(e.value.song), isHidden: e.value.isHidden),
  });

  @override
  Future<void> deleteAll(Iterable<String> keys) async => deletes.add(keys.toList());

}

/// Zapis, który zawsze zawodzi — raz od razu, raz później.
class FailingStore implements WorkshopSongStore{

  final bool synchronously;
  FailingStore({required this.synchronously});

  Future<void> _fail(){
    if(synchronously) throw StateError('baza zamknięta');
    return Future.error(StateError('brak miejsca'));
  }

  @override
  Database get database => throw UnimplementedError();

  @override
  Future<Map<String, WorkshopSongEntry>> loadAll() => throw StateError('baza nie do odczytu');

  @override
  Future<void> putAll(Map<String, WorkshopSongEntry> songs) => _fail();

  @override
  Future<void> deleteAll(Iterable<String> keys) => _fail();

}

void main(){

  late IdbFactory factory;

  setUp(() => factory = newIdbFactoryMemory());

  /// Nowa „karta”: osobne połączenie z tą samą bazą.
  Future<WorkshopSongStore> openStore() async => WorkshopSongStore(await IDB.open(factory));

  /// Stan po odświeżeniu strony.
  Future<Map<String, WorkshopSongEntry>> reload() async => (await openStore()).loadAll();

  /// Tytuły zapisanych piosenek, po kolei — baza nie trzyma porządku listy.
  List<String> titlesOf(Map<String, WorkshopSongEntry> stored) => [for(final e in stored.values) e.song.title]..sort();

  Future<WorkshopSongsProvider> restoredProvider({Duration saveDelay = const Duration(milliseconds: 10)}) async {
    final store = await openStore();
    return WorkshopSongsProvider.restored(await store.loadAll(), store: store, saveDelay: saveDelay);
  }

  /// Czeka, aż odłożone zapisy ruszą i się skończą.
  Future<void> settle(WorkshopSongsProvider prov) async {
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await prov.savesDone;
  }

  group('klucz w warsztacie:', (){

    test('128 losowych bitów jako base64url bez dopełnienia', (){
      final keys = {for(int i = 0; i < 1000; i++) newWorkshopSongKey()};
      expect(keys, hasLength(1000));
      for(final key in keys){
        expect(key, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
        expect(base64Url.decode('$key=='), hasLength(16));
      }
    });

  });

  group('IndexedDB:', (){

    test('podbicie wersji dokłada magazyn warsztatu i nie rusza starych danych', () async {
      // Baza w wersji 3, jak u kogoś, kto był już na stronie.
      final old = await factory.open(IDB.dbName, version: 3, onUpgradeNeeded: (e){
        e.database.createObjectStore(IDB.storeNameKonspektDraft, autoIncrement: true);
      });
      final txn = old.transaction(IDB.storeNameKonspektDraft, idbModeReadWrite);
      await txn.objectStore(IDB.storeNameKonspektDraft).put('szkic', IDB.konspektDraftKey);
      await txn.completed;
      old.close();

      final db = await IDB.open(factory);
      expect(db.version, 4);
      expect(db.objectStoreNames, containsAll([IDB.storeNameKonspektDraft, IDB.storeNameWorkshopSongs]));
      final read = db.transaction(IDB.storeNameKonspektDraft, idbModeReadOnly);
      expect(await read.objectStore(IDB.storeNameKonspektDraft).getObject(IDB.konspektDraftKey), 'szkic');
      await read.completed;
      expect(await WorkshopSongStore(db).loadAll(), isEmpty);
    });

  });

  group('zapis i odczyt:', (){

    test('oficjalne i niejawne, ze śladem piosenkomatu, tytułami ukrytymi i zdublowanym id', () async {
      final prov = await restoredProvider();
      final official = fullSong('o!_barka', 'Barka');
      final duplicate = song('o!_barka', 'Barka druga');
      final hidden = fullSong('oc!_tajna', 'Tajna');
      // Przynależność jest zapisana wprost, nie zgadywana z przedrostka id.
      final hiddenByFlag = song('o!_flaga', 'Flaga');
      prov.addAll([official, duplicate, hidden, hiddenByFlag],
          {official: false, duplicate: false, hidden: true, hiddenByFlag: true});
      await prov.savesDone;

      final stored = await reload();
      expect(titlesOf(stored), ['Barka', 'Barka druga', 'Flaga', 'Tajna'],
          reason: 'duplikat dalej jest do naprawienia');

      for(final original in [official, duplicate, hidden, hiddenByFlag]){
        final key = prov.keyOf(original)!;
        final loaded = stored[key]!;
        expect(loaded.song.id, original.id);
        expect(fileEntryOf(loaded.song), fileEntryOf(original), reason: 'to samo, co wpis pliku z warsztatu');
        expect(loaded.isHidden, prov.isHidden(original));
      }

      final loadedConf = stored.values.singleWhere((e) => e.song.title == 'Tajna').song;
      expect(loadedConf.hidTitles, ['Ukryty tytuł', 'Drugi ukryty']);
      expect(loadedConf.piosenkomatData!.rejected, isTrue);
      expect(loadedConf.piosenkomatData!.issues.single.issue, SongIssue.missingChords);
      expect(loadedConf.piosenkomatData!.conversation.single.isOurs, isTrue);
      expect(loadedConf.basedOnSongId, 'o!_pierwowzor');

      // Po odświeżeniu piosenki mają te same klucze i tę samą przynależność.
      final store = await openStore();
      final again = WorkshopSongsProvider.restored(stored, store: store);
      expect({for(final s in again.songs) again.keyOf(s)}, {for(final s in prov.songs) prov.keyOf(s)});
      expect(again.songs.map((s) => s.title), ['Barka', 'Barka druga', 'Flaga', 'Tajna'],
          reason: 'po odświeżeniu po tytule, jak w pliku');
      expect(again.isHidden(again.songs.singleWhere((s) => s.title == 'Flaga')), isTrue);
    });

    test('zapis nie gasi zaczętego, jeszcze pustego refrenu', () async {
      final prov = await restoredProvider();
      final s = SongRaw.empty(id: 'o!_nowa')..title = 'Nowa';
      expect(s.hasRefren, isTrue);
      prov.addOff(s);
      await prov.savesDone;
      expect(s.hasRefren, isTrue);
    });

    test('zepsuty rekord nie zabiera reszty', () async {
      final prov = await restoredProvider();
      prov.addOff(song('o!_dobra', 'Dobra'));
      await prov.savesDone;
      final db = await IDB.open(factory);
      final txn = db.transaction(IDB.storeNameWorkshopSongs, idbModeReadWrite);
      await txn.objectStore(IDB.storeNameWorkshopSongs).put({'id': 'o!_zla', 'song': '{nie json', 'isConf': false}, 'zly');
      await txn.completed;

      expect(titlesOf(await reload()), ['Dobra']);
    });

  });

  group('zmiany:', (){

    test('zmiana tytułu i id zostaje w tym samym rekordzie', () async {
      final prov = await restoredProvider();
      final s = song('o!_stara', 'Stara');
      prov.addOff(s);
      await prov.savesDone;
      final key = prov.keyOf(s);

      s.title = 'Nowa';
      s.id = 'o!_nowa';
      prov.edited(s);
      expect(prov.keyOf(s), key);
      await settle(prov);

      final stored = await reload();
      expect(stored.keys, [key], reason: 'bez sieroty i bez duplikatu');
      expect(stored[key]!.song.id, 'o!_nowa');
      expect(stored[key]!.song.title, 'Nowa');
    });

    testWidgets('edycja zapisuje tylko tę piosenkę, ~500 ms po ostatniej zmianie', (tester) async {
      final store = RecordingStore();
      final prov = WorkshopSongsProvider.restored(const {}, store: store);
      final a = song('o!_a', 'A');
      final b = song('o!_b', 'B');
      prov.addAll([a, b], {a: false, b: false});
      await tester.pump();
      expect(store.puts, hasLength(1), reason: 'dodanie zapisuje od razu, jedną transakcją');
      expect(store.putKeys, unorderedEquals([prov.keyOf(a), prov.keyOf(b)]));
      store.puts.clear();

      for(final text in ['raz', 'dwa', 'trzy']){
        a.songParts = [SongPart.from(SongElement(text, 'a', false))];
        prov.edited(a);
        await tester.pump(const Duration(milliseconds: 300));
        expect(store.puts, isEmpty, reason: 'w trakcie pisania nic się nie zapisuje');
      }

      await tester.pump(const Duration(milliseconds: 199));
      expect(store.puts, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(store.puts, hasLength(1));
      expect(store.putKeys, [prov.keyOf(a)], reason: 'tylko edytowana piosenka');
      expect(store.puts.single[prov.keyOf(a)]!.json, contains('"Trzy"'), reason: 'zapisuje się ostatnia treść');

      await tester.pump(const Duration(seconds: 2));
      expect(store.puts, hasLength(1), reason: 'jeden zapis na serię zmian');
      prov.dispose();
    });

    testWidgets('przełącznik oficjalna/niejawna przepisuje rekord od razu, zamiast czekającej edycji', (tester) async {
      final store = RecordingStore();
      final prov = WorkshopSongsProvider.restored(const {}, store: store);
      final s = song('o!_a', 'A');
      prov.addOff(s);
      store.puts.clear();

      prov.edited(s);
      s.id = 'oc!_a';
      prov.set(s, true);
      await tester.pump();
      expect(store.puts, hasLength(1));
      expect(store.puts.single[prov.keyOf(s)]!.isHidden, isTrue);

      await tester.pump(const Duration(seconds: 1));
      expect(store.puts, hasLength(1), reason: 'czekająca edycja już się zapisała razem z przełącznikiem');
      prov.dispose();
    });

    testWidgets('czekające edycje zapisują się przy zamknięciu, bez czekania', (tester) async {
      final store = RecordingStore();
      final prov = WorkshopSongsProvider.restored(const {}, store: store);
      final s = song('o!_a', 'A');
      prov.addOff(s);
      store.puts.clear();

      prov.edited(s);
      prov.dispose();
      expect(store.putKeys, [prov.keyOf(s)]);
      await tester.pump(const Duration(seconds: 1));
      expect(store.puts, hasLength(1));
    });

    test('usunięcie kasuje rekord, a zerowanie — rekordy całego warsztatu', () async {
      final prov = await restoredProvider();
      final a = song('o!_a', 'A');
      final b = song('o!_b', 'B');
      final c = song('o!_c', 'C');
      prov.addAll([a, b, c], {a: false, b: false, c: true});
      await prov.savesDone;

      prov.remove(b);
      await prov.savesDone;
      expect(titlesOf(await reload()), ['A', 'C']);
      expect(prov.keyOf(b), isNull);

      prov.clear();
      await prov.savesDone;
      expect(await reload(), isEmpty);
    });

    test('edycja usuniętej piosenki (wciąż w edytorze) jej nie wskrzesza', () async {
      final prov = await restoredProvider();
      final s = song('o!_a', 'A');
      prov.addOff(s);
      prov.edited(s);
      prov.remove(s);
      prov.edited(s);
      await settle(prov);
      expect(await reload(), isEmpty);
    });

    test('dwie karty nie kasują sobie nawzajem dodanych piosenek', () async {
      final first = await restoredProvider();
      final shared = song('o!_wspolna', 'Wspólna');
      first.addOff(shared);
      await first.savesDone;

      // Obie karty otwarte na tym samym stanie.
      final tabA = await restoredProvider();
      final tabB = await restoredProvider();

      tabA.addOff(song('o!_z_a', 'Z karty A'));
      tabB.addConf(song('oc!_z_b', 'Z karty B'));
      final sharedInA = tabA.songs.singleWhere((s) => s.title == 'Wspólna');
      sharedInA.title = 'Wspólna poprawiona';
      tabA.edited(sharedInA);
      await settle(tabA);
      await settle(tabB);

      final stored = await reload();
      expect(titlesOf(stored), ['Wspólna poprawiona', 'Z karty A', 'Z karty B']);
      expect(stored.values.singleWhere((e) => e.song.title == 'Z karty B').isHidden, isTrue);
    });

    test('zerowanie w jednej karcie nie kasuje piosenek dodanych w drugiej', () async {
      final tabA = await restoredProvider();
      final tabB = await restoredProvider();
      tabA.addOff(song('o!_z_a', 'Z karty A'));
      tabB.addOff(song('o!_z_b', 'Z karty B'));
      await tabA.savesDone;
      await tabB.savesDone;

      tabA.clear();
      await tabA.savesDone;

      expect(titlesOf(await reload()), ['Z karty B']);
    });

  });

  group('błędy zapisu:', (){

    for(final synchronously in [true, false])
      test('nie wychodzą poza warsztat (${synchronously? 'od razu': 'później'})', () async {
        final prov = WorkshopSongsProvider.restored(const {},
            store: FailingStore(synchronously: synchronously), saveDelay: const Duration(milliseconds: 10));
        final s = song('o!_a', 'A');
        prov.addOff(s);
        prov.addConf(song('oc!_b', 'B'));
        s.title = 'A2';
        prov.edited(s);
        prov.set(s, false);
        prov.edited(s);
        prov.remove(s);
        prov.addOff(song('o!_c', 'C'));
        prov.clear();
        await settle(prov);
        expect(prov.songs, isEmpty);
        prov.dispose();
      });

    test('warsztat, którego nie da się odczytać, startuje pusty', () async {
      expect(await FailingStore(synchronously: true).loadAllOrEmpty(), isEmpty);
    });

    test('zamknięta baza też nie', () async {
      final db = await IDB.open(factory);
      final prov = WorkshopSongsProvider.restored(const {}, store: WorkshopSongStore(db));
      db.close();
      prov.addOff(song('o!_a', 'A'));
      await prov.savesDone;
      expect(prov.songs, hasLength(1));
    });

  });

}
