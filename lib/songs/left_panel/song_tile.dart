import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_widgets/app_tooltip.dart';
import 'package:harcapp_core/comm_classes/app_navigator.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_dropdown.dart';
import 'package:harcapp_core/comm_widgets/dialog/alert_dialog.dart';
import 'package:harcapp_core/comm_widgets/dialog/app_dialog.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/similarity/similarity_widgets.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/piosenkomat_pills.dart';
import 'package:harcapp_core/song_book/song_pool.dart';
import 'package:harcapp_web/consts.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import '../similar_song_banner.dart';
import 'code_editor_dialog.dart';
import '../providers.dart';
import '../song_address.dart';
import 'contrib_rules_dialog.dart';
import 'song_id_editor_dialog.dart';

class SongTile extends StatefulWidget{

  final SongDraft song;
  final ScrollController controller;
  final void Function()? onTap;

  const SongTile(this.song, this.controller, {this.onTap, Key? key}):super(key: key);

  @override
  State<StatefulWidget> createState() => SongTileState();
}

class SongTileState extends State<SongTile>{

  SongDraft get song => widget.song;

  static const String HINT_FILE_TITLE = 'Brak tytułu.';
  static const String HINT_FILE_NAME = 'Brak nazwy pliku.';

  @override
  Widget build(BuildContext context) => Consumer2<SongFileNameDupErrProvider, CurrentItemProvider>(
    builder: (context, songFileNameDupErrProv, currItemProv, child){

      String title = song.title;
      if(title.length==0) title = HINT_FILE_TITLE;

      String lclId = song.id;
      if(lclId.length==0) lclId = HINT_FILE_NAME;

      return ListTile(
        onTap: () {
          openSong(context, song);
          widget.onTap?.call();
        },
        title: Row(
          children: [

            // Ten sam wynik, co belka nad edytorem: najsilniejsze trafienie
            // z apki i z warsztatu, kolor po poziomie. Wynik jest cache'owany
            // w providerze, więc lista nie liczy niczego dwa razy.
            Consumer<SimilarSongProvider>(
              builder: (context, simProv, child){
                MatchLevel? level = simProv.strongestLevelFor(song);
                if(level == null) return const SizedBox.shrink();

                return Padding(
                  padding: EdgeInsets.only(right: Dimen.defMarg),
                  child: AppTooltip(
                    message: 'Podobna piosenka: ${level.text}',
                    child: Icon(SimilarSongBanner.icon, color: matchLevelColor(level)),
                  ),
                );
              },
            ),

            if(song.contributorData != null)
            Padding(
              padding: EdgeInsets.only(right: Dimen.defMarg),
              child: AppTooltip(
                message: 'Piosenka o potwierdzonym regulaminie współtwórców',
                child: Icon(MdiIcons.scriptTextKeyOutline),
              )
            ),

            Expanded(
              child: Text(
                title,
                // Piosenka zgaszona przy przeglądzie („Do odrzucenia”) —
                // przekreślona i przygaszona, żeby z listy było widać, co
                // odpada, bez otwierania każdej. Przebudowa idzie przez
                // CurrentItemProvider, który przełącznik woła po zmianie.
                style: song.piosenkomatData?.rejected == true
                    ? AppTextStyle(
                        fontSize: Dimen.textSizeBig,
                        color: hintEnab_(context),
                        decoration: TextDecoration.lineThrough,
                      )
                    : AppTextStyle(fontSize: Dimen.textSizeBig),
                maxLines: 1,
                overflow: TextOverflow.ellipsis
              )
            )

          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lclId,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                color:
                lclId==HINT_FILE_NAME || songFileNameDupErrProv.hasDup(song)?
                Colors.red:hintEnab_(context),
                // Przekreślone razem z tytułem, gdy piosenka odpada.
                decoration: song.piosenkomatData?.rejected == true
                    ? TextDecoration.lineThrough
                    : null,
              )
            ),
            // Badge POPRAWKA i pastylki uwag piosenkomatu.
            if(song.piosenkomatData case final data?)
              PiosenkomatPills(data, compact: true, padding: EdgeInsets.only(top: Dimen.defMarg/2)),
          ],
        ),
        selected: currItemProv.song == song,
        selectedTileColor: backgroundIcon_(context),
        trailing: _MoreButton(song: song),
      );

    },
  );

}

enum _MoreButtonItem implements IconTextEnum {
  editId,
  editCode,
  makeHidden,
  makeNotHidden,
  confirmContribRules,
  delete;

  @override
  IconData get icon {
    switch(this){
      case _MoreButtonItem.editId: return MdiIcons.formTextbox;
      case _MoreButtonItem.editCode: return MdiIcons.codeTags;
      case _MoreButtonItem.makeHidden: return MdiIcons.eyeOffOutline;
      case _MoreButtonItem.makeNotHidden: return MdiIcons.eyeOutline;
      case _MoreButtonItem.confirmContribRules: return MdiIcons.scriptTextKeyOutline;
      case _MoreButtonItem.delete: return MdiIcons.trashCanOutline;
    }
  }

  @override
  String get text {
    switch(this){
      case _MoreButtonItem.editId:
        return 'Edytuj identyfikator';
      case _MoreButtonItem.editCode:
        return 'Edytuj kod';
      case _MoreButtonItem.makeHidden:
        return 'Ukryj';
      case _MoreButtonItem.makeNotHidden:
        return 'Pokaż';
      case _MoreButtonItem.confirmContribRules:
        return 'Potwierdź regulamin';
      case _MoreButtonItem.delete:
        return 'Usuń';
    }
  }

}

class _MoreButton extends StatelessWidget{

  final SongDraft song;

  const _MoreButton({required this.song});

  void switchHidden(BuildContext context){
    final SongPool to = song.isHidden? SongPool.official: SongPool.hidden;
    song.id = to.idPrefix + song.pool.withoutIdPrefix(song.id);

    WorkshopSongsProvider.of(context).set(song, song.isHidden);
  }

  void deleteSong(BuildContext context) => showAlertDialog(
    context: context,
    content: 'Czy na pewno chcesz <b>usunać</b> piosenkę "<b>${song.title}</b>"?',
    title: 'Ostrożnie...',
    buttons: [
      AppDialogButton(
          text: 'Usuń',
          onTap: (){
            changeWorkshopSongs(context, (workshop) => workshop.remove(song));
            popPage(context);
          }
      ),
      AppDialogButton(
        text: 'Jednak nie',
        onTap: () => popPage(context),
      ),
    ],
    maxWidth: appDialogMaxWidth
  );

  @override
  Widget build(BuildContext context) => AppDropdown<_MoreButtonItem>(
    child: Icon(MdiIcons.dotsVertical),
    onSelected: (_MoreButtonItem item) {
      switch(item){
        case _MoreButtonItem.editId:
          showSongIdEditorDialog(context, song);
          break;
        case _MoreButtonItem.editCode:
          showCodeEditorDialog(context, song);
          break;
        case _MoreButtonItem.makeHidden:
        case _MoreButtonItem.makeNotHidden:
          switchHidden(context);
          break;
        case _MoreButtonItem.confirmContribRules:
          showContribRulesDialog(context, song);
          break;
        case _MoreButtonItem.delete:
          deleteSong(context);
          break;
      }
    },
    items: [
      _MoreButtonItem.editId,
      _MoreButtonItem.editCode,
      song.isHidden?_MoreButtonItem.makeNotHidden:_MoreButtonItem.makeHidden,
      _MoreButtonItem.confirmContribRules,
      _MoreButtonItem.delete,
    ],
  );

}