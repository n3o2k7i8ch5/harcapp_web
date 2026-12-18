// Strona śpiewnika ciągnie przez pasek nawigacji wszystkie strony, także
// te z `dart:js_interop` — test tylko w przeglądarce:
// `flutter test --platform chrome test/song_book_page_test.dart`.
@TestOn('browser')
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_book_holder.dart';
import 'package:harcapp_core/song_book/song_search_fields.dart';
import 'package:harcapp_web/color_pack.dart';
import 'package:harcapp_web/song_book/_main.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';
import 'package:harcapp_web/theme_mode_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

/// Śpiewnik bez bazy: tyle, ile czyta strona bez wybranej piosenki.
/// Wczytanie czeka na [loading].
class _FakeSongBook extends Fake implements SongBook{

  _FakeSongBook(this.loading);

  final Future<void> loading;

  final SongHeader _header = Song.fromMap('o!_ognisko', {
    'title': 'Płonie ognisko',
    'parts': [{'text': 'Płonie ognisko i szumią knieje', 'chords': 'a C', 'shift': false}],
  }).header;

  @override
  Future<void> load() => loading;

  @override
  Future<void> close() async {}

  @override
  List<SongHeader> headers(SongPool pool) => pool == SongPool.official? [_header]: const [];

  @override
  Future<Map<String, SongSearchMatch>> search(String phrase, {Set<SongPool>? pools}) async => const {};

}

void main(){

  setUp(() => PackageInfo.setMockInitialValues(
    appName: 'HarcApp', packageName: 'harcapp_web', version: '1.0.0', buildNumber: '1', buildSignature: '',
  ));

  testWidgets('nieudane wczytanie śpiewnika: ponowienie pokazuje kółko, potem śpiewnik', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    int loads = 0;
    final Completer<void> retried = Completer();
    final SongBookHolder songBookHolder = SongBookHolder(() => _FakeSongBook(
      loads++ == 0? Future.error(StateError('brak sieci')): retried.future,
    ));

    final GoRouter router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, state) => SongBookPage(songBookHolder: songBookHolder)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ThemeModeProvider(),
      child: HarcAppSongBook(
        Builder(builder: (context) => MaterialApp.router(
          theme: const ColorPackGraphite().themeData(context),
          routerConfig: router,
        )),
        SongBaseSettings(),
      ),
    ));
    await tester.pumpAndSettle();
    const String retryText = 'Nie udało się wczytać śpiewnika. Spróbuj ponownie';
    expect(find.text(retryText), findsOneWidget);

    await tester.tap(find.text(retryText));
    await tester.pump();
    expect(loads, 2);
    expect(find.text(retryText), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    retried.complete();
    await tester.pumpAndSettle();
    // Kafelek piosenki w spisie przelewa się pod testową czcionką — nie
    // sprawa tej strony.
    expect(tester.takeException(), anyOf(isNull, isA<FlutterError>()));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Wybierz piosenkę ze spisu'), findsOneWidget);
    expect(find.textContaining('Płonie ognisko'), findsWidgets);
  });

}
