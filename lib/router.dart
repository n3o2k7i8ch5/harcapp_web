import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/values/store_urls.dart';
import 'package:harcapp_core/harcthought/articles/model/article_source.dart';
import 'package:harcapp_core/harcthought/harcapp_links.dart';
import 'package:harcapp_core/harcthought/konspekts/data/harcerskie/all.dart';
import 'package:harcapp_core/harcthought/konspekts/data/ksztalcenie/all.dart';
import 'package:harcapp_core/harcthought/konspekts/konspekt.dart';
import 'package:harcapp_core/harcthought/poradnik/data.dart';
import 'package:harcapp_core/harcthought/poradnik/poradnik.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/article_workspace/_main.dart';
import 'package:harcapp_web/konspekts/konspekts_page.dart';
import 'package:harcapp_web/poradniks/_main.dart';
import 'package:harcapp_web/poradniks/poradnik_page.dart';
import 'package:harcapp_web/poradniks/table_of_content_poradnik_widget.dart';
import 'package:harcapp_web/privacy_policy/_main.dart';
import 'package:harcapp_core/harcthought/apel_ewan/apel_ewan.dart';
import 'package:harcapp_core/harcthought/apel_ewan/apel_ewan_persistent_folder.dart';
import 'package:harcapp_web/rozwazania_ewangeliczne/_main.dart';
import 'package:harcapp_web/rozwazania_ewangeliczne/apel_ewan_viewer_page.dart';
import 'package:harcapp_web/song_book/_main.dart';
import 'package:harcapp_web/songs/_main.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_web/songs/song_contribution_rules_page.dart';
import 'package:harcapp_web/sprawnosci_page/_main.dart';
import 'package:harcapp_web/sprawnosci_page/family_page.dart';

import 'articles/_main.dart';
import 'articles/article_page.dart';
import 'home/_main.dart';
import 'konspekt_workspace/_main.dart';
import 'konspekts/harc_formy_page.dart';
import 'konspekts/table_of_content_harcerskie_widget.dart';
import 'konspekts/table_of_content_ksztalcenie_widget.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>();

String pathHome = '/';
String pathKonspekty = HarcappLinks.konspektRootListTemplate;
String pathKonspektyShort = HarcappLinks.konspektRootListTemplateShort;
String pathKonspektyFormy = HarcappLinks.formaListTemplate;
String pathKonspektyFormyShort = HarcappLinks.formaListTemplateShort;
String pathWarsztatKonspektow = HarcappLinks.konspektWorkspaceTemplate;
String pathKonspektyHarcerskie = HarcappLinks.konspektCategoryListPath(KonspektCategory.harcerskie);
String pathKonspektyHarcerskieShort = HarcappLinks.konspektCategoryListPath(KonspektCategory.harcerskie, short: true);
String pathKonspektyHarcerskieItem = HarcappLinks.konspektCategoryItemPath(KonspektCategory.harcerskie);
String pathKonspektyKsztalcenie = HarcappLinks.konspektCategoryListPath(KonspektCategory.ksztalcenie);
String pathKonspektyKsztalcenieShort = HarcappLinks.konspektCategoryListPath(KonspektCategory.ksztalcenie, short: true);
String pathKonspektyKsztalcenieItem = HarcappLinks.konspektCategoryItemPath(KonspektCategory.ksztalcenie);
String pathPoradnik = HarcappLinks.poradnikListTemplate;
String pathPoradnikShort = HarcappLinks.poradnikListTemplateShort;
String pathPoradnikItem = HarcappLinks.poradnikItemTemplate;
String pathPoradnikItemShort = HarcappLinks.poradnikItemTemplateShort;
String pathKonspektyHarcerskieItemShort =
    HarcappLinks.konspektItemTemplateShort.replaceFirst(':category', 'h');
String pathKonspektyKsztalcenieItemShort =
    HarcappLinks.konspektItemTemplateShort.replaceFirst(':category', 'k');
String pathFormaItemShort = HarcappLinks.formaItemTemplateShort;
String pathArticlesWorkspace = '/article_workspace';
String pathArticles = HarcappLinks.articleListTemplate;
String pathArticlesShort = HarcappLinks.articleListTemplateShort;
String pathArticlesSource = HarcappLinks.articleSourceListTemplate;
String pathArticlesSourceShort = HarcappLinks.articleSourceListTemplateShort;
String pathArticlesSourceItem = HarcappLinks.articleItemTemplate;
String pathArticlesSourceItemShort = HarcappLinks.articleItemTemplateShort;
String pathSong = pathSongWorkshop;
/// A song of the workshop, by its workshop key (see [pathSongOf]).
String pathSongItem = '$pathSong/:$workshopSongKeyParam';
const String _songPartEditorSegment = 'edycja';
/// The editor of a verse or of the refrain of the song, a dialog over it.
String pathSongPartEditorOf(String workshopSongKey) => '${pathSongOf(workshopSongKey)}/$_songPartEditorSegment';
String pathSongContributionRules = HarcappLinks.songContributionRulesTemplate;
String pathPrivacyPolicy = HarcappLinks.privacyPolicyTemplate;
String pathRozwazaniaEwangeliczne = HarcappLinks.apelEwanFolderListTemplate;
String pathRozwazaniaEwangeliczneShort = HarcappLinks.apelEwanFolderListTemplateShort;
String pathRozwazaniaEwangelicznegoFolder = HarcappLinks.apelEwanFolderTemplate;
String pathRozwazaniaEwangelicznegoFolderShort = HarcappLinks.apelEwanFolderTemplateShort;
String pathRozwazaniaEwangelicznegoApel = HarcappLinks.apelEwanItemTemplate;
String pathRozwazaniaEwangelicznegoApelShort = HarcappLinks.apelEwanItemTemplateShort;
String pathSprawnosci = HarcappLinks.sprawnosciListTemplate;
String pathSprawnosciBook = HarcappLinks.sprawnosciBookTemplate;
 String pathDownload = '/download';

// Removed pathSprawnosciFamily

Page<dynamic> _apelEwanViewerPageBuilder(BuildContext context, GoRouterState state) {
  final folderSlug = state.pathParameters['folder'];
  final apelDirName = state.pathParameters['apel'];
  String? variantId;
  for (final alias in HarcappLinks.apelEwanItemVariantQueryParamAliases) {
    final value = state.uri.queryParameters[alias];
    if (value != null && value.isNotEmpty) {
      variantId = value;
      break;
    }
  }

  final folder = folderSlug == null ? null : ApelEwanPersistentFolder.bySlug(folderSlug);
  ApelEwan? apel;
  if (folder != null && apelDirName != null) {
    try {
      apel = folder.apelEwans.firstWhere((a) => a.dirName == apelDirName);
    } on StateError {
      apel = null;
    }
  }

  if (folder == null || apel == null) {
    return NoTransitionPage(
      key: ValueKey('apel_notfound_${folderSlug}_$apelDirName'),
      child: const Scaffold(body: Center(child: Text('Nie znaleziono rozważania'))),
    );
  }

  return CustomTransitionPage(
    key: ValueKey('apel_${folder.slug}'),
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    child: ApelEwanViewerPage(
      folder: folder,
      initialApel: apel,
      initialVariantId: variantId,
    ),
  );
}

TableOfContentHarcerskieWidget tableOfContentHarcerskieWidget(BuildContext context, bool isDrawer, Konspekt? selectedKonspekt) => TableOfContentHarcerskieWidget(
  selectedKonspekt: selectedKonspekt,
  padding: const EdgeInsets.all(Dimen.defMarg),
  onItemTap: (Konspekt konspekt){
    context.go(pathKonspektyHarcerskieItem.replaceAll(":name", konspekt.name));
  },
  withBackButton: isDrawer,
);

TableOfContentKsztalcenieWidget tableOfContentKsztalcenieWidget(BuildContext context, bool isDrawer, Konspekt? selectedKonspekt) => TableOfContentKsztalcenieWidget(
  selectedKonspekt: selectedKonspekt,
  padding: const EdgeInsets.all(Dimen.defMarg),
  onItemTap: (Konspekt konspekt){
    context.go(pathKonspektyKsztalcenieItem.replaceAll(":name", konspekt.name));
  },
  withBackButton: isDrawer,
);

TableOfContentPoradnikWidget tableOfContentPoradnikWidget(BuildContext context, bool isDrawer, Poradnik? selectedPoradnik) => TableOfContentPoradnikWidget(
  selectedPoradnik: selectedPoradnik,
  padding: const EdgeInsets.all(Dimen.defMarg),
  onItemTap: (Poradnik poradnik){
    context.go(pathPoradnikItem.replaceAll(":name", poradnik.name));
  },
  withBackButton: isDrawer,
);

class DownloadRedirectPage extends StatelessWidget {
  const DownloadRedirectPage({super.key});

