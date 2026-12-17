import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/chord_shifter.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_core/song_book/playback/widgets/song_playback_bar.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';
import 'package:harcapp_core/song_book/widgets/song_widget_template.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_web/common/show_message.dart';

import 'song_book_search_controller.dart';

/// Piosenka ze śpiewnika, otwierana z bazy ([SongBook.open]). Niedawno
/// otwierana jest od razu, bez czekania. Po zmianie [songId] — od nowa:
/// bez poprzedniej piosenki czy jej błędu i od góry. Transpozycję zapisuje
/// w stanie użytkownika śpiewnika ([SongBook.userStates]) — tym, z którego
/// piosenka ją czyta.
class SongBookSongView extends StatefulWidget{

  final SongBook book;
  final String songId;
  final void Function(void Function(SongBookSearchController controller) apply) onSearch;

  const SongBookSongView(this.book, this.songId, {required this.onSearch, super.key});

  @override
  State<SongBookSongView> createState() => _SongBookSongViewState();

}

class _SongBookSongViewState extends State<SongBookSongView>{

  /// Niedawno otwierana — od razu, bez czekania; inaczej [opening].
  DisplayedSong? opened;
  Future<DisplayedSong?>? opening;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(SongBookSongView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if(oldWidget.book != widget.book || oldWidget.songId != widget.songId) _open();
  }

  void _open(){
    final String songId = widget.songId;
    opened = widget.book.opened(songId);
    if(opened != null){
      opening = null;
      return;
    }
    final Future<DisplayedSong?> future = widget.book.open(songId);
    // Raz na otwarcie, nie przy każdym przebudowaniu.
    future.then((_) {}, onError: (Object e) => debugPrint('SongBookSongView: cannot open "$songId": $e'));
    opening = future;
  }

  /// Z kluczem: inna piosenka to nowy stan widżetu — przewinięcie od góry.
  Widget songWidget(DisplayedSong song) => _SongBookSongWidget(
    song,
    userStates: widget.book.userStates,
    onSearch: widget.onSearch,
    key: ValueKey(song.id),
  );

  @override
  Widget build(BuildContext context) {
    if(opened case final DisplayedSong song)
      return songWidget(song);
    return FutureBuilder<DisplayedSong?>(
      future: opening,
      builder: (context, snapshot) {
        // Po zmianie piosenki FutureBuilder trzyma wynik i błąd poprzedniej,
        // póki nowa się wczytuje — wtedy kółko.
        if(snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if(snapshot.hasError)
          return SongBookMessage('Nie udało się wczytać piosenki', icon: MdiIcons.alertCircleOutline);
        if(snapshot.data case final DisplayedSong song)
          return songWidget(song);
        return SongBookMessage('Nie ma takiej piosenki', icon: MdiIcons.musicNoteOff);
      },
    );
  }

}

class _SongBookSongWidget extends StatefulWidget{

  final DisplayedSong song;

  /// Zapis transpozycji; `null` — bez zapisu (śpiewnik bez stanu
  /// użytkownika).
  final SongUserStateStore? userStates;
  final void Function(void Function(SongBookSearchController controller) apply) onSearch;

  const _SongBookSongWidget(this.song, {required this.userStates, required this.onSearch, super.key});

  @override
  State<_SongBookSongWidget> createState() => _SongBookSongWidgetState();

}

class _SongBookSongWidgetState extends State<_SongBookSongWidget>{

  DisplayedSong get song => widget.song;

  late ScrollController scrollController;

  /// Transpozycja o ton w górę albo w dół. Bez czekania, jak w apce: nowa
  /// jest w stanie od razu (przeglądarka zapisuje ją w tle), a szablon zaraz
  /// po tym sam rysuje chwyty od nowa.
  void shift(TextSizeProvider textSizeProv, {required bool up}){
    final SongUserStateStore? userStates = widget.userStates;
    if(userStates == null) return;
    final int chordShift = song.state.chordShift;
    unawaited(userStates.setChordShift(
      song.id,
      up? ChordShifter.shiftToneUp(chordShift): ChordShifter.shiftToneDown(chordShift),
    ));
    // Inne chwyty bywają szersze — tekst trzeba przemierzyć na nowo.
    textSizeProv.recalculate(
      song,
      chordsVisible: ShowChordsProvider.of(context).showChords,
      textScaler: MediaQuery.textScalerOf(context),
    );
  }

  void onTextSizeChanged(BuildContext context, bool changedSize){
    if(!changedSize) showMessage(context, 'Osiągnięto limit');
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
      showMessage(context, 'Skopiowano tekst piosenki');
    },

    // Jak w apce. Chwytów na stronie schować się nie da, więc zamiast
    // „Schowaj chwyty, by powiększyć” zostaje sam komunikat o limicie.
    onMinusTap: onTextSizeChanged,
    onPlusTap: onTextSizeChanged,

    onChordsTap: (prov) => shift(prov, up: true),
    onChordsLongPress: (prov) => shift(prov, up: false),

    footer: (context, _) => const SizedBox(height: 4*Dimen.sideMarg),
  );

}

/// Komunikat zamiast piosenki (nie ma jej, nie wczytała się…), na środku.
class SongBookMessage extends StatelessWidget{

  final String text;
  final IconData icon;
  final void Function()? onTap;

  const SongBookMessage(this.text, {required this.icon, this.onTap});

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
