import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_classes/common.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_web/common/base_scaffold.dart';
import 'package:harcapp_web/consts.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';

import 'song_book_address.dart';
import 'song_book_search_controller.dart';
import 'song_book_song_view.dart';
import 'song_stores.dart';
import 'table_of_content_song_book_widget.dart';

export 'song_book_address.dart';

/// Śpiewnik: spis treści z boku, otwarta piosenka po prawej. Na wąskim
/// ekranie spis chowa się do szuflady.
///
/// Spis to same nagłówki ([openSongBook]); treść otwartej piosenki
/// doczytywana z bazy, jak w apce.
class SongBookPage extends StatefulWidget{

  /// Fragment adresu wybranej piosenki ([songBookPathOf]); pełne id też
  /// działa.
  final String? songSlug;

  /// Wstrzykiwane do testów: otwarcie śpiewnika (ponawiane po błędzie)
  /// i już otwarty bez czekania. `null` — [openSongBook] i [songBookOrNull].
  final Future<SongBook> Function()? openBook;
  final SongBook? Function()? bookOrNull;

  const SongBookPage({
    this.songSlug,
    this.openBook,
    this.bookOrNull,
    super.key,
  });

  @override
  State<SongBookPage> createState() => _SongBookPageState();

}

class _SongBookPageState extends State<SongBookPage>{

  static const double collapseWidth = AppLayout.collapseWidth;
  static const double songMaxWidth = 800;

  late GlobalKey<ScaffoldState> scaffoldKey;
  late Future<SongBook> bookFuture;
  SongBookSearchController? searchController;

  bool get tocAlwaysVisible => MediaQuery.of(context).size.width > collapseWidth;

  /// Oficjalna piosenka z adresu; `null`, gdy żadnej nie wybrano albo nie ma
  /// takiej w spisie.
  SongHeader? selectedSong(SongBook book){
    final String? slug = widget.songSlug;
    return slug == null? null: songBookSongOf(book, slug);
  }

  void openSong(SongHeader song){
    scaffoldKey.currentState?.closeDrawer();
    context.go(songBookPathOf(song));
  }

  /// Kliknięty autor, wykonawca, tag… w piosence — jak w apce: spis
  /// treści z tym wyszukaniem.
  void searchInToc(void Function(SongBookSearchController controller) apply){
    final controller = searchController;
    if(controller == null) return;
    apply(controller);
    if(!tocAlwaysVisible) scaffoldKey.currentState?.openDrawer();
  }

  @override
  void initState() {
    scaffoldKey = GlobalKey();
    bookFuture = openBook();

    // Wąski ekran, nic nie wybrane — od razu spis treści.
    // Szuflada istnieje dopiero po przebudowie z wczytanym spisem.
    bookFuture.then(
      (_) => post(() {
        if(!mounted || widget.songSlug != null) return;
        if(tocAlwaysVisible) return;
        scaffoldKey.currentState?.openDrawer();
      }),
      // Błąd wczytania pokazuje sama strona (FutureBuilder niżej).
      onError: (_) {},
    );
    super.initState();
  }

  /// Ponowne wczytanie po błędzie — nieudane otwarcie śpiewnika da się
  /// ponowić ([openSongBook]). Blok w `setState`, bo callback nie może
  /// zwracać `Future`.
  void retryLoad() => setState((){ bookFuture = openBook(); });

  Future<SongBook> openBook() => (widget.openBook ?? openSongBook)();

  SongBook? bookOrNull() => switch(widget.bookOrNull){
    final bookOrNull? => bookOrNull(),
    null => songBookOrNull,
  };

  @override
  void dispose() {
    searchController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final bool tocAlwaysVisible = constraints.maxWidth > collapseWidth;

      return FutureBuilder<SongBook>(
        future: bookFuture,
        initialData: bookOrNull(),
        builder: (context, snapshot) {
          final SongBook? book = snapshot.data;
          final SongHeader? song = book == null ? null : selectedSong(book);
          if(book != null) searchController ??= SongBookSearchController(
            book.headers(SongPool.official),
            search: (songs, phrase, {where}) => book.searchIn(
              songs,
              phrase: phrase,
              pools: const {SongPool.official},
              where: where,
            ),
          );

          Widget toc() => TableOfContentSongBookWidget(
            searchController: searchController!,
            selectedSongId: song?.id,
            onSongTap: openSong,
          );

          Widget body;
          // Przy ponowieniu FutureBuilder trzyma stary błąd, póki nowe
          // wczytywanie trwa — wtedy kółko, nie komunikat.
          if(snapshot.connectionState == ConnectionState.done && snapshot.hasError)
            body = SongBookMessage(
              'Nie udało się wczytać śpiewnika. Spróbuj ponownie',
              icon: MdiIcons.refresh,
              onTap: retryLoad,
            );
          else if(book == null)
            body = const Center(child: CircularProgressIndicator());
          else
            body = Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [

                if(tocAlwaysVisible)
                  Padding(
                    // Spis ma własne marginesy (jak w apce) — dopełniamy do marginesu strony.
                    padding: EdgeInsets.only(top: pageMargin(context) - Dimen.defMarg, left: pageMargin(context) - Dimen.sideMarg),
                    child: SizedBox(width: drawerWidth, child: toc()),
                  ),

                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: pageMargin(context), left: pageMargin(context), right: pageMargin(context)),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: songMaxWidth),
                        child: song != null?
                        SongBookSongView(
                          book,
                          song.id,
                          onSearch: searchInToc,
                          key: ValueKey(song.id),
                        ):
                        widget.songSlug != null?
                        SongBookMessage('Nie ma takiej piosenki', icon: MdiIcons.musicNoteOff):
                        SongBookMessage(
                          tocAlwaysVisible ? 'Wybierz piosenkę ze spisu' : 'Otwórz spis piosenek',
                          icon: tocAlwaysVisible ? MdiIcons.arrowLeft : MdiIcons.formatListBulleted,
                          onTap: tocAlwaysVisible ? null : () => scaffoldKey.currentState?.openDrawer(),
                        ),
                      ),
                    ),
                  ),
                ),

              ],
            );

          return BaseScaffold(
            scaffoldKey: scaffoldKey,
            drawer: tocAlwaysVisible || book == null ? null : Drawer(
              backgroundColor: background_(context),
              width: drawerWidth,
              child: SafeArea(child: toc()),
            ),
            body: body,
          );
        },
      );
    },
  );

}