  @override
  Widget build(BuildContext context) {
    final String ua = web.window.navigator.userAgent.toLowerCase();
    final bool isAndroid = ua.contains('android');
    final bool isIos = ua.contains('iphone') || ua.contains('ipad') || ua.contains('ipod');

    if (isAndroid) {
      web.window.location.assign(playStoreUrl);
    } else if (isIos) {
      web.window.location.assign(appStoreUrl);
    }

    final bool redirected = isAndroid || isIos;

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Dimen.defMarg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                redirected ? 'Przekierowywanie...' : 'Wybierz sklep:',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Dimen.defMarg),
              Wrap(
                spacing: Dimen.defMarg,
                runSpacing: Dimen.defMarg,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => web.window.location.assign(playStoreUrl),
                    child: const Text('Google Play'),
                  ),
                  ElevatedButton(
                    onPressed: () => web.window.location.assign(appStoreUrl),
                    child: const Text('App Store'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<RouteBase> _buildKonspektyRoutes({
  required String listPath,
  required String itemPath,
  required List<Konspekt> allKonspekts,
  required String keyBase,
  required Widget Function(BuildContext context, bool isDrawer, Konspekt? selectedKonspekt) tableOfContentBuilder,
}) => [
  GoRoute(
    path: listPath,
    pageBuilder: (context, state) => NoTransitionPage(
      key: ValueKey(keyBase),
      child: KonspektsPage(
        itemPath,
        allKonspekts,
        tableOfContentBuilder: (bool isDrawer, Konspekt? selectedKonspekt) =>
            tableOfContentBuilder(context, isDrawer, selectedKonspekt),
        key: ValueKey(keyBase),
      ),
    ),
  ),
  GoRoute(
    path: itemPath,
    pageBuilder: (context, state) {
      final name = state.pathParameters['name'];

      Konspekt? selectedKonspekt;
      try {
        selectedKonspekt = allKonspekts.firstWhere((konspekt) => konspekt.name == name);
      } on StateError {}

      return NoTransitionPage(
        key: ValueKey(keyBase),
        child: KonspektsPage(
          itemPath,
          allKonspekts,
          selectedKonspekt: selectedKonspekt,
          tableOfContentBuilder: (bool isDrawer, Konspekt? selectedKonspekt) =>
              tableOfContentBuilder(context, isDrawer, selectedKonspekt),
          key: ValueKey(keyBase),
        ),
      );
    },
  ),
];

List<RouteBase> _buildPoradnikRoutes({
  required String listPath,
  required String itemPath,
  required List<Poradnik> allPoradniks,
  required String keyBase,
  required Widget Function(BuildContext context, bool isDrawer, Poradnik? selectedPoradnik) tableOfContentBuilder,
}) => [
  GoRoute(
    path: listPath,
    pageBuilder: (context, state) => NoTransitionPage(
      child: PoradniksPage(
        itemPath,
        allPoradniks,
        tableOfContentBuilder: (bool isDrawer, Poradnik? selectedPoradnik) =>
            tableOfContentBuilder(context, isDrawer, selectedPoradnik),
        key: ValueKey(keyBase),
      ),
    ),
  ),
  GoRoute(
    path: itemPath,
    pageBuilder: (context, state) {
      final name = state.pathParameters['name'];

      Poradnik? selectedPoradnik;
      try {
        selectedPoradnik = allPoradniks.firstWhere((poradnik) => poradnik.name == name);
      } on StateError {}

      if (selectedPoradnik == null) {
        return NoTransitionPage(
          child: PoradniksPage(
            itemPath,
            allPoradniks,
            tableOfContentBuilder: (bool isDrawer, Poradnik? selectedPoradnik) =>
                tableOfContentBuilder(context, isDrawer, selectedPoradnik),
            key: ValueKey(keyBase),
          ),
        );
      }

      return CustomTransitionPage(
        transitionDuration: const Duration(milliseconds: 350),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        child: PoradnikPage(
          selectedPoradnik,
          key: ValueKey('$keyBase $name'),
        ),
      );
    },
  ),
];

GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: pathHome,
    routes: [
      ShellRoute(
          navigatorKey: _shellNavigatorKey,
          routes: [
            GoRoute(
                path: pathHome,
                pageBuilder: (context, state) => NoTransitionPage(child: HomePage())
            ),
            // /konspekty (no category) — web has no shared tab bar, default to harcerskie.
            GoRoute(
              path: pathKonspekty,
              redirect: (context, state) => pathKonspektyHarcerskie,
            ),
            GoRoute(
              path: pathKonspektyShort,
              redirect: (context, state) => pathKonspektyHarcerskie,
            ),
            // Short-form category list redirects: /k/h, /k/k → long form.
            GoRoute(
              path: pathKonspektyHarcerskieShort,
              redirect: (context, state) => pathKonspektyHarcerskie,
            ),
            GoRoute(
              path: pathKonspektyKsztalcenieShort,
              redirect: (context, state) => pathKonspektyKsztalcenie,
            ),
            GoRoute(
              path: pathKonspektyFormy,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: HarcFormyPage(key: ValueKey('formy')),
              ),
            ),
            GoRoute(
              path: pathKonspektyFormyShort,
              redirect: (context, state) => pathKonspektyFormy,
            ),
            GoRoute(
                name: 'konspektWorkspace',
                path: pathWarsztatKonspektow,
                pageBuilder: (context, state) => NoTransitionPage(
                    child: KonspektWorkspacePage(
                        key: ValueKey('warsztat konspektów')
                    )
                ),
                routes: [
                  GoRoute(
                    name: 'konspektWorkspacePreview',
                    path: 'preview',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final Konspekt? konspekt = state.extra as Konspekt?;

                      return CustomTransitionPage(
                        opaque: false,
                        barrierDismissible: true,
                        barrierColor: Colors.black54,
                        child: konspekt == null
                            ? const SizedBox.shrink()
                            : KonspektPreviewRoutePage(konspekt: konspekt),
                        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
                            FadeTransition(opacity: animation, child: child),
                      );
                    },
                  ),
                ],
            ),
            ..._buildKonspektyRoutes(
              listPath: pathKonspektyHarcerskie,
              itemPath: pathKonspektyHarcerskieItem,
              allKonspekts: allHarcerskieKonspekts,
              keyBase: 'konspekty harcerskie',
              tableOfContentBuilder: tableOfContentHarcerskieWidget,
            ),

            ..._buildKonspektyRoutes(
              listPath: pathKonspektyKsztalcenie,
              itemPath: pathKonspektyKsztalcenieItem,
              allKonspekts: allKsztalcenieKonspekts,
              keyBase: 'konspekty ksztalcenie',
              tableOfContentBuilder: tableOfContentKsztalcenieWidget,
            ),

            // Short item routes — same widgets, just different paths.
            // List paths stay long-form only.
            ..._buildKonspektyRoutes(
              listPath: pathKonspektyHarcerskie,
              itemPath: pathKonspektyHarcerskieItemShort,
              allKonspekts: allHarcerskieKonspekts,
              keyBase: 'konspekty harcerskie short',
              tableOfContentBuilder: tableOfContentHarcerskieWidget,
            ),

            ..._buildKonspektyRoutes(
              listPath: pathKonspektyKsztalcenie,
              itemPath: pathKonspektyKsztalcenieItemShort,
              allKonspekts: allKsztalcenieKonspekts,
              keyBase: 'konspekty ksztalcenie short',
              tableOfContentBuilder: tableOfContentKsztalcenieWidget,
            ),

            ..._buildPoradnikRoutes(
              listPath: pathPoradnik,
              itemPath: pathPoradnikItem,
              allPoradniks: allPoradniks,
              keyBase: 'poradnik',
              tableOfContentBuilder: tableOfContentPoradnikWidget,
            ),

            ..._buildPoradnikRoutes(
              listPath: pathPoradnik,
              itemPath: pathPoradnikItemShort,
              allPoradniks: allPoradniks,
              keyBase: 'poradnik short',
              tableOfContentBuilder: tableOfContentPoradnikWidget,
            ),

            GoRoute(
              path: pathPoradnikShort,
              redirect: (context, state) => pathPoradnik,
            ),

            GoRoute(
                path: pathArticles,
                pageBuilder: (context, state) => NoTransitionPage(child: ArticlesPage())
            ),
            GoRoute(
              path: pathArticlesShort,
              redirect: (context, state) => pathArticles,
            ),
            GoRoute(
                path: pathArticlesSource,
                pageBuilder: (context, state){
                  final String sourceName = state.pathParameters['source']!;
                  ArticleSource? source = ArticleSource.fromName(sourceName);
                  return NoTransitionPage(child: ArticlesPage(source: source));
                }
            ),
            GoRoute(
                path: pathArticlesSourceShort,
                redirect: (context, state) {
                  final String sourceName = state.pathParameters['source']!;
                  return pathArticlesSource.replaceAll(':source', sourceName);
                }
            ),
            GoRoute(
                path: pathArticlesSourceItem,
                pageBuilder: (context, state){
                  final String sourceName = state.pathParameters['source']!;
                  final String localId = state.pathParameters['localId']!;
                  ArticleSource? source = ArticleSource.fromName(sourceName);
                  if(source == null) return NoTransitionPage(child: ArticlesPage());

                  // Get current path
                  return NoTransitionPage(
                      child: ArticlePage(source: source, localId: localId)
                  );
                }
            ),
            GoRoute(
                path: pathArticlesSourceItemShort,
                pageBuilder: (context, state){
                  final String sourceName = state.pathParameters['source']!;
                  final String localId = state.pathParameters['localId']!;
                  ArticleSource? source = ArticleSource.fromName(sourceName);
                  if(source == null) return NoTransitionPage(child: ArticlesPage());

                  return NoTransitionPage(
                      child: ArticlePage(source: source, localId: localId)
                  );
                }
            ),


            GoRoute(
                path: pathArticlesWorkspace,
                pageBuilder: (context, state) => NoTransitionPage(child: ArticleWorkspacePage())
            ),

            // With and without a song, the same page (one key), so that
            // choosing a song does not build the workshop anew.
            GoRoute(
                path: pathSong,
                pageBuilder: (context, state) => const NoTransitionPage(
                  key: ValueKey('song_workshop'),
                  child: SongsPage(),
                ),
            ),
            GoRoute(
                path: pathSongItem,
                pageBuilder: (context, state) => NoTransitionPage(
                  key: const ValueKey('song_workshop'),
                  child: SongsPage(workshopSongKey: state.pathParameters[workshopSongKeyParam]),
                ),
                routes: [
                  routedDialogRoute(path: _songPartEditorSegment, parentNavigatorKey: _rootNavigatorKey),
                ]
            ),
            GoRoute(
                path: pathSongBook,
                pageBuilder: (context, state) => const NoTransitionPage(
                  key: ValueKey('song_book'),
                  child: SongBookPage(),
                )
            ),
            GoRoute(
                path: pathSongBookItem,
                pageBuilder: (context, state) => NoTransitionPage(
                  key: const ValueKey('song_book'),
                  child: SongBookPage(songSlug: state.pathParameters['song']),
                )
            ),
            GoRoute(
                path: pathSongContributionRules,
                pageBuilder: (context, state) => NoTransitionPage(child: SongContributionRulesPage())
            ),
            GoRoute(
                path: pathSprawnosci,
                pageBuilder: (context, state) => NoTransitionPage(
                  child: SprawnosciPage(),
                )
            ),
            GoRoute(
                path: pathRozwazaniaEwangeliczne,
                redirect: (context, state) {
                  final defaultFolder = ApelEwanPersistentFolder.all.first;
                  return '$pathRozwazaniaEwangeliczne/${defaultFolder.slug}';
                },
            ),
            GoRoute(
              path: pathRozwazaniaEwangeliczneShort,
              redirect: (context, state) => pathRozwazaniaEwangeliczne,
            ),
            GoRoute(
                path: pathRozwazaniaEwangelicznegoFolder,
                pageBuilder: (context, state) {
                  final slug = state.pathParameters['folder'];
                  return NoTransitionPage(
                    key: ValueKey('rozwazania_$slug'),
                    child: RozwazaniaEwangelicznePage(folderSlug: slug),
                  );
                }
            ),
            GoRoute(
                path: pathRozwazaniaEwangelicznegoFolderShort,
                pageBuilder: (context, state) {
                  final slug = state.pathParameters['folder'];
                  return NoTransitionPage(
                    key: ValueKey('rozwazania_short_$slug'),
                    child: RozwazaniaEwangelicznePage(folderSlug: slug),
                  );
                }
            ),
            GoRoute(
                path: pathRozwazaniaEwangelicznegoApel,
                pageBuilder: _apelEwanViewerPageBuilder,
            ),
            GoRoute(
                path: pathRozwazaniaEwangelicznegoApelShort,
                pageBuilder: _apelEwanViewerPageBuilder,
            ),
            GoRoute(
              path: pathDownload,
              pageBuilder: (context, state) => const NoTransitionPage(
                child: DownloadRedirectPage(),
              ),
            ),
            GoRoute(
              path: pathSprawnosciBook,
              pageBuilder: (context, state) => NoTransitionPage(
                child: SprawnosciPage(
                  initialBookSlug: state.pathParameters['bookId'],
                ),
              ),
              routes: [
                GoRoute(
                  path: HarcappLinks.sprawnosciFamilySubTemplate,
                  pageBuilder: (context, state) {
                    return NoTransitionPage(
                      child: SprawnosciFamilyPage(
                        bookSlug: state.pathParameters['bookId']!,
                        groupSlug: state.pathParameters['group']!,
                        familySlug: state.pathParameters['family']!,
                      ),
                    );
                  },
                ),
              ],
            ),
            GoRoute(
                path: pathPrivacyPolicy,
                pageBuilder: (context, state) => NoTransitionPage(child: PrivacyPolicyPage())
            ),
          ],
          builder: (context, state, child) => child
      )

    ]
);