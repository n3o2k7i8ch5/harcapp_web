import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/published_songs/published_songs_store.dart';
import 'package:harcapp_core/song_book/repository/local_song_repository.dart';
import 'package:harcapp_core/song_book/repository/song_repository.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';

/// Co tyle strona oddaje wątek przy wczytywaniu śpiewnika — na webie
/// `compute` nie ma osobnego wątku, więc długie wczytywanie idzie kawałkami.
const Duration loadSlice = Duration(milliseconds: 12);

/// Piosenka śpiewnika apki: mapa z pliku (jak w `.hrcpsng`) — dla
/// czytelników — i [SongRaw] z niej — dla porównań w warsztacie.
typedef PublishedSongData = ({Map map, SongRaw raw});

/// Piosenki śpiewnika apki z [repository]: oficjalne i niejawne, w kolejności
/// śpiewnika, zdekodowane raz — dla czytelników i dla porównań w warsztacie.
/// Zepsuta pojedyncza piosenka wypada, reszta zostaje.
Future<List<PublishedSongData>> readPublishedSongs(SongRepository repository, {Duration slice = loadSlice}) async {
  final List<PublishedSongData> songs = [];
  final Stopwatch sw = Stopwatch()..start();
  for(final SongPool pool in const [SongPool.official, SongPool.hidden]){
    final Map<String, String> codes = await repository.allCodes(pool);
    // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
    // klamer z `await` w środku po pierwszym obrocie.
    for(final MapEntry(key: id, value: code) in codes.entries){
      final PublishedSongData? song = _songDataOf(id, code);
      if(song != null) songs.add(song);
      if(sw.elapsed >= slice){
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
  }
  return songs;
}

PublishedSongData? _songDataOf(String id, String code){
  try {
    final Map map = jsonDecode(code);
    return (map: map, raw: SongRaw.fromApiRespMap(id, map));
  } on Object catch(e, s){
    debugPrint('Pominięto piosenkę $id: $e\n$s');
    return null;
  }
}

Future<List<PublishedSongData>>? _publishedSongs;

/// Śpiewnik apki dla całej strony: plik bazy z assetów `harcapp_core`
/// otwarty w pamięci przeglądarki. Wczytywany raz, przy pierwszym użyciu;
/// nieudane wczytanie da się ponowić.
Future<List<PublishedSongData>> _cachedPublishedSongs() => _publishedSongs ??= () async {
  try {
    final SongRepository repository = LocalSongRepository(
      published: DriftPublishedSongsStore.bundled(),
    );
    await repository.open();
    try {
      return await readPublishedSongs(repository);
    } finally {
      // Strona trzyma cały śpiewnik u siebie — połączenie nie jest już
      // potrzebne.
      await repository.close();
    }
  } on Object {
    _publishedSongs = null;
    rethrow;
  }
}();

/// Piosenki śpiewnika apki (oficjalne i niejawne) — śpiewnik dla czytelników
/// czyta je stąd.
Future<List<PublishedSongData>> loadPublishedSongs() => _cachedPublishedSongs();

/// Cały śpiewnik jako indeks do porównań. Indeks dochodzi w tle (do tego
/// czasu `SimilarSongProvider.loaded` jest `false`).
Future<SimilarityIndex<SongRaw>> loadPublishedSongsSimilarityIndex() async =>
    SimilarityIndex.inSlices([for(final song in await _cachedPublishedSongs()) song.raw], slice: loadSlice);
