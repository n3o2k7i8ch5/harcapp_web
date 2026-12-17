import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_origin.dart';
import 'package:harcapp_web/songs/utils/song_search.dart';

void main(){

  // Id nieprzejrzyste: litery fraz nie mogą się znaleźć w id, więc test pada,
  // gdy tytuł i pochodzenie nie są składane jak w szukaniu w śpiewniku.
  SongDraft songOf(String title, [List<SongOrigin> origins = const []]) =>
      SongDraft.empty(id: 'id-x')..title = title..origins = origins;

  bool matches(SongDraft song, String phrase) => songMatchesPhrase(song, phrase, withId: false);

  final mamTeMoc = songOf('Mam tę moc', const [SongOrigin(SongOriginType.animation, 'Kraina lodu')]);

  test('po tytule i po pochodzeniu, bez ogonków', (){
    expect(matches(mamTeMoc, 'mam te'), isTrue);
    expect(matches(mamTeMoc, 'kraina lodu'), isTrue);
    expect(matches(mamTeMoc, 'Shrek'), isFalse);
  });

  test('rodzaju pochodzenia nie szukamy — „bajki” to nie nazwa', (){
    expect(matches(mamTeMoc, 'z bajki'), isFalse);
  });

  test('polskie znaki i wielkość liter jak w szukaniu w śpiewniku', (){
    final zolw = songOf('Żółw');
    final lodz = songOf('Piosenka o Łodzi: Łódź');
    expect(matches(zolw, 'zolw'), isTrue);
    expect(matches(zolw, 'ŻÓŁW'), isTrue);
    expect(matches(lodz, 'lodz'), isTrue);
    expect(matches(lodz, 'o lodzi'), isTrue);
    expect(matches(zolw, 'lodz'), isFalse);
  });

  test('litery spoza polskiego składane tak samo w tytule, pochodzeniu i frazie', (){
    expect(matches(songOf('Skål'), 'skal'), isTrue);
    expect(matches(songOf('Skal'), 'SKÅL'), isTrue);
    expect(matches(songOf('Skål'), 'Skål'), isTrue);
    expect(matches(songOf('Straße'), 'strasse'), isTrue);
    expect(matches(songOf('Strasse'), 'straße'), isTrue);
    expect(matches(songOf('Bjørn'), 'bjorn'), isTrue);
    expect(matches(songOf('Don\'t stop'), 'dont'), isTrue);
    final fromNorway = songOf('X', const [SongOrigin(SongOriginType.film, 'Frøken Åse')]);
    expect(matches(fromNorway, 'froken ase'), isTrue);
    expect(matches(fromNorway, 'FRØKEN'), isTrue);
  });

  test('po początku słowa, nie w jego środku i nie ponad spacjami', (){
    expect(matches(songOf('Żółw Łódź'), 'lodz'), isTrue);
    expect(matches(songOf('Żółw Łódź'), 'zolw lo'), isTrue);
    expect(matches(songOf('Żółw Łódź'), 'olw'), isFalse);
    expect(matches(songOf('Żółw Łódź'), 'zolwlodz'), isFalse);
    expect(matches(mamTeMoc, 'lodu'), isTrue);
    expect(matches(mamTeMoc, 'odu'), isFalse);
  });

  test('pusta fraza albo same znaki interpunkcyjne — wszystko pasuje', (){
    expect(matches(mamTeMoc, ''), isTrue);
    expect(matches(mamTeMoc, ' :- '), isTrue);
  });

  group('id', (){

    final kacyk = SongDraft.empty(id: 'o!_kacyk')..title = 'Zupełnie inny tytuł';
    final hidden = SongDraft.empty(id: 'oc!_alone')..title = 'Zupełnie inny tytuł';
    final dreaming = SongDraft.empty(id: 'o!_california_dreaming@mamas')..title = 'X';

    test('po słowach id bez przedrostka puli', (){
      expect(songMatchesPhrase(kacyk, 'kacyk'), isTrue);
      expect(songMatchesPhrase(dreaming, 'california'), isTrue);
      expect(songMatchesPhrase(dreaming, 'dreaming'), isTrue);
      expect(songMatchesPhrase(dreaming, 'california dreaming'), isTrue);
      expect(songMatchesPhrase(dreaming, 'mamas'), isTrue);
      expect(songMatchesPhrase(kacyk, 'acyk'), isFalse);
    });

    test('przedrostek puli nie skleja się z pierwszym słowem', (){
      expect(songMatchesPhrase(kacyk, 'ok'), isFalse);
      expect(songMatchesPhrase(kacyk, 'oka'), isFalse);
      expect(songMatchesPhrase(hidden, 'ocal'), isFalse);
      expect(songMatchesPhrase(dreaming, 'ocal'), isFalse);
      expect(songMatchesPhrase(kacyk, 'o'), isFalse);
      expect(songMatchesPhrase(hidden, 'oc'), isFalse);
    });

    test('całe id lub sam przedrostek puli', (){
      expect(songMatchesPhrase(kacyk, 'o!_kacyk'), isTrue);
      expect(songMatchesPhrase(kacyk, 'o!_kac'), isTrue);
      expect(songMatchesPhrase(kacyk, 'o!_'), isTrue);
      expect(songMatchesPhrase(hidden, 'o!_'), isFalse);
      expect(songMatchesPhrase(hidden, 'oc!_'), isTrue);
      expect(songMatchesPhrase(kacyk, 'oc!_'), isFalse);
      expect(songMatchesPhrase(kacyk, 'o!_kadryl'), isFalse);
    });

    test('przedrostek puli szuka tylko po id w tej puli', (){
      final ocalenie = SongDraft.empty(id: 'o!_ocalenie')..title = 'Ocalenie';
      final okopy = SongDraft.empty(id: 'oc!_1944_w_okopie')..title = 'Okopy';
      final matura = SongDraft.empty(id: 'o!_ballada_o_maturze')..title = 'Ballada o maturze';
      final own = SongDraft.empty(id: '3f2b9c1e-own')..title = 'Ognisko';
      expect(songMatchesPhrase(ocalenie, 'oc!_'), isFalse);
      expect(songMatchesPhrase(okopy, 'o!_'), isFalse);
      expect(songMatchesPhrase(own, 'o!_'), isFalse);
      expect(songMatchesPhrase(matura, 'o!_m'), isFalse);
      expect(songMatchesPhrase(okopy, 'oc!_1944'), isTrue);
      expect(songMatchesPhrase(SongDraft.empty(id: 'o!_kingston_town@ub40')..title = 'X', 'o!_kingston_town@ub4'), isTrue);
    });

    test('przedrostek puli: wielkość liter i spacje bez znaczenia', (){
      expect(songMatchesPhrase(kacyk, 'O!_KACYK'), isTrue);
      expect(songMatchesPhrase(hidden, ' OC!_ '), isTrue);
    });

    test('niepełny przedrostek puli szuka jak zwykła fraza', (){
      expect(songMatchesPhrase(kacyk, 'o!'), isFalse);
      expect(songMatchesPhrase(hidden, 'oc!'), isFalse);
      expect(songMatchesPhrase(SongDraft.empty(id: 'o!_x')..title = 'Ocean', 'oc!'), isTrue);
    });

    test('filterSongDrafts: filtruje, zachowuje kolejność, słowa w id puli własnej', (){
      final own = SongDraft.empty(id: '3f2b9c1e-own')..title = 'Ognisko';
      final other = SongDraft.empty(id: 'a1-b2')..title = 'Inna';
      final all = [other, own, kacyk, hidden];

      expect(filterSongDrafts(all, '3f2b9c1e'), [own]);
      expect(filterSongDrafts(all, 'own'), [own]);
      expect(filterSongDrafts(all, 'f2b'), isEmpty);
      expect(filterSongDrafts(all, 'own', withId: false), isEmpty);
      expect(filterSongDrafts(all, 'kacyk'), [kacyk]);
      expect(filterSongDrafts(all, 'oc!_'), [hidden]);
      expect(filterSongDrafts(all, ''), all);
      expect(filterSongDrafts(all, ' :- '), all);
    });

    test('withId: false pomija id', (){
      expect(songMatchesPhrase(kacyk, 'kacyk', withId: false), isFalse);
      expect(songMatchesPhrase(kacyk, 'o!_', withId: false), isFalse);
    });

  });

}
