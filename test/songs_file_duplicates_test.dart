import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_core/song_book/hrcpsng_file.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/songs/providers.dart';

SongDraft _song(String id, String title) => SongDraft.empty(id: id)..title = title;

void main() {
  test('plik z warsztatu: zdublowanego id nie zapisze', () {
    final prov = WorkshopSongsProvider([_song('o!_barka', 'Barka'), _song('o!_barka', 'Barka druga')]);

    expect(() => prov.toHrcpsng(),
        throwsA(isA<HrcpsngDuplicateIdError>().having((e) => e.ids, 'ids', ['o!_barka'])));
    expect(SongIdErrProvider(prov).count, 2);
  });

  test('bez duplikatów: zip z oficjalnymi i niejawnymi, wczytuje się z powrotem', () {
    final prov = WorkshopSongsProvider([_song('o!_barka', 'Barka'), _song('oc!_tajna', 'Tajna')]);
    final file = HrcpsngFile.decodeDrafts(prov.toHrcpsng());
    expect(file.official.map((s) => s.id), ['o!_barka']);
    expect(file.hidden.map((s) => s.id), ['oc!_tajna']);
    expect(file.duplicateIds, isEmpty);
    expect(SongIdErrProvider(prov).count, 0);
  });

  test('pusty warsztat: pusty zip', () {
    expect(HrcpsngFile.decodeDrafts(WorkshopSongsProvider([]).toHrcpsng()).all, isEmpty);
  });

  test('id bez przedrostka albo niezgodne z przełącznikiem: czerwone i zapis zablokowany', () {
    final own = _song('moja', 'Moja');
    final mismatched = _song('o!_tajna', 'Tajna');
    final ok = _song('o!_barka', 'Barka');
    final prov = WorkshopSongsProvider([own, mismatched, ok]);
    prov.set(mismatched, true);

    final errs = SongIdErrProvider(prov);
    expect(errs.hasErr(own), isTrue);
    expect(errs.hasErr(mismatched), isTrue);
    expect(errs.hasErr(ok), isFalse);
    expect(errs.poolErrIds, unorderedEquals(['moja', 'o!_tajna']));
    expect(errs.count, 2, reason: 'zapis zablokowany');

    // Przełącznik z powrotem — błąd znika bez pytania.
    prov.set(mismatched, false);
    expect(errs.hasErr(mismatched), isFalse);

    expect(() => prov.toHrcpsng(),
        throwsA(isA<HrcpsngUnprefixedIdError>().having((e) => e.ids, 'ids', ['moja'])));
  });

  test('otwarcie pliku: zip ze strony — ukryte pierwsze, z położeniem przełącznika', () {
    final bytes = WorkshopSongsProvider([_song('o!_barka', 'Barka'), _song('oc!_tajna', 'Tajna')]).toHrcpsng();
    final file = readWorkshopSongFile(bytes);
    expect(file.songs.map((s) => s.id), ['oc!_tajna', 'o!_barka']);
    expect([for (final s in file.songs) file.hiddenMap[s]], [true, false]);
    expect(file.duplicateIds, isEmpty);
  });

  test('otwarcie pliku: stary JSON, także ze zdublowanym id — wczytany, duplikat zgłoszony', () {
    String entry(String title, int index) => '{"song":${jsonEncode(_song('x', title).toMap())},"index":$index}';
    final bytes = utf8.encode('{"official":{"o!_barka":${entry('Barka', 0)},"o!_barka":${entry('Barka 2', 1)}},'
        '"conf":{"tajna":${entry('Tajna', 0)}}}');
    final file = readWorkshopSongFile(bytes);
    expect(file.songs.map((s) => s.title), ['Tajna', 'Barka', 'Barka 2']);
    expect(file.songs.first.id, 'oc!_tajna');
    expect([for (final s in file.songs) file.hiddenMap[s]], [true, false, false]);
    expect(file.duplicateIds, ['o!_barka']);
  });

  test('otwarcie pliku: ucięty zip → HrcpsngImportError, nie pusty import', () {
    final bytes = WorkshopSongsProvider([_song('o!_barka', 'Barka')]).toHrcpsng();
    expect(() => readWorkshopSongFile(bytes.sublist(0, bytes.length - 10)), throwsA(isA<HrcpsngImportError>()));
  });
}
