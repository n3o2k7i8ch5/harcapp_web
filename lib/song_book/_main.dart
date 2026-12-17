import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_classes/common.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/chord_shifter.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_core/song_book/playback/widgets/song_playback_bar.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_core/song_book/widgets/song_widget_template.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_web/common/base_scaffold.dart';
import 'package:harcapp_web/consts.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';

import 'published_song_book.dart';
import 'song_book_search_controller.dart';
import 'table_of_content_song_book_widget.dart';
import 'web_song_user_states.dart';

const String pathSongBook = '/song_book';
const String pathSongBookItem = '/song_book/:song';

/// Adres piosenki w śpiewniku: id bez przedrostka oficjalnej piosenki.
String songBookPathOf(SongHeader song) =>
    '$pathSongBook/${Uri.encodeComponent(SongPool.official.withoutIdPrefix(song.id))}';

/// Śpiewnik: spis treści z boku, otwarta piosenka po prawej. Na wąskim
/// ekranie spis chowa się do szuflady.
///
/// Spis to same nagłówki ([publishedSongBook]); treść otwartej piosenki
/// doczytywana z bazy, jak w apce.
class SongBookPage extends StatefulWidget{

  /// Fragment adresu wybranej piosenki ([songBookPathOf]); pełne id też
  /// działa.
  final String? songSlug;

  const SongBookPage({this.songSlug, super.key});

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
    if(slug == null) return null;
    final SongHeader? song = book.header('${SongPool.official.idPrefix}$slug') ?? book.header(slug);
    return song?.pool == SongPool.official? song: null;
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
    bookFuture = publishedSongBook();

