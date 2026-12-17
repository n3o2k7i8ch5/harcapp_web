import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_bar.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/comm_widgets/dialog/base.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/left_panel/song_from_editor_text.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';

/// JSON piosenki pokazujemy z wcięciem 4 spacji - tak samo przy pierwszym
/// wypełnieniu pola, jak i przy "wyczyść".
const JsonEncoder _songJsonEncoder = JsonEncoder.withIndent('    ');

class SongJsonEditorDialog extends StatefulWidget{

  final SongDraft? song;
  final void Function()? onSaved;

  const SongJsonEditorDialog(this.song, {this.onSaved, super.key});

  @override
  State<StatefulWidget> createState() => SongJsonEditorDialogState();

}

class SongJsonEditorDialogState extends State<SongJsonEditorDialog> {

  SongDraft? get song => widget.song;

  late TextEditingController controller;

  @override
  void initState() {
    controller = TextEditingController(
        text: song == null
            ? ''
            : _songJsonEncoder.convert(song!.toMap(withPiosenkomatData: true))
    );
    super.initState();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [

      AppBarX(
        title: 'Edytor kodu',
        actions: [

          AppButton(
            icon: Icon(MdiIcons.formatIndentIncrease),
            onTap: cleanupText
          ),

          AppButton(
            icon: Icon(MdiIcons.check),
            onTap: save
          ),

        ],
      ),

      Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: Dimen.defMarg, right: Dimen.defMarg),
            child: TextField(
              minLines: 10,
              maxLines: null,
              controller: controller,
              style: TextStyle(color: textEnab_(context)),
              decoration: InputDecoration(
                hintText: 'Wpisz lub wklej kod piosenki',
                hintStyle: TextStyle(color: hintEnab_(context)),
                border: InputBorder.none
              ),
            ),
          )
      ),

    ],
  );

  void cleanupText(){
    try {
      String prettyText = _songJsonEncoder.convert(jsonDecode(controller.text));
      controller.text = prettyText;
    } catch(e){
      AppScaffold.showMessage(context, text: 'Błędny kod piosenki.');
    }
  }

  void save(){

    final parsedSong = songFromEditorText(controller.text,
        editedId: song?.id,
        withPerformer: BindTitleFileNameProvider.of(context).bindPerformer);
    if(parsedSong == null){
      AppScaffold.showMessage(context, text: 'Błędny kod piosenki.');
      return;
    }

    SongDraft? existing = song;
    if(existing == null){
      WorkshopSongsProvider.of(context).addOff(parsedSong);
      widget.onSaved?.call();
      openSong(context, parsedSong);
    } else {
      existing.set(parsedSong);
      WorkshopSongsProvider.of(context).set(existing, existing.isHidden);
      widget.onSaved?.call();
      openSong(context, existing);
    }

    Navigator.pop(context);
  }

}

void showSongJsonEditorDialog(BuildContext context, SongDraft song) => openBaseDialog(
  context: context,
  maxWidth: songDialogWidth,
  builder: (context) => SongJsonEditorDialog(song)
);