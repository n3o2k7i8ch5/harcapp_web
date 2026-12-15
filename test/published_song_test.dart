import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_core/song_book/song_search.dart';
import 'package:harcapp_web/song_book/published_song.dart';
import 'package:harcapp_web/song_book/song_book_search_controller.dart';

Map _song(String title, {
  String text = 'Jedyny wers',
  String chords = 'a',
  List<String> hidTitles = const [],
  List<String> authors = const [],
  List<String> tags = const [],
}) => {
  'title': title,
  'hid_titles': hidTitles,
  'text_authors': authors,
  'tags': tags,
  'parts': [{'text': text, 'chords': chords, 'shift': false}],
};

/// Szukanie bazy śpiewnika w pamięci — te same reguły
/// ([SongSearchFields.match]; zgodność z bazą pilnuje test w `harcapp_core`).
Map<String, SongSearchMatch> _search(List<PublishedSong> songs, String phrase) => {
  for(final song in songs)
    if(SongSearchFields.of(song.header, song.content).match(searchableString(phrase)) case final match?)
      song.id: match,
};

void main(){

  setUp(() => ShaPref.setCustomMethodsWithMap({})); // Transpozycja w ShaPref.

  group('PublishedSong.fromSongMap', (){

    final PublishedSong song = PublishedSong.fromSongMap('o!_ognisko', {
      'title': 'Płonie ognisko',
      'hid_titles': ['Ognisko w lesie'],
      'text_authors': ['Autor'],
      'composers': ['Kompozytor'],
      'performers': ['Wykonawca'],
      'tags': ['ognisko'],
      'yt_video_id': 'abc',
      'parts': [{'text': 'Płonie ognisko\ni szumią knieje', 'chords': 'a C\nG a', 'shift': false}],
    });

    test('nagłówek i treść z mapy', (){
      expect(song.id, 'o!_ognisko');
      expect(song.slug, 'ognisko');
      expect(song.header.pool, SongPool.official);
      expect(song.header.title, 'Płonie ognisko');
      expect(song.header.performers, ['Wykonawca']);
      expect(song.header.tags, ['ognisko']);
      expect(song.header.youtubeVideoId, 'abc');
      expect(song.header.hasChords, isTrue);

      expect(song.content.text, 'Płonie ognisko\ni szumią knieje');
      expect(song.content.chords, 'a C\nG a');
      expect(song.content.authors, ['Autor']);
      expect(song.content.composers, ['Kompozytor']);
      expect(song.content.hidTitles, ['Ognisko w lesie']);
    });

    test('bez oceny; chwyty przesunięte o zapamiętaną transpozycję', (){
      expect(song.rate, isNull);
      expect(song.reading.chords, 'a C\nG a');
      song.shiftChordsUp();
      expect(song.chordShift, 1);
      expect(song.reading.chords, 'b Cis\nGis b');
    });

    test('bez tytułu to nie piosenka', (){
      expect(() => PublishedSong.fromSongMap('o!_x', {'parts': []}), throwsA(anything));
    });

  });

  group('SongBookSearchController', (){

    late List<PublishedSong> songs;
    late SongBookSearchController controller;
    List<String> results() => [for(final song in controller.results) song.id];

    setUp((){
      songs = [
        PublishedSong.fromSongMap('o!_a', _song('Znowu ognisko', tags: ['ognisko'])),
        PublishedSong.fromSongMap('o!_b', _song('Jesień', text: 'Przy ognisku siedzimy', tags: ['ognisko'])),
        PublishedSong.fromSongMap('o!_c', _song('Ognisko', tags: ['religijne'])),
        PublishedSong.fromSongMap('o!_d', _song('Ballada', authors: ['Jan Ognisko'])),
        PublishedSong.fromSongMap('o!_e', _song('Inna', hidTitles: ['Ognisko nocą'], tags: ['ognisko'])),
        PublishedSong.fromSongMap('o!_f', _song('Cisza')),
      ];
      controller = SongBookSearchController(songs, search: (phrase) async => _search(songs, phrase));
      addTearDown(controller.dispose);
    });

    test('bez frazy i tagów — cały śpiewnik', (){
      expect(results(), ['o!_a', 'o!_b', 'o!_c', 'o!_d', 'o!_e', 'o!_f']);
    });

    test('najpierw początek tytułu, potem tytuł, autorzy, słowa; w grupie — kolejność śpiewnika', () async {
      await controller.setPhrase('ognisk');
      expect(results(), ['o!_c', 'o!_e', 'o!_a', 'o!_d', 'o!_b']);
    });

    test('tagi zawężają wyniki frazy', () async {
      await controller.setPhrase('ognisk');
      await controller.toggleTag('ognisko');
      expect(results(), ['o!_e', 'o!_a', 'o!_b']);
    });

    test('sam tag — w kolejności śpiewnika', () async {
      await controller.showTag('ognisko');
      expect(results(), ['o!_a', 'o!_b', 'o!_e']);
    });

    test('wynik starszego szukania, które skończyło się później, przepada', () async {
      final Completer<Map<String, SongSearchMatch>> slow = Completer();
      final controller = SongBookSearchController(songs,
          search: (phrase) => phrase == 'cisza'? slow.future: Future.value(_search(songs, phrase)));
      addTearDown(controller.dispose);

      final Future<void> first = controller.setPhrase('cisza');
      await controller.setPhrase('ballada');
      slow.complete(_search(songs, 'cisza'));
      await first;
      expect([for(final song in controller.results) song.id], ['o!_d']);
    });

  });

}
