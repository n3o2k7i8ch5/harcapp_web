import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_pool.dart';

/// Wspólne dopasowanie piosenki do frazy szukania - używane i przez listę
/// piosenek w lewym panelu, i przez okno wyboru piosenek do importu, żeby
/// "Szukaj" znaczyło wszędzie to samo.
///
/// Tak samo jak szukanie w śpiewniku: litery składane do ASCII
/// (`searchableWords`: "zolw" znajdzie "Żółw", "skal" - "Skål") i fraza
/// dopasowana po początku słów (`containsSearchPhrase`) - "odu" nie znajdzie
/// "Kraina lodu" w środku słowa, ale "kraina lo" tak. Pochodzenie też -
/// "Kraina lodu" znajdzie "Mam tę moc"; rodzaju pochodzenia nie szukamy.
///
/// Id ([withId]):
/// - fraza zaczynająca się od przedrostka puli (`o!_`, `oc!_`, np. wklejone
///   `o!_kacyk` albo samo `oc!_` - cała pula ukryta) szuka tylko po początku
///   id i tylko w tej puli, bez tytułów i pochodzenia;
/// - inna fraza szuka też po słowach id bez przedrostka puli - przedrostek
///   nie skleja się z pierwszym słowem, więc "ok" nie znajdzie `o!_kacyk`.
bool songMatchesPhrase(SongRaw song, String phrase, {bool withId = true}){
  if(withId && _idPrefixPool(phrase) != null)
    return song.id.toLowerCase().startsWith(phrase.trim().toLowerCase());

  final String searchable = searchableWords(phrase);
  if(searchable.isEmpty) return true;

  if(containsSearchPhrase(searchableWords(song.title), searchable)) return true;
  if(song.origins.any((origin) => containsSearchPhrase(searchableWords(origin.value), searchable))) return true;
  if(withId){
    final SongPool pool = SongPool.ofId(song.id);
    if(containsSearchPhrase(searchableWords(pool.withoutIdPrefix(song.id)), searchable)) return true;
  }

  return false;
}

/// Pula, której przedrostkiem id zaczyna się [phrase]; `null` - żadna.
SongPool? _idPrefixPool(String phrase){
  final SongPool pool = SongPool.ofId(phrase.trim().toLowerCase());
  return pool.isOwn? null: pool;
}

List<SongRaw> searchSongs(Iterable<SongRaw> songs, String phrase, {bool withId = true}) =>
    songs.where((song) => songMatchesPhrase(song, phrase, withId: withId)).toList();
