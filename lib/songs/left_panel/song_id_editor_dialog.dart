import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/app_text_field_hint.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import '../providers.dart';


class SongIdEditorDialog extends StatefulWidget{

  final SongDraft song;

  SongIdEditorDialog(this.song, {super.key});

  @override
  State<StatefulWidget> createState() => SongIdEditorDialogState();

}

class SongIdEditorDialogState extends State<SongIdEditorDialog>{

  SongDraft get song => widget.song;

  bool get isHidden => allSongsProvider.isHidden(song)!;
  SongPool get _pool => isHidden? SongPool.hidden: SongPool.official;

  late WorkshopSongsProvider allSongsProvider;
  late TextEditingController textController;

  @override
  void initState() {
    allSongsProvider = WorkshopSongsProvider.of(context);
    textController = TextEditingController(text: song.pool.withoutIdPrefix(song.id));
    super.initState();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 400,
      child: Padding(
        padding: EdgeInsets.all(Dimen.iconMarg),
        child: Material(
            elevation: 6.0,
            borderRadius: BorderRadius.circular(AppCard.bigRadius),
            child: Padding(
              padding: EdgeInsets.only(top: Dimen.defMarg, bottom: Dimen.defMarg, right: Dimen.defMarg),
              child: ListTile(
                title: Row(
                  children: [
                    Text(_pool.idPrefix, style: AppTextStyle(fontWeight: weightBold, fontSize: Dimen.textSizeBig),),
                    Expanded(
                        child: Consumer<SongFileNameDupErrProvider>(
                          builder: (context, prov, child) => AppTextFieldHint(
                              hint: 'podaj_nazwę_pliku:',
                              hintTop: prov.hasDup(song)?'Nazwa pliku zajęta':'Nazwa pliku',
                              controller: textController,
                              style: TextStyle(color: prov.hasDup(song)?Colors.red:textEnab_(context)),
                              hintStyle: TextStyle(color: hintEnab_(context)),
                              onAnyChanged: (texts){

                                song.id = _pool.idPrefix + texts[0];
                                WorkshopSongsProvider.of(context).edited(song);
                              }
                          ),
                        )
                    )
                  ],
                ),
                trailing: AppButton(
                    icon: Icon(MdiIcons.check, color: iconEnab_(context)),
                    onTap: (){
                      BindTitleFileNameProvider.of(context).setSetBasedOnSong(song);
                      Navigator.pop(context);
                    }
                ),
              ),
            )
        ),
      ),
    ),
  );

}

void showSongIdEditorDialog(BuildContext context, SongDraft song) => showDialog(
  context: context,
  builder: (context) => SongIdEditorDialog(song)
);