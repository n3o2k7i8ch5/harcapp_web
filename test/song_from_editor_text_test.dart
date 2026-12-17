import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/songs/left_panel/song_from_editor_text.dart';

String _songJsonWithoutId(String title) => jsonEncode((SongDraft.empty(id: 'x')..title = title).toMap());

void main(){
  group('songFromEditorText', (){
    test('edycja: JSON bez id zostawia id piosenki — z przedrostkiem oc!_ i wykonawcą', (){
      final song = songFromEditorText(_songJsonWithoutId('Barka poprawiona'), editedId: 'oc!_barka@zespol', withPerformer: true);
      expect(song!.id, 'oc!_barka@zespol');
      expect(song.title, 'Barka poprawiona');
    });

    test('nowa piosenka z JSON-a bez id: id z tytułu', (){
      expect(songFromEditorText(_songJsonWithoutId('Barka'), withPerformer: false)!.id, 'o!_barka');
    });

    test('JSON z id: to id wygrywa, także przy edycji', (){
      final songJson = jsonEncode({'o!_inna': jsonDecode(_songJsonWithoutId('Barka'))});
      expect(songFromEditorText(songJson, editedId: 'oc!_barka', withPerformer: false)!.id, 'o!_inna');
    });

    test('to nie JSON piosenki → null', (){
      expect(songFromEditorText('ala ma kota', withPerformer: false), isNull);
    });
  });
}
