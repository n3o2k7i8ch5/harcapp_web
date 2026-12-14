import 'package:oktoast/oktoast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/color_pack_app.dart';
import 'package:harcapp_core/song_book/playback/playback_controller.dart';
import 'package:harcapp_core/song_book/playback/song_audio.dart';
import 'package:harcapp_core/comm_classes/color_pack_provider.dart';
import 'package:harcapp_core/comm_classes/sha_pref.dart';
import 'package:harcapp_core/harcthought/apel_ewan/apel_ewan_loader.dart';
import 'package:harcapp_core/harcthought/articles/article_renderers.dart';
import 'package:harcapp_core/harcthought/harcapp_share_button.dart';
import 'package:harcapp_core/harcthought/konspekts/initialize.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_editor_app.dart';
import 'package:harcapp_web/_common_classes/firebase.dart';
import 'package:harcapp_web/common/database_blocked_page.dart';
import 'package:harcapp_web/common/sha_pref.dart';
import 'package:harcapp_web/logger.dart';
import 'package:harcapp_web/router.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/part_editor_panels.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';
import 'package:harcapp_web/songs/workshop_song_store.dart';
import 'package:harcapp_web/theme_mode_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_strategy/url_strategy.dart';

import 'articles/models/azymut.dart';
import 'articles/models/harcapp.dart';
import 'articles/models/pojutrze.dart';
import 'articles/web/builders.dart';
import 'color_pack.dart';
import 'idb.dart';

Future<void> initArticles() async {
  await ArticleHarcApp.init();
  await ArticleAzymut.init();
  await ArticlePojutrze.init();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // When changing this, delete the `web` folder.
  setPathUrlStrategy();
  HarcappShare.register((url, {subject}) =>
      SharePlus.instance.share(ShareParams(uri: Uri.parse(url), subject: subject)));
  initLogger();
  // On-device content checks (language / konspekt narration) run via WebLLM in
  // the browser — the model (Qwen3-1.7B, ungated) is downloaded lazily on first
  // use. No init or token needed here.
  await initFirebase();
  // Gdy bazę trzyma inna karta ze starszą wersją strony — zamiast pustej
  // strony mówimy, co zrobić. Start idzie dalej, gdy baza się zwolni.
  await IDB.init(onBlocked: () => runApp(const DatabaseBlockedPage()));
  await initArticles();
  await initKonspekts();
  await loadAllApelEwans();
  await ShaPref.init();
  await AudioMeta.load();
  final WorkshopSongStore workshopSongStore = WorkshopSongStore(IDB.database);
  final Map<String, WorkshopSongEntry> storedWorkshop = await workshopSongStore.loadAllOrEmpty();
  // Dawny zapis warsztatu (cały naraz, sprzed IndexedDB) — już niepotrzebny.
  ShaPref.remove(SHA_PREF_LAST_EDITED_SONGS);
  // Make context.push() change url.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final SongBaseSettings songBookSettings = SongBaseSettings();
  SongbookPlaybackController.instance.settings = songBookSettings;
  runApp(
    // Dymki z harcapp_core (np. podpowiedzi przy chwytach) — jak w apce.
    OKToast(
      child: ArticleRenderers(
        coverBuilder: webCoverBuilder,
        imageBuilder: webImageBuilder,
        child: HarcAppSongBook(
          MyApp(workshopSongStore: workshopSongStore, storedWorkshop: storedWorkshop),
          songBookSettings,
        ),
      ),
    ),
  );
}

class MyApp extends StatefulWidget {

  /// Where the song workshop is kept in the browser.
  final WorkshopSongStore workshopSongStore;

  /// What the song workshop left there, read at startup.
  final Map<String, WorkshopSongEntry> storedWorkshop;

  const MyApp({required this.workshopSongStore, required this.storedWorkshop, super.key});

  @override
  State<StatefulWidget> createState() => MyAppState();

}

class MyAppState extends State<MyApp>{


  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
      create: (_) => ThemeModeProvider(),
      builder: (context, _) => Consumer<ThemeModeProvider>(
        builder: (context, themeProv, _) => ColorPackApp(
            initColorPack: ColorPackGraphite(),
            isDark: () => themeProv.isDark,
            child: SongEditorApp(
                builder: (context, _) => MultiProvider(
                    providers: [

                      ChangeNotifierProvider(create: (context) =>
                        WorkshopSongsProvider.restored(widget.storedWorkshop, store: widget.workshopSongStore)
                          ..followEditor(CurrentItemProvider.of(context))),

                      ChangeNotifierProvider(create: (context) => SearchListProvider(WorkshopSongsProvider.of(context))),

                      ChangeNotifierProvider(create: (context){
                        SimilarSongProvider prov = SimilarSongProvider(workshop: WorkshopSongsProvider.of(context));
                        prov.init();
                        return prov;
                      }),

                      ChangeNotifierProvider(create: (context) => BindTitleFileNameProvider()),

                      ChangeNotifierProvider(create: (context) => SongFileNameDupErrProvider(WorkshopSongsProvider.of(context))),

                      ChangeNotifierProvider(create: (context) => SongPreviewProvider()),

                      ChangeNotifierProvider(create: (context) => PartEditorPanelsProvider()),

                      ChangeNotifierProvider(create: (context) => SongEditorPanelProvider()),

                      ChangeNotifierProvider(create: (context) => EmailSongUnlockProvider()),
                    ],
                    builder: (context, _) => Consumer<ColorPackProvider>(
                        builder: (context, prov, _) => MaterialApp.router(
                          routerConfig: router,
                          title: 'HarcApp',
                          theme: prov.colorPack.themeData(context),
                          builder: (context, child) => child!,
                          localizationsDelegates: const [
                            GlobalMaterialLocalizations.delegate,
                            GlobalWidgetsLocalizations.delegate,
                            GlobalCupertinoLocalizations.delegate,
                            FlutterQuillLocalizations.delegate,
                          ],
                          supportedLocales: const [
                            Locale('pl', 'PL'), // include country code too
                          ],
                        )
                    )
                )
            )),
      ));
}