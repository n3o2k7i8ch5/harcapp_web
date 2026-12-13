import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/song_book/repository/memory_song_repository.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';

/// Wrzuca piosenkę do indeksu pod jej tytułem i pod każdym tytułem ukrytym.
void _indexSong(Map<String, List<SongRaw>> songsMap, String songId, Map songMap){
  SongRaw song = SongRaw.fromApiRespMap(songId, songMap);

  for(String title in [song.title, ...song.hidTitles]){
    String key = searchableString(title);
    if(!songsMap.containsKey(key)) songsMap[key] = [];
    songsMap[key]!.add(song);
  }
}

Map<String, List<SongRaw>> decodeSongs(String allSongsCode) {

  Map allSongsJSONMap = jsonDecode(allSongsCode);

  Map<String, List<SongRaw>> songsMap = {};

  for(String section in const ['official', 'conf'])
    for(String songId in allSongsJSONMap[section].keys)
      try {
        _indexSong(songsMap, songId, allSongsJSONMap[section][songId]['song']);
      } on Error catch(e, s){
        // Pojedyncza zepsuta piosenka nie może wywalić całego indeksu, ale
        // niech chociaż zostawi ślad - inaczej znika bez śladu.
        debugPrint('Pominięto piosenkę $section/$songId: $e\n$s');
      }

  return songsMap;

}

/// Śpiewnik apki — ten sam plik, który apka ma w assetach.
const String appSongsAsset = 'packages/harcapp_core/assets/songs/all_songs.hrcpsng';

/// Dane śpiewnika z treści pliku. Zdublowane id wywalają:
/// [HrcpsngDuplicateIdError] — `jsonDecode` z powtórzonego klucza zostawia
/// po cichu ostatni wpis, a lepiej się nie wczytać, niż zgubić piosenkę.
///
/// Na webie `compute` nie ma osobnego wątku, więc odczyt oddaje wątek co
/// [slice] ([SongBookData.parseInSlices]) — strona żyje, dane dochodzą w tle.
Future<SongBookData> songBookDataFrom(String allSongsCode, {Duration slice = const Duration(milliseconds: 12)}) async {
  final duplicates = hrcpsngDuplicateIds(allSongsCode);
  if(duplicates.isNotEmpty) throw HrcpsngDuplicateIdError(duplicates);
  return SongBookData.parseInSlices(allSongsCode, slice: slice);
}

/// Piosenki śpiewnika apki dla całej strony — warsztat i śpiewnik czytają
/// je stąd. Otwierane przy pierwszym użyciu ([openWebSongRepository]).
final SongRepository webSongRepository = MemorySongRepository(
  loadBook: () async => songBookDataFrom(await rootBundle.loadString(appSongsAsset)),
);

Future<void>? _opening;

/// Otwiera [webSongRepository] raz; kolejni wołający czekają na to samo.
Future<SongRepository> openWebSongRepository() async {
  await (_opening ??= webSongRepository.open());
  return webSongRepository;
}

/// Cały śpiewnik jako indeks do porównań.
///
/// Co kilkanaście milisekund oddajemy wątek (patrz [songBookDataFrom]):
/// indeks dochodzi w tle (do tego czasu `SimilarSongProvider.loaded` jest
/// `false`). Zepsuta pojedyncza piosenka nie wywala indeksu.
Future<SongIndex<SongRaw>> loadAppSongIndex() async =>
    appSongIndexOf(await openWebSongRepository());

/// [loadAppSongIndex] z treści pliku.
Future<SongIndex<SongRaw>> appSongIndexFrom(String allSongsCode, {Duration slice = const Duration(milliseconds: 12)}) async {
  final SongRepository repository = MemorySongRepository(
    loadBook: () => songBookDataFrom(allSongsCode, slice: slice),
  );
  await repository.open();
  return appSongIndexOf(repository, slice: slice);
}

/// Indeks do porównań z piosenek [repository] (oficjalnych i niejawnych).
Future<SongIndex<SongRaw>> appSongIndexOf(SongRepository repository, {Duration slice = const Duration(milliseconds: 12)}) async {
  final List<SongSummary> summaries = [
    ...repository.summaries(SongPool.official),
    ...repository.summaries(SongPool.conf),
  ];

  List<SongRaw> songs = [];
  Stopwatch sw = Stopwatch()..start();
  // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
  // klamer z `await` w środku po pierwszym obrocie.
  for(final SongSummary summary in summaries){
    final SongRaw? song = await songRawOf(repository, summary.id);
    if(song != null) songs.add(song);
    if(sw.elapsed >= slice){
      await Future<void>.delayed(Duration.zero);
      sw.reset();
    }
  }

  return SongIndex.inSlices(songs, slice: slice);
}

/// Pełna piosenka z [repository] — `null`, gdy jej nie ma albo jest zepsuta.
Future<SongRaw?> songRawOf(SongRepository repository, String id) async {
  final String? code = await repository.code(id);
  if(code == null) return null;
  try {
    return SongRaw.fromApiRespMap(id, jsonDecode(code));
  } on Error catch(e, s){
    debugPrint('Pominięto piosenkę $id: $e\n$s');
    return null;
  }
}
