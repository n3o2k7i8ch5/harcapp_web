import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_bar.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/error_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/song_part_editor_template.dart';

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

  const SongPartEditor({this.initText = '', this.initChords = '', this.initShifted = false, this.isRefren = false, this.verseNumber, this.onTextChanged, this.onChordsChanged, this.onShiftedChanged});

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
      topBuilder: (context, state) => AppBarX(
        backgroundColor: cardEnab_(context),
        title: title,
        actions: [
          AppButton(
            icon: Icon(MdiIcons.check),
            onTap: () => Navigator.pop(context, true),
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
