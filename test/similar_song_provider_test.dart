import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/published_songs/published_songs_asset.dart';
import 'package:harcapp_core/song_book/published_songs/published_songs_store.dart';
import 'package:harcapp_core/song_book/repository/local_song_repository.dart';
import 'package:harcapp_core/song_book/piosenkomat/piosenkomat_data.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_element.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_core/song_book/song_origin.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/similar_song_viewer.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';

const _ognisko = 'Płonie ognisko i szumią knieje\nDrużynowy jest wśród nas\nOpowiada starodawne dzieje\nBohaterski wskrzesza czas';
const _morze = 'Zupełnie inny tekst o morzu\nŻagle na wietrze i sól na wargach\nDaleko od lasu i od ogniska';
const _gory = 'Hej góry moje góry\nWysoko pod chmury\nTam gdzie orzeł krąży\nA wiatr halny dąży';

SongRaw song(String id, String title, String lyrics){
  final s = SongRaw.empty(id: id);
  s.title = title;
  s.performers = ['Zespół'];
  s.hasRefren = false;
  s.songParts = [SongPart.from(SongElement(lyrics, 'a d e\na d e', false))];
  return s;
}

/// Śpiewnik apki jak na stronie: same nagłówki z odciskami.
SimilarityIndex<SongHeader> published(List<SongRaw> songs) => SimilarityIndex([
  for(final (:header, :content) in songs.map((s) => s.parsed))
    (song: header, profile: SongSimilarityProfile.of(header, content)),
]);

SimilarityIndex<SongHeader> _app() => published([
  song('o!_ognisko', 'Płonie ognisko', _ognisko),
  song('o!_morze', 'Morze', _morze),
  song('o!_gory', 'Góry', _gory),
]);