    // Wąski ekran, nic nie wybrane — od razu spis treści.
    // Szuflada istnieje dopiero po przebudowie z wczytanym spisem.
    bookFuture.then((_) => post(() {
      if(!mounted || widget.songSlug != null) return;
      if(tocAlwaysVisible) return;
      scaffoldKey.currentState?.openDrawer();
    }));
    super.initState();
  }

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
        initialData: loadedPublishedSongBook,
        builder: (context, snapshot) {
          final SongBook? book = snapshot.data;
          final SongHeader? song = book == null ? null : selectedSong(book);
          if(book != null) searchController ??= SongBookSearchController(
            book.headers(SongPool.official),
            search: (phrase) => book.search(phrase, pools: const {SongPool.official}),
          );

          Widget toc() => TableOfContentSongBookWidget(
            searchController: searchController!,
            selectedSongId: song?.id,
            onSongTap: openSong,
          );

          Widget body;
          if(snapshot.hasError)
            body = _MessageWidget('Nie udało się wczytać śpiewnika', icon: MdiIcons.alertCircleOutline);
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
                        _OpenedSongWidget(
                          book,
                          song.id,
                          onSearch: searchInToc,
                          key: ValueKey(song.id),
                        ):
                        widget.songSlug != null?
                        _MessageWidget('Nie ma takiej piosenki', icon: MdiIcons.musicNoteOff):
                        _MessageWidget(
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

/// Piosenka ze śpiewnika, otwierana z bazy ([SongBook.open]). Niedawno
/// otwierana jest od razu, bez czekania.
class _OpenedSongWidget extends StatefulWidget{

  final SongBook book;
  final String songId;
  final void Function(void Function(SongBookSearchController controller) apply) onSearch;

  const _OpenedSongWidget(this.book, this.songId, {required this.onSearch, super.key});

  @override
  State<_OpenedSongWidget> createState() => _OpenedSongWidgetState();

}

class _OpenedSongWidgetState extends State<_OpenedSongWidget>{

  late final DisplayedSong? opened = widget.book.opened(widget.songId);
  late final Future<DisplayedSong?> opening = widget.book.open(widget.songId);

  @override
  Widget build(BuildContext context) => FutureBuilder<DisplayedSong?>(
    future: opening,
    initialData: opened,
    builder: (context, snapshot) {
      final DisplayedSong? song = snapshot.data;
      if(song != null)
        return _SongBookSongWidget(song, onSearch: widget.onSearch);
      if(snapshot.hasError)
        return _MessageWidget('Nie udało się wczytać piosenki', icon: MdiIcons.alertCircleOutline);
      if(snapshot.connectionState == ConnectionState.done)
        return _MessageWidget('Nie ma takiej piosenki', icon: MdiIcons.musicNoteOff);
      return const Center(child: CircularProgressIndicator());
    },
  );

}

class _SongBookSongWidget extends StatefulWidget{

  final DisplayedSong song;
  final void Function(void Function(SongBookSearchController controller) apply) onSearch;

  const _SongBookSongWidget(this.song, {required this.onSearch});

  @override
  State<_SongBookSongWidget> createState() => _SongBookSongWidgetState();

}

class _SongBookSongWidgetState extends State<_SongBookSongWidget>{

  DisplayedSong get song => widget.song;

  late ScrollController scrollController;

  Future<void> shift(BuildContext context, TextSizeProvider textSizeProv, {required bool up}) async {
    final int chordShift = song.state.chordShift;
    await webSongUserStates.setChordShift(
      song.id,
      up? ChordShifter.shiftToneUp(chordShift): ChordShifter.shiftToneDown(chordShift),
    );
    if(context.mounted) _afterShift(context, textSizeProv);
  }

  // Inne chwyty bywają szersze — tekst trzeba przemierzyć na nowo.
  void _afterShift(BuildContext context, TextSizeProvider textSizeProv){
    textSizeProv.recalculate(
      song,
      chordsVisible: ShowChordsProvider.of(context).showChords,
      textScaler: MediaQuery.textScalerOf(context),
    );
    ChordShiftProvider.of(context).notify();
  }

  void onTextSizeChanged(BuildContext context, bool changedSize){
    if(!changedSize) BaseScaffold.showMessage(context, 'Osiągnięto limit');
  }

  @override
  void initState() {
    scrollController = ScrollController();
    super.initState();
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SongWidgetTemplate(
    song,
    ShowChordsProvider.of(context).settings,
    scrollController: scrollController,
    topScreenPadding: 0,
    playbackBar: PlaybackBarMode.preview,

    onAuthorTap: (author) => widget.onSearch((c) => c.setPhrase(author)),
    onComposerTap: (composer) => widget.onSearch((c) => c.setPhrase(composer)),
    onPerformerTap: (performer) => widget.onSearch((c) => c.setPhrase(performer)),
    onTagTap: (tag) => widget.onSearch((c) => c.showTag(tag)),

    onCopyTap: () async {
      await Clipboard.setData(ClipboardData(text: '${song.header.title}\n\n${song.content.text}'));
      if(!context.mounted) return;
      BaseScaffold.showMessage(context, 'Skopiowano tekst piosenki');
    },

    // Jak w apce. Chwytów na stronie schować się nie da, więc zamiast
    // „Schowaj chwyty, by powiększyć” zostaje sam komunikat o limicie.
    onMinusTap: onTextSizeChanged,
    onPlusTap: onTextSizeChanged,

    onChordsTap: (prov) => shift(context, prov, up: true),
    onChordsLongPress: (prov) => shift(context, prov, up: false),

    footer: (context, _) => const SizedBox(height: 4*Dimen.sideMarg),
  );

}

class _MessageWidget extends StatelessWidget{

  final String text;
  final IconData icon;
  final void Function()? onTap;

  const _MessageWidget(this.text, {required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) => Center(
    child: SimpleButton(
      radius: AppCard.bigRadius,
      padding: const EdgeInsets.all(40),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: textDisab_(context), size: 24),
          const SizedBox(width: Dimen.iconMarg),
          Text(
            text,
            style: AppTextStyle(fontSize: 20, color: textDisab_(context), fontWeight: weightHalfBold),
          ),
        ],
      ),
    ),
  );

}
