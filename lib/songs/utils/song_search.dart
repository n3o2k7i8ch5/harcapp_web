import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_pool.dart';

/// Wspólne dopasowanie piosenki do frazy szukania - używane i przez listę
/// piosenek w lewym panelu, i przez okno wyboru piosenek do importu, żeby
/// "Szukaj" znaczyło wszędzie to samo.
///
/// Tak samo jak szukanie w śpiewniku: litery składane do ASCII
/// (`searchableWords`: "zolw" znajdzie "Żółw", "skal" - "Skål") i fraza
/// dopasowana po początku słów (`containsSearchPhrase`) - "lodu" nie znajdzie
/// "Kraina lodu" w środku słowa, ale "kraina lo" tak. Pochodzenie też -
/// "Kraina lodu" znajdzie "Mam tę moc"; rodzaju pochodzenia nie szukamy.
///
/// Id ([withId]) szukamy na dwa sposoby: po słowach id bez przedrostka puli
/// (`o!_`, `oc!_`) - przedrostek nie skleja się z pierwszym słowem, więc "ok"
/// nie znajdzie `o!_kacyk` - oraz po początku całego id, gdy fraza
/// zaczyna się od przedrostka puli: wklejone `o!_kacyk` albo samo `oc!_`
/// (cała pula ukryta) też działa.
bool songMatchesPhrase(SongRaw song, String phrase, {bool withId = true}){
  final String searchable = searchableWords(phrase);
  if(searchable.isEmpty) return true;

  if(containsSearchPhrase(searchableWords(song.title), searchable)) return true;
  if(song.origins.any((origin) => containsSearchPhrase(searchableWords(origin.value), searchable))) return true;
  if(withId && _idMatches(song.id, phrase, searchable)) return true;

  return false;
}

bool _idMatches(String id, String phrase, String searchable){
  final SongPool pool = SongPool.ofId(id);
  // Pełne id (z przedrostkiem puli) dopasowujemy tylko, gdy fraza go zawiera -
  // inaczej samo "o" czy "oc" łapałoby każde id z przedrostkiem.
  final String lowerPhrase = phrase.trim().toLowerCase();
  if(!pool.isOwn && lowerPhrase.startsWith(pool.idPrefix) && id.toLowerCase().startsWith(lowerPhrase)) return true;
  return containsSearchPhrase(searchableWords(pool.withoutIdPrefix(id)), searchable);
}

List<SongRaw> searchSongs(Iterable<SongRaw> songs, String phrase, {bool withId = true}) =>
    songs.where((song) => songMatchesPhrase(song, phrase, withId: withId)).toList();