void main(){

  late SimilarSongProvider prov;

  setUp((){
    prov = SimilarSongProvider.withIndex(_app());
  });

  /// Provider porównujący z warsztatem złożonym z [songs].
  SimilarSongProvider withWorkshop(List<SongRaw> songs) =>
      SimilarSongProvider.withIndex(_app(), workshop: WorkshopSongsProvider(songs));

  group('matchesFor:', (){

    test('apka i warsztat w jednej liście, od najsilniejszego, z podpisem skąd', (){
      SongRaw edited = song('o!_probe', 'Morze', _ognisko);
      SongRaw inWorkshop = song('o!_ognisko_kopia', 'Ognisko (kopia)', _ognisko);

      List<SongMatch<Object>> got = withWorkshop([edited, inWorkshop]).matchesFor(edited);

      // Tekst rozstrzyga, tytuł tylko opisuje: „Ognisko” z apki i jego kopia
      // z warsztatu mają ten sam tekst, więc wyprzedzają „Morze”, które ma
      // tylko ten sam tytuł.
      expect(got.map((m) => m.id), ['o!_ognisko', 'o!_ognisko_kopia', 'o!_morze']);
      expect(got.map((m) => m.source), [MatchSource.published, MatchSource.workshop, MatchSource.published]);
      expect(got.map((m) => m.level), [MatchLevel.sameSong, MatchLevel.sameSong, MatchLevel.sameTitleDifferentText]);
    });

    test('sama siebie w warsztacie nie jest trafieniem', (){
      SongRaw edited = song('o!_nowa', 'Nowa piosenka', 'Tekst bez żadnego wspólnego słowa');
      expect(withWorkshop([edited]).matchesFor(edited), isEmpty);
    });

    test('pierwowzór poprawki idzie osobno, nie na listę', (){
      SongRaw correction = song('o!_hej', 'Hej góry', _gory)
        ..piosenkomatData = const PiosenkomatData(kind: SubmissionKind.correction, correctionTarget: 'o!_gory');

      expect(prov.matchesFor(correction), isEmpty,
          reason: '„Góry” z apki to pierwowzór, a nie podobna piosenka');
      OriginalMatch? original = prov.originalMatchOf(correction);
      expect(original?.match.id, 'o!_gory');
      expect(original?.match.song, isA<SongHeader>());
      expect(original?.match.source, MatchSource.published);
      expect(original?.match.similarities.whereType<SameText>(), hasLength(1));
      expect(original?.guessed, isFalse);
    });

    test('pierwowzór w warsztacie, gdy w apce go nie ma', (){
      SongRaw orig = song('o!_lokalna', 'Lokalna', _morze);
      SongRaw correction = song('o!_lokalna_v2', 'Lokalna v2', _morze)
        ..piosenkomatData = const PiosenkomatData(kind: SubmissionKind.correction, correctionTarget: 'o!_lokalna');

      OriginalMatch? original = withWorkshop([orig, correction]).originalMatchOf(correction);
      expect(original?.match.song, same(orig));
      expect(original?.match.source, MatchSource.workshop);
    });

    test('pierwowzór w warsztacie przy powtórzonym id: dowody ze znalezioną piosenką', (){
      // Dwie piosenki pod jednym id: porównanie ma iść z tą, którą wskazano
      // jako pierwowzór, a nie z tą, którą dałoby szukanie po id od nowa.
      SongRaw first = song('o!_lokalna', 'Lokalna', _morze);
      SongRaw second = song('o!_lokalna', 'Lokalna', _gory);
      SongRaw correction = song('o!_lokalna_v2', 'Lokalna v2', _morze)
        ..piosenkomatData = const PiosenkomatData(kind: SubmissionKind.correction, correctionTarget: 'o!_lokalna');

      OriginalMatch? original = withWorkshop([second, first, correction]).originalMatchOf(correction);
      expect(original?.match.song, same(second));
      expect(original?.match.similarities.whereType<SameText>(), isEmpty,
          reason: 'dowody z „second” (inny tekst), nie z „first”');
    });

    test('pierwowzór znaleziony dopiero bez @wykonawca jest oznaczony jako zgadnięty', (){
      // Apka wskazała id sprzed zmiany wykonawcy — ta sama piosenka, ale domysł.
      SongRaw correction = song('o!_hej', 'Hej góry', _gory)
        ..piosenkomatData = const PiosenkomatData(kind: SubmissionKind.correction, correctionTarget: 'o!_gory@stary_zespol');
      OriginalMatch? original = prov.originalMatchOf(correction);
      expect(original?.match.id, 'o!_gory');
      expect(original?.guessed, isTrue);
    });

    test('kolizja id bez deklaracji to trafienie z SameId, nie pierwowzór', (){
      SongRaw copy = song('o!_morze', 'Morze', _morze);
      expect(prov.originalMatchOf(copy), isNull);
      List<SongMatch<Object>> got = prov.matchesFor(copy);
      expect(got.single.id, 'o!_morze');
      expect(got.single.similarities.whereType<SameId>(), hasLength(1));
      expect(got.single.level, MatchLevel.identical);
    });

  });

  group('cache:', (){

    test('ten sam obiekt bez zmian → ten sam wynik (tożsamość listy)', (){
      SongRaw edited = song('o!_probe', 'Morze', _morze);
      List<SongMatch<Object>> a = prov.matchesFor(edited);
      List<SongMatch<Object>> b = prov.matchesFor(edited);
      expect(identical(a, b), isTrue);
    });

    test('zmiana tytułu unieważnia wynik', (){
      SongRaw edited = song('o!_probe', 'Morze', 'zupełnie własny tekst bez wspólnych słów');
      expect(prov.matchesFor(edited).map((m) => m.id), ['o!_morze']);

      edited.title = 'Góry';
      expect(prov.matchesFor(edited).map((m) => m.id), ['o!_gory']);
    });

    test('zmiana samego pochodzenia unieważnia wynik', (){
      SongRaw edited = song('o!_morze_kopia', 'Morze', _morze);
      expect(prov.matchesFor(edited).first.level, MatchLevel.identical);

      edited.origins = const [SongOrigin(SongOriginType.film, 'Szczęki')];
      expect(prov.matchesFor(edited).first.level, MatchLevel.sameSong,
          reason: 'inne pochodzenie to już różnica w opisie');
    });

    test('edycja piosenki w warsztacie unieważnia wynik', (){
      SongRaw edited = song('o!_probe', 'Nic z apki', 'zupełnie własny tekst bez wspólnych słów');
      SongRaw other = song('o!_inna', 'Inna', 'tekst innej piosenki, też własny');
      WorkshopSongsProvider workshop = WorkshopSongsProvider([edited, other]);
      SimilarSongProvider prov = SimilarSongProvider.withIndex(_app(), workshop: workshop);
      expect(prov.matchesFor(edited), isEmpty);

      other.title = 'Nic z apki';
      workshop.edited(other);

      expect(prov.matchesFor(edited).single.source, MatchSource.workshop);
    });

    test('dołożenie piosenki do warsztatu unieważnia wynik', (){
      SongRaw edited = song('o!_probe', 'Nic z apki', 'zupełnie własny tekst bez wspólnych słów');
      WorkshopSongsProvider workshop = WorkshopSongsProvider([edited]);
      SimilarSongProvider prov = SimilarSongProvider.withIndex(_app(), workshop: workshop);
      expect(prov.matchesFor(edited), isEmpty);

      workshop.addOff(song('o!_inna', 'Nic z apki', 'tekst innej piosenki, też własny'));

      expect(prov.matchesFor(edited).single.source, MatchSource.workshop);
    });

    test('zdjęcie piosenki z warsztatu unieważnia wynik', (){
      SongRaw edited = song('o!_probe', 'Nic z apki', 'zupełnie własny tekst bez wspólnych słów');
      SongRaw other = song('o!_inna', 'Nic z apki', 'tekst innej piosenki, też własny');
      WorkshopSongsProvider workshop = WorkshopSongsProvider([edited, other]);
      SimilarSongProvider prov = SimilarSongProvider.withIndex(_app(), workshop: workshop);
      expect(prov.matchesFor(edited), hasLength(1));

      workshop.remove(other);

      expect(prov.matchesFor(edited), isEmpty);
    });

    test('po edycji jednej piosenki odciski pozostałych nie liczą się od nowa', (){
      // Po tym poznajemy przyrostowość: indeks po zmianie trzyma te same
      // obiekty odcisków dla piosenek, których nikt nie ruszał.
      SongRaw a = song('o!_a', 'A', 'pierwszy własny tekst');
      SongRaw b = song('o!_b', 'B', 'drugi własny tekst');
      WorkshopSongsProvider workshop = WorkshopSongsProvider([a, b]);
      SimilarSongProvider prov = SimilarSongProvider.withIndex(_app(), workshop: workshop);

      prov.matchesFor(a);
      SongSimilarityProfile before = prov.workshopProfileOf(b);

      a.title = 'A zmienione';
      workshop.edited(a);
      prov.matchesFor(a);

      expect(prov.workshopProfileOf(b), same(before));
      expect(prov.workshopProfileOf(a).title, 'A zmienione');
    });

    test('zmiana w warsztacie daje znać słuchającym providera podobieństw', (){
      WorkshopSongsProvider workshop = WorkshopSongsProvider([]);
      SimilarSongProvider prov = SimilarSongProvider.withIndex(_app(), workshop: workshop);
      int notified = 0;
      prov.addListener(() => notified++);

      workshop.addOff(song('o!_a', 'A', 'tekst'));

      expect(notified, 1);
    });

  });

  group('pisanie:', (){

    testWidgets('w trakcie pisania poprzedni wynik, po chwili ciszy nowy', (tester) async {
      SimilarSongProvider slow = SimilarSongProvider.withIndex(
        published([song('o!_morze', 'Morze', _morze), song('o!_gory', 'Góry', _gory)]),
        settle: const Duration(milliseconds: 300),
      );
      int notified = 0;
      slow.addListener(() => notified++);

      SongRaw edited = song('o!_probe', 'Morze', 'zupełnie własny tekst bez wspólnych słów');
      expect(slow.matchesFor(edited).map((m) => m.id), ['o!_morze'], reason: 'pierwszy wynik od razu');

      edited.title = 'Góry';
      expect(slow.matchesFor(edited).map((m) => m.id), ['o!_morze'], reason: 'piszesz — jeszcze stary');
      await tester.pump(const Duration(milliseconds: 200));
      edited.title = 'Góry!';
      expect(slow.matchesFor(edited).map((m) => m.id), ['o!_morze'], reason: 'kolejny znak odsuwa przeliczenie');
      await tester.pump(const Duration(milliseconds: 200));
      expect(notified, 0);

      await tester.pump(const Duration(milliseconds: 150));
      expect(notified, 1, reason: 'po ciszy słuchacze dostają znać');
      expect(slow.matchesFor(edited).map((m) => m.id), ['o!_gory']);
      slow.dispose();
    });

  });

  group('podsumowania:', (){

    test('similarCountText odmienia po polsku', (){
      expect(similarCountText(1), '1 podobna piosenka');
      expect(similarCountText(2), '2 podobne piosenki');
      expect(similarCountText(5), '5 podobnych piosenek');
      expect(similarCountText(12), '12 podobnych piosenek');
      expect(similarCountText(22), '22 podobne piosenki');
    });

    test('similarSongsSummary: jedno — co i skąd; kilka — ile i najbliższe', (){
      SongRaw edited = song('o!_probe', 'Morze', _ognisko);
      List<SongMatch<Object>> got = prov.matchesFor(edited);
      expect(similarSongsSummary(got),
          '2 podobne piosenki — najbliżej „Płonie ognisko” w apce: ta sama piosenka, drobne różnice');
      expect(similarSongsSummary([got.last]),
          '„Morze” w apce: ten sam tytuł, inna treść');
    });

  });

  group('cały śpiewnik apki:', (){

    // To, co widać po zaimportowaniu `published_songs` do warsztatu: śpiewnik apki
    // z tego samego loadera, co na stronie, a każda piosenka na liście ma
    // na czerwono „ta sama piosenka, bez różnic” — w apce, nie w warsztacie.
    test('zaimportowany do warsztatu: każda piosenka jest już w apce, bez różnic', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final ByteData bytes = await rootBundle.load('packages/harcapp_core/assets/songs/published_songs.db');
      final Directory dir = Directory.systemTemp.createTempSync('similar_song_provider_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final asset = BundledDbAsset.fromBytes(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes), version: 'test');
      final repository = LocalSongRepository(
        published: DriftPublishedSongsStore.fromAsset(asset, path: '${dir.path}/songs.db'),
      );
      await repository.open();
      const pools = [SongPool.official, SongPool.hidden];
      SimilarityIndex<SongHeader> app = SimilarityIndex(await readPublishedSongs(repository, pools, publishedSongSimilarityEntry, slice: const Duration(days: 1)));
      // Ten sam śpiewnik drugi raz — jak po imporcie do warsztatu: inne
      // obiekty, ta sama treść.
      List<SongRaw> imported = await readPublishedSongs(repository, pools, SongRaw.fromApiRespMap, slice: const Duration(days: 1));
      await repository.close();
      SimilarSongProvider all = SimilarSongProvider.withIndex(app, workshop: WorkshopSongsProvider(imported));

      expect(app.length, imported.length);
      List<String> notInApp = [
        for(SongRaw song in imported)
          if(all.matchesFor(song).firstOrNull case final best
              when best?.source != MatchSource.published || best?.id != song.id || best?.level != MatchLevel.identical)
            '${song.id}: ${best?.detail}',
      ];
      expect(notInApp, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 2)));

  });

}
