import 'package:flutter/material.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_web/songs/providers/workshop_songs_provider.dart';
import 'package:harcapp_web/songs/utils/song_search.dart';
import 'package:provider/provider.dart';

export 'package:harcapp_web/songs/providers/similar_song_provider.dart';
export 'package:harcapp_web/songs/providers/workshop_songs_provider.dart';

class BindTitleFileNameProvider extends ChangeNotifier{

  static BindTitleFileNameProvider of(BuildContext context) => Provider.of<BindTitleFileNameProvider>(context, listen: false);

  static const bool DEF_VAL = true;

  late bool _bindTitle;
  late bool _bindPerformer;

  BindTitleFileNameProvider(){
    _bindTitle = DEF_VAL;
    _bindPerformer = DEF_VAL;
  }

  bool get bindTitle => _bindTitle;
  set bindTitle(bool value){
    _bindTitle = value;
    notifyListeners();
  }

  bool get bindPerformer => _bindPerformer;
  set bindPerformer(bool value){
    _bindPerformer = value;
    notifyListeners();
  }

  void setSetBasedOnSong(SongDraft song){
    bindTitle = song.id.split('@')[0] == song.idFromTitle(withPerformer: false);

    bindPerformer = song.id == song.idFromTitle(withPerformer: true);
    notifyListeners();
  }

}

/// Id piosenek warsztatu, z którymi nie da się zapisać pliku: powtórzone
/// i takie, których przedrostek nie zgadza się z przełącznikiem oficjalna/
/// niejawna (albo go nie ma) — w pliku folder wynika z przedrostka. Liczone
/// od nowa przy każdej zmianie warsztatu ([WorkshopSongsProvider]), więc nikt
/// nie musi o nie prosić.
class SongIdErrProvider extends ChangeNotifier{

  static SongIdErrProvider of(BuildContext context) => Provider.of<SongIdErrProvider>(context, listen: false);
  static notify_(BuildContext context) => of(context).notify();

  final WorkshopSongsProvider _workshop;

  final Map<String, List<SongDraft>> _map = {};
  final List<SongDraft> _poolErrs = [];

  SongIdErrProvider(this._workshop){
    _check();
    _workshop.addListener(_onWorkshopChanged);
  }

  void _onWorkshopChanged(){
    _check();
    notifyListeners();
  }

  @override
  void dispose(){
    _workshop.removeListener(_onWorkshopChanged);
    super.dispose();
  }

  List<String> get songIds => _map.keys.toList();
  List<String> get duplicateIds => songIds.where((id) => _map[id]!.length > 1).toList();

  /// Id bez przedrostka albo z przedrostkiem innej puli niż przełącznik.
  List<String> get poolErrIds => [for(SongDraft song in _poolErrs) song.id];

  List<SongDraft> get(SongDraft song) => _map[song.id]??[];

  /// Ile piosenek blokuje zapis.
  int get count{
    Set<SongDraft> songs = Set.identity()..addAll(_poolErrs);
    for(String songId in _map.keys)
      if(_map[songId]!.length > 1)
        songs.addAll(_map[songId]!);

    return songs.length;
  }

  bool hasDup(SongDraft song) => _map[song.id] != null && _map[song.id]!.length > 1;

  bool hasPoolErr(SongDraft song) => _poolErrs.any((s) => identical(s, song));

  bool hasErr(SongDraft song) => hasDup(song) || hasPoolErr(song);

  void _check(){
    _map.clear();
    _poolErrs.clear();
    for(SongDraft song in _workshop.songs){
      _map.putIfAbsent(song.id, () => []).add(song);
      SongPool expected = (_workshop.isHidden(song) ?? song.isHidden)? SongPool.hidden: SongPool.official;
      if(song.pool != expected) _poolErrs.add(song);
    }
  }

  void notify() => notifyListeners();

}

class SongPreviewProvider extends ChangeNotifier{

  static SongPreviewProvider of(BuildContext context) => Provider.of<SongPreviewProvider>(context, listen: false);

  late bool _showJson;
  late bool _showSong;

  SongPreviewProvider(){
    _showJson = false;
    _showSong = false;
  }

  /// Podgląd JSON-a piosenki zamiast piosenki.
  bool get showJson => _showJson;
  set showJson(bool value){
    _showJson = value;
    notifyListeners();
  }

  bool get showSong => _showSong;
  set showSong(bool value){
    if(_showSong == value) return;
    _showSong = value;
    notifyListeners();
  }

}

class EmailSongUnlockProvider extends ChangeNotifier{

  static EmailSongUnlockProvider of(BuildContext context) => Provider.of<EmailSongUnlockProvider>(context, listen: false);

  static const int _unlockClickCount = 4;
  static const Duration _resetTimeout = Duration(seconds: 2);

  int _clickCount = 0;
  DateTime? _lastClickTime;
  bool _unlocked = false;

  bool get unlocked => _unlocked;

  void registerClick(){
    if(_unlocked) return;

    DateTime now = DateTime.now();
    if(_lastClickTime != null && now.difference(_lastClickTime!) > _resetTimeout)
      _clickCount = 0;

    _lastClickTime = now;
    _clickCount++;

    if(_clickCount >= _unlockClickCount){
      _unlocked = true;
      notifyListeners();
    }
  }

}

class SongEditorPanelProvider extends ChangeNotifier{

  static SongEditorPanelProvider of(BuildContext context) => Provider.of<SongEditorPanelProvider>(context, listen: false);
  static void notify_(BuildContext context) => of(context).notify();

  void notify() => notifyListeners();

}

class SearchListProvider extends ChangeNotifier{

  static SearchListProvider of(BuildContext context) => Provider.of<SearchListProvider>(context, listen: false);

  late bool anySearchPhrase;

  late List<SongDraft> currSongList;

  late String searchPhrase;

  /// Wyniki liczone od nowa przy każdej zmianie warsztatu.
  final WorkshopSongsProvider _workshop;

  List<SongDraft> get allSongs => _workshop.songs;

  SearchListProvider(this._workshop){
    searchPhrase = '';
    anySearchPhrase = false;
    currSongList = [];
    _workshop.addListener(research);
  }

  @override
  void dispose(){
    _workshop.removeListener(research);
    super.dispose();
  }

  void changeSearchPhrase(String text){
    searchPhrase = text;
    anySearchPhrase = text.length!=0;
    currSongList = filterSongDrafts(allSongs, text);

    notifyListeners();

  }

  void research() => changeSearchPhrase(searchPhrase);

  int get length{
    if(anySearchPhrase)
      return currSongList.length;
    else
      return allSongs.length;
  }

  SongDraft? get(int index){
    if(anySearchPhrase)
      return currSongList[index];
    else
      return allSongs[index];
  }

}
