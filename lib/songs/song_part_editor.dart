import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/song_part_editor.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';

/// The editor of the part of a song named by the address
/// ([songPartEditorLocation]), or null when the address names no part of a song of
/// the workshop.
RoutedDialog? songPartEditorDialogAt(BuildContext context, GoRouterState state){
  String? key = state.pathParameters[workshopSongKeyParam];
  SongDraft? song = key == null ? null : WorkshopSongsProvider.of(context).songByKey(key);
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

  final SongDraft song;
  final SongPart part;

  /// Which verse [part] is (from 1); null for the refrain.
  final int? verseNumber;

  const SongPartEditorDialog({required this.song, required this.part, this.verseNumber, super.key});

  bool get isRefren => verseNumber == null;

  @override
  State<SongPartEditorDialog> createState() => _SongPartEditorDialogState();

}

class _SongPartEditorDialogState extends State<SongPartEditorDialog>{

  // The draft: kept only by the check.
  late String text = widget.part.getText();
  late String chords = widget.part.chords;
  late bool shifted = widget.part.shift;
  late bool isError = widget.part.isError;

  void _onChordsChanged(String newChords, int errCount){
    chords = newChords;
    isError = errCount != 0;
  }

  void confirm(){
    SongPart part = widget.part;
    part.setText(text);
    part.chords = chords;
    part.shift = shifted;
    part.isError = isError;

    // The workshop saves it, the editor under the dialog shows it.
    WorkshopSongsProvider.of(context).edited(widget.song);
    CurrentItemProvider.of(context).notify();
    if(widget.isRefren) RefrenPartProvider.of(context).notify();

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: songDialogWidth,
      child: Padding(
        padding: const EdgeInsets.all(Dimen.sideMarg),
        child: SongPartEditor(
          title: songPartTitle(widget.verseNumber),
          initText: widget.part.getText(),
          initChords: widget.part.chords,
          initShifted: widget.part.shift,
          isRefren: widget.isRefren,
          onTextChanged: (newText, errCount){
            text = newText;
            isError = errCount != 0;
          },
          onChordsChanged: _onChordsChanged,
          onShiftedChanged: (newShifted) => shifted = newShifted,
          // Back (the app bar's default) drops the changes, the check keeps them.
          onConfirm: confirm,
        ),
      ),
    ),
  );

}
