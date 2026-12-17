import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/songs/providers.dart';

SongDraft _song(String id, String title) => SongDraft.empty(id: id)..title = title;

void main() {
  test('plik z warsztatu: zdublowanego id nie zapisze', () {
    final prov = WorkshopSongsProvider([_song('o!_barka', 'Barka'), _song('o!_barka', 'Barka druga')]);

    expect(() => prov.convertAllToCode(),
        throwsA(isA<HrcpsngDuplicateIdError>().having((e) => e.ids, 'ids', ['o!_barka'])));
  });

  test('bez duplikatów: oficjalne i niejawne jak dotąd', () {
    final prov = WorkshopSongsProvider([_song('o!_barka', 'Barka'), _song('oc!_tajna', 'Tajna')]);
    final (official, hidden) = importHrcpsng(prov.convertAllToCode());
    expect(official.map((s) => s.id), ['o!_barka']);
    expect(hidden.map((s) => s.id), ['oc!_tajna']);
  });
}
