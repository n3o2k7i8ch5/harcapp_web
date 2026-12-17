import 'dart:convert';

import 'package:harcapp_core/song_book/song_ids.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/songs/old/parse_old_song_text.dart';

/// Piosenka z tekstu edytora JSON-a: stary format tekstowy, JSON z id
/// (`{"o!_id": {…}}`) albo sam JSON piosenki. JSON bez id nie zmienia id
/// edytowanej piosenki ([editedId]) — właśnie takim JSON-em wypełnia się pole
/// przy edycji, a id to tożsamość piosenki (przedrostek `oc!_`, wykonawca).
/// Nowa piosenka bierze id z tytułu. `null`, gdy tekstu nie da się odczytać.
SongDraft? songFromEditorText(String text, {String? editedId, required bool withPerformer}){
  try{
    final song = parseOldSongText('_nowa_piosenka', text);
    song.id = editedId ?? song.idFromTitle(withPerformer: withPerformer);
    return song;
  } catch(_){}

  final Map map;
  try{
    map = jsonDecode(text);
  } catch(_){
    return null;
  }

  // JSON z id: id → piosenka.
  try{
    final songId = map.keys.first as String;
    return SongDraft.fromMap(songId, map[songId]);
  } catch(_){}

  // Sama piosenka, bez poziomu z id.
  try{
    return SongDraft.fromMap(editedId ?? officialIdFromTitle(map['title']), map);
  } catch(_){
    return null;
  }
}
