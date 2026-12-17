import 'package:flutter/widgets.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_core/song_book/song_search.dart';

/// Stan wyszukiwania w spisie treści: fraza i zaznaczone tagi. Trzyma go
/// strona, nie sam spis — żeby kliknięcie autora czy tagu w otwartej
/// piosence mogło spis przefiltrować (jak w apce).
///
/// Frazę sprawdza [search] (baza śpiewnika, jak w apce), wynik daje
/// [selectSongs] — tak samo jak w apce ([LatestSongSearch]: wynik szukania,
/// które w międzyczasie zastąpiło nowe, przepada).
class SongBookSearchController extends ChangeNotifier{

  final List<SongHeader> songs;
  /// Piosenki pasujące do frazy: id → jak pasuje.
  final Future<Map<String, SongSearchMatch>> Function(String phrase) search;
  final TextEditingController textController = TextEditingController();

  List<String> _checkedTags = [];
  List<String> get checkedTags => List.unmodifiable(_checkedTags);

  late List<SongHeader> _results = songs;
  List<SongHeader> get results => _results;

  SongBookSearchController(this.songs, {required this.search});

  late final LatestSongSearch _search = LatestSongSearch(search);

  String get phrase => textController.text;

  bool get isEmpty => phrase.isEmpty && _checkedTags.isEmpty;
  bool get isNotEmpty => !isEmpty;

  /// Fraza wpisana ręcznie — pole tekstowe już ją ma.
  Future<void> onPhraseChanged() => _run();

  /// Fraza z zewnątrz (np. kliknięty autor): wpisuje ją też do pola.
  Future<void> setPhrase(String phrase){
    textController.text = phrase;
    _checkedTags = [];
    return _run();
  }

  Future<void> toggleTag(String tag){
    if(!_checkedTags.remove(tag)) _checkedTags = [..._checkedTags, tag]..sort();
    else _checkedTags = [..._checkedTags];
    return _run();
  }

  /// Tylko ten jeden tag, bez frazy (np. kliknięty tag w piosence).
  Future<void> showTag(String tag){
    textController.text = '';
    _checkedTags = [tag];
    return _run();
  }

  Future<void> clear(){
    textController.text = '';
    _checkedTags = [];
    return _run();
  }

  Future<void> _run(){
    final List<String> checkedTags = _checkedTags;
    return _search.run(phrase, (hits, _){
      _results = selectSongs(
        songs,
        hits,
        filter: checkedTags.isEmpty? null: (song) => songHasTags(song, checkedTags),
      );
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _search.cancel(); // trwające szukanie nie trafi już do nikogo
    textController.dispose();
    super.dispose();
  }

}
