import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/song_book/repository/tmp_in_memory_song_repository.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';

/// Co tyle strona oddaje wątek przy wczytywaniu śpiewnika — na webie
/// `compute` nie ma osobnego wątku, więc długie wczytywanie idzie kawałkami.
const Duration loadSlice = Duration(milliseconds: 12);

/// Śpiewnik apki — ten sam plik, który apka ma w assetach.
const String appSongsAsset = 'packages/harcapp_core/assets/songs/all_songs.hrcpsng';

/// Dane śpiewnika z treści pliku, wczytywane kawałkami
/// ([TmpSongBookData.parseInSlices]) — strona żyje, dane dochodzą w tle.
/// Słów do szukania nie liczy: strona szuka w tekstach śpiewnika sama.
Future<TmpSongBookData> songBookDataFrom(String allSongsCode, {Duration slice = loadSlice}) =>
    TmpSongBookData.parseInSlices(allSongsCode, withSearchableTexts: false, slice: slice);

/// Śpiewnik apki: piosenki oficjalne i niejawne, w kolejności śpiewnika,
/// zdekodowane raz — dla czytelników i dla porównań w warsztacie. Do tego
/// id, które się w pliku powtarzają (`jsonDecode` z powtórzonego klucza
/// zostawia po cichu ostatni wpis).
class _AppSongBook{
  final List<SongRaw> songs;
  final List<String> duplicateIds;
  const _AppSongBook(this.songs, this.duplicateIds);
}

Future<_AppSongBook> _openAppSongBook(String allSongsCode, {Duration slice = loadSlice}) async {
  final SongRepository repository = TmpInMemorySongRepository(
    loadBook: () => songBookDataFrom(allSongsCode, slice: slice),
  );
  await repository.open();

  final List<SongRaw> songs = [];
  final Stopwatch sw = Stopwatch()..start();
  // Płaska pętla z klamrami: DDC (web w trybie debug) kończy `for-in` bez
  // klamer z `await` w środku po pierwszym obrocie.
  for(final SongHeader header in [...repository.headers(SongPool.official), ...repository.headers(SongPool.conf)]){
    final SongRaw? song = await _songRawOf(repository, header.id);
    if(song != null) songs.add(song);
    if(sw.elapsed >= slice){
      await Future<void>.delayed(Duration.zero);
      sw.reset();
    }
  }

  return _AppSongBook(songs, hrcpsngDuplicateIds(allSongsCode));
}

/// Pełna piosenka z [repository] — `null`, gdy jej nie ma albo jest zepsuta.
Future<SongRaw?> _songRawOf(SongRepository repository, String id) async {
  final String? code = await repository.code(id);
  if(code == null) return null;
  try {
    return SongRaw.fromApiRespMap(id, jsonDecode(code));
  } on Object catch(e, s){
    debugPrint('Pominięto piosenkę $id: $e\n$s');
    return null;
  }
}

Future<_AppSongBook>? _appSongBook;

/// Śpiewnik apki dla całej strony, z assetów. Otwierany raz, przy pierwszym
/// użyciu; nieudane otwarcie da się ponowić.
Future<_AppSongBook> _webSongBook() => _appSongBook ??= () async {
  try {
    return await _openAppSongBook(await rootBundle.loadString(appSongsAsset));
  } on Object {
    _appSongBook = null;
    rethrow;
  }
}();

/// Piosenki śpiewnika apki (oficjalne i niejawne) — śpiewnik dla czytelników
/// czyta je stąd, nawet gdy w pliku są zdublowane id.
Future<List<SongRaw>> loadAppSongs() async => (await _webSongBook()).songs;

/// Cały śpiewnik jako indeks do porównań.
///
/// Indeks dochodzi w tle (do tego czasu `SimilarSongProvider.loaded` jest
/// `false`). Zepsuta pojedyncza piosenka nie wywala indeksu. Zdublowane id
/// wywalają — [HrcpsngDuplicateIdError]: porównania na niepełnym śpiewniku
/// by kłamały.
Future<SongIndex<SongRaw>> loadAppSongIndex() async => _appSongIndexOf(await _webSongBook());

/// [loadAppSongIndex] z treści pliku.
Future<SongIndex<SongRaw>> appSongIndexFrom(String allSongsCode, {Duration slice = loadSlice}) async =>
    _appSongIndexOf(await _openAppSongBook(allSongsCode, slice: slice), slice: slice);

Future<SongIndex<SongRaw>> _appSongIndexOf(_AppSongBook book, {Duration slice = loadSlice}) {
  if(book.duplicateIds.isNotEmpty) throw HrcpsngDuplicateIdError(book.duplicateIds);
  return SongIndex.inSlices(book.songs, slice: slice);
}
