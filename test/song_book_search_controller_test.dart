import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_search.dart';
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
Map<String, SongSearchMatch> _match(List<Song> songs, String phrase) => {
  for(final song in songs)
    if(SongSearchFields.of(song).match(searchableWords(phrase)) case final match?)
      song.id: match,
};

SongListSearch _inMemorySearch(List<Song> songs) =>
    (headers, phrase, {where}) => searchSongsIn(
      headers,
      phrase: phrase,
      matchInStore: (p) async => _match(songs, p),
      where: where,
    );

List<SongHeader> _headers(List<Song> songs) => [for(final song in songs) song.header];

void main(){

  group('SongBookSearchController', (){

    late List<Song> songs;
    late SongBookSearchController controller;
    List<String> results() => [for(final song in controller.results) song.id];

    setUp((){
      songs = [
        Song.fromMap('o!_a', _song('Znowu ognisko', tags: ['ognisko'])),
        Song.fromMap('o!_b', _song('Jesień', text: 'Przy ognisku siedzimy', tags: ['ognisko'])),
        Song.fromMap('o!_c', _song('Ognisko', tags: ['religijne'])),
        Song.fromMap('o!_d', _song('Ballada', authors: ['Jan Ognisko'])),
        Song.fromMap('o!_e', _song('Inna', hidTitles: ['Ognisko nocą'], tags: ['ognisko'])),
        Song.fromMap('o!_f', _song('Cisza')),
      ];
      controller = SongBookSearchController(_headers(songs), search: _inMemorySearch(songs));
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
      final controller = SongBookSearchController(
        _headers(songs),
        search: (headers, phrase, {where}) => searchSongsIn(
          headers,
          phrase: phrase,
          matchInStore: (p) => p == 'cisza'? slow.future: Future.value(_match(songs, p)),
          where: where,
        ),
      );
      addTearDown(controller.dispose);

      final Future<void> first = controller.setPhrase('cisza');
      await controller.setPhrase('ballada');
      slow.complete(_match(songs, 'cisza'));
      await first;
      expect([for(final song in controller.results) song.id], ['o!_d']);
    });

  });

}
