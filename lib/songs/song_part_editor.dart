import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_bar.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/error_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/song_part_editor_template.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/part_chord_player.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/providers.dart';

/// Which verse (from 1) the part at [index] of [song] is: the refrains in
/// between are not counted.
int verseNumberAt(SongRaw song, int index) => song.songParts
    .take(index + 1)
    .where((part) => !_isRefren(song, part))
    .length;

/// The verse number [number] (from 1) of [song], or null when there is no
/// such verse.
SongPart? verseOf(SongRaw song, int number){
  if(number < 1) return null;
  return song.songParts.where((part) => !_isRefren(song, part)).skip(number - 1).firstOrNull;
}

bool _isRefren(SongRaw song, SongPart part) => part.element == song.refrenPart.element;

/// The editor of the part of a song named by the address
/// ([songPartEditorLocation]), or null when the address names no part of a song of
/// the workshop.
RoutedDialog? songPartEditorDialogAt(BuildContext context, GoRouterState state){
  String? key = state.pathParameters[workshopSongKeyParam];
  SongRaw? song = key == null ? null : AllSongsProvider.of(context).songByKey(key);
  if(song == null) return null;

  String partParam = state.pathParameters[songPartParam] ?? '';
  // The refrain is not dismissed by a tap outside: it is longer to write.
  if(partParam == refrenPartSegment)
    return RoutedDialog((_) => SongPartEditorDialog(song: song, part: song.refrenPart), barrierDismissible: false);

  int? number = int.tryParse(partParam);
  // Only the address as the app writes it.
  if(number == null || '$number' != partParam) return null;
  SongPart? verse = verseOf(song, number);
  if(verse == null) return null;
  return RoutedDialog((_) => SongPartEditorDialog(song: song, part: verse, verseNumber: number));
}

/// The editor of [part] of [song] as a dialog: the check keeps the changes,
/// back (the dialog's, the browser's) or a tap outside drops them.
class SongPartEditorDialog extends StatefulWidget{

  final SongRaw song;
  final SongPart part;

  /// Which verse [part] is (from 1); null for the refrain.
  final int? verseNumber;

  const SongPartEditorDialog({required this.song, required this.part, this.verseNumber, super.key});

  bool get isRefren => verseNumber == null;

  @override
  State<SongPartEditorDialog> createState() => _SongPartEditorDialogState();

}

class _SongPartEditorDialogState extends State<SongPartEditorDialog>{

  late String text = widget.part.getText();
  late String chords = widget.part.chords;
  late bool shifted = widget.part.shift;
  late bool isError = widget.part.isError;

  void confirm(){
    SongPart part = widget.part;
    part.setText(text);
    part.chords = chords;
    part.shift = shifted;
    part.isError = isError;

    // The workshop saves it, the editor under the dialog shows it.
    AllSongsProvider.of(context).edited(widget.song);
    CurrentItemProvider.of(context).notify();
    if(widget.isRefren) RefrenPartProvider.of(context).notify();

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: songDialogWidth,
      child: SongPartEditor(
        initText: text,
        initChords: chords,
        initShifted: shifted,
        isRefren: widget.isRefren,
        verseNumber: widget.verseNumber,
        onTextChanged: (newText, errCount) {
          text = newText;
          isError = errCount != 0;
        },
        onChordsChanged: (newChords, errCount) {
          chords = newChords;
          isError = errCount != 0;
        },
        onShiftedChanged: (newShifted) => shifted = newShifted,
        onConfirm: confirm,
      ),
    ),
  );

}

class SongPartEditor extends StatefulWidget{

  final String initText;
  final String initChords;
  final bool initShifted;

  final bool isRefren;
  /// Which verse this is (from 1), shown in the header; null for the refrain.
  final int? verseNumber;
  final Function(String, int)? onTextChanged;
  final Function(String, int)? onChordsChanged;
  final Function(bool)? onShiftedChanged;

  /// The check: keep the changes.
  final VoidCallback onConfirm;

  const SongPartEditor({this.initText = '', this.initChords = '', this.initShifted = false, this.isRefren = false, this.verseNumber, this.onTextChanged, this.onChordsChanged, this.onShiftedChanged, required this.onConfirm});

  @override
  State<StatefulWidget> createState() => SongPartEditorState();

}

class SongPartEditorState extends State<SongPartEditor>{

  String get initText => widget.initText;
  String get initChord => widget.initChords;
  bool get initShifted => widget.initShifted;
  bool get isRefren => widget.isRefren;
  Function(String, int)? get onTextChanged => widget.onTextChanged;
  Function(String, int)? get onChordsChanged => widget.onChordsChanged;
  Function(bool)? get onShiftedChanged => widget.onShiftedChanged;

  late bool showErrBar;

  /// Czy nad edytorem jest odtwarzacz akordów. Zostaje włączony w kolejnych
  /// oknach, dopóki strona jest otwarta.
  static bool _chordPlayerShown = false;

  String get title {
    if(isRefren) return 'Refren';
    int? number = widget.verseNumber;
    return number == null ? 'Zwrotka' : 'Zwrotka $number';
  }

  @override
  void initState() {
    showErrBar = true;
    super.initState();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Dimen.sideMarg),
    child: SongPartEditorTemplate(
      initText: initText,
      initChord: initChord,
      initShifted: initShifted,
      isRefren: isRefren,
      onTextChanged: onTextChanged,
      onChordsChanged: onChordsChanged,
      onShiftedChanged: onShiftedChanged,
      // Back (the app bar's default) drops the changes, the check keeps them.
      topBuilder: (context, state) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppBarX(
            backgroundColor: cardEnab_(context),
            title: title,
            actions: [
              AppButton(
                icon: Icon(_chordPlayerShown ? MdiIcons.guitarPick : MdiIcons.guitarPickOutline),
                color: _chordPlayerShown ? accent_(context) : null,
                tooltip: _chordPlayerShown ? 'Schowaj gryf' : 'Pokaż gryf',
                onTap: () => setState(() => _chordPlayerShown = !_chordPlayerShown),
              ),
              AppButton(
                icon: Icon(MdiIcons.check),
                onTap: widget.onConfirm,
              ),
            ],
          ),
          _AnimatedReveal(
            shown: _chordPlayerShown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Dimen.defMarg),
              child: PartChordPlayer(chords: ChordsProvider.of(context).controller),
            ),
          ),
        ],
      ),
      bottomBuilder: (context, state) => Column(
        children: [
          ButtonsWidget(
            isRefren: isRefren,
            onAlertTap: () => setState(() => showErrBar = !showErrBar),
            errorsShown: showErrBar,
            onChordsChanged: onChordsChanged,
          ),
          ErrorListWidget(showErrBar),
        ],
      ),
    ),
  );

}

/// [child] wysuwa się (i chowa) pionowo, gdy [shown] się zmienia.
class _AnimatedReveal extends StatelessWidget{

  final bool shown;
  final Widget child;

  const _AnimatedReveal({required this.shown, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 250),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, animation) => SizeTransition(
      sizeFactor: animation,
      axisAlignment: -1,
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: shown ? child : const SizedBox(width: double.infinity),
  );

}
