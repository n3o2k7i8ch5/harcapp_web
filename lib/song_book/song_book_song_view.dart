import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_core/song_book/playback/widgets/song_playback_bar.dart';
import 'package:harcapp_core/song_book/providers.dart';
import 'package:harcapp_core/song_book/song_book.dart';
import 'package:harcapp_core/song_book/song_chord_shift.dart';
import 'package:harcapp_core/song_book/song_user_state.dart';
import 'package:harcapp_core/song_book/widgets/displayed_song_builder.dart';
import 'package:harcapp_core/song_book/widgets/song_widget_template.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_web/common/show_message.dart';

import 'song_book_search_controller.dart';

/// Piosenka śpiewnika otwierana z bazy ([DisplayedSongBuilder]); niedawno
/// otwierana pojawia się od razu. Zmiana [songId] — widok od nowa (bez
/// poprzedniej piosenki i błędu, przewinięcie od góry). Transpozycję zapisuje
/// w [SongBook.userStates].
class SongBookSongView extends StatelessWidget{

  final SongBook book;
  final String songId;
  final void Function(void Function(SongBookSearchController controller) apply) onSearch;

  const SongBookSongView(this.book, this.songId, {required this.onSearch, super.key});

  @override
  Widget build(BuildContext context) => DisplayedSongBuilder(
    book: book,
    songId: songId,
    // Z kluczem: inna piosenka to nowy stan widżetu — przewinięcie od góry.
    builder: (context, song) => _SongBookSongWidget(
      song,
      userStates: book.userStates,
      onSearch: onSearch,
      key: ValueKey(song.id),
    ),
    loadingBuilder: (context) => const Center(child: CircularProgressIndicator()),
    missingBuilder: (context) => SongBookMessage('Nie ma takiej piosenki', icon: MdiIcons.musicNoteOff),
    failedBuilder: (context, _) => SongBookMessage('Nie udało się wczytać piosenki', icon: MdiIcons.alertCircleOutline),
  );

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

  /// Transpozycja o ton w górę/dół ([shiftSongChords]), jak w apce; bez
  /// magazynu ([_SongBookSongWidget.userStates]) chwyty nie reagują.
  void Function(TextSizeProvider textSizeProv)? shift({required bool up}) => switch(widget.userStates){
    final userStates? => (textSizeProv) => shiftSongChords(context, song, userStates, textSizeProv, up: up),
    null => null,
  };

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

    onChordsTap: shift(up: true),
    onChordsLongPress: shift(up: false),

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
