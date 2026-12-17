import 'package:harcapp_core/comm_classes/text_utils.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_pool.dart';

/// Wspólne dopasowanie piosenki do frazy szukania — używane i przez listę
/// piosenek w lewym panelu, i przez okno wyboru piosenek do importu, żeby
/// „Szukaj” znaczyło wszędzie to samo.
///
/// Tak samo jak szukanie w śpiewniku: litery składane do ASCII
/// (`searchableWords`: "zolw" znajdzie "Żółw", "skal" — "Skål") i fraza
/// dopasowana po początku słów (`containsSearchPhrase`) — "odu" nie znajdzie
/// "Kraina lodu" w środku słowa, ale "kraina lo" tak. Pochodzenie też —
/// "Kraina lodu" znajdzie "Mam tę moc"; rodzaju pochodzenia nie szukamy.
///
/// Id ([withId]):
/// - fraza zaczynająca się od przedrostka puli (`o!_`, `oc!_`, np. wklejone
///   `o!_kacyk` albo samo `oc!_` — cała pula ukryta) szuka tylko po początku
///   id i tylko w tej puli, bez tytułów i pochodzenia;
/// - inna fraza szuka też po słowach id bez przedrostka puli — przedrostek
///   nie skleja się z pierwszym słowem, więc "ok" nie znajdzie `o!_kacyk`.
bool songMatchesPhrase(SongDraft song, String phrase, {bool withId = true}){
  if(withId && _startsWithPoolPrefix(phrase))
    return _matchesIdPrefix(song, phrase);

  return _matchesWords(song, searchableWords(phrase), withId);
}

/// Czy [phrase] zaczyna się od przedrostka puli (`o!_`, `oc!_`).
bool _startsWithPoolPrefix(String phrase) => !SongPool.ofId(phrase.trim().toLowerCase()).isOwn;

bool _matchesIdPrefix(SongDraft song, String phrase) =>
    song.id.toLowerCase().startsWith(phrase.trim().toLowerCase());

/// [searchable] - już złożone słowa frazy (niepuste).
bool _matchesWords(SongDraft song, String searchable, bool withId){
  if(containsSearchPhrase(searchableWords(song.title), searchable)) return true;
  if(song.origins.any((origin) => containsSearchPhrase(searchableWords(origin.value), searchable))) return true;
  if(withId && containsSearchPhrase(searchableWords(song.pool.withoutIdPrefix(song.id)), searchable)) return true;
  return false;
}

/// Szkice z [songs] pasujące do [phrase] ([songMatchesPhrase]), w ich
/// kolejności — filtr warsztatu w pamięci (szukanie w bazie śpiewnika to
/// `searchSongs` w `harcapp_core`). Fraza liczona raz dla całej listy. Pusta
/// fraza albo same znaki interpunkcyjne zwracają wszystkie piosenki (jak
/// `contributorsMatching` w aplikacji).
List<SongDraft> filterSongDrafts(Iterable<SongDraft> songs, String phrase, {bool withId = true}){
  if(withId && _startsWithPoolPrefix(phrase))
    return songs.where((song) => _matchesIdPrefix(song, phrase)).toList();

  final String searchable = searchableWords(phrase);
  if(searchable.isEmpty) return songs.toList();
  return songs.where((song) => _matchesWords(song, searchable, withId)).toList();
}
