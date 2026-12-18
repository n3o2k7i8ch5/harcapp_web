import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_core/comm_widgets/title_show_row_widget.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

class SongListTileWidget extends StatelessWidget{

  static const double height = Dimen.iconFootprint;

  /// Samo „18”, a przy przeglądzie z odrzuconymi — „11 z 18”.
  static String _countText(WorkshopSongsProvider prov){
    final goingIn = prov.goingInCount;
    if(goingIn == prov.length) return '${prov.length}';
    return '$goingIn z ${prov.length}';
  }

  final TextAlign textAlign;
  final bool showDuplicated;
  final bool withBackButton;

  const SongListTileWidget({this.textAlign = TextAlign.start, this.showDuplicated = true, this.withBackButton = false, Key? key}):super(key: key);

  @override
  Widget build(BuildContext context) => Consumer<WorkshopSongsProvider>(
      builder: (context, allSongsProv, child) =>
          Row(
            children: [

              if(withBackButton)
                AppButton(
                    icon: Icon(MdiIcons.arrowLeft),
                    onTap: () => Navigator.pop(context)
                ),

              // Licznik przez `CurrentItemProvider`, bo przełącznik werdyktu
              // przy przeglądzie notyfikuje właśnie jego — piosenki są te same
              // obiekty, więc przeliczenie widzi zmianę od razu.
              IntrinsicWidth(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => EmailSongUnlockProvider.of(context).registerClick(),
                  child: Consumer<CurrentItemProvider>(
                    builder: (context, _, __) => TitleShortcutRowWidget(
                      title: 'Piosenki (${_countText(allSongsProv)})',
                      textAlign: textAlign,
                    ),
                  ),
                ),
              ),

              if(showDuplicated)
                Consumer<SongIdErrProvider>(
                    builder: (context, prov, child) => AnimatedOpacity(
                      opacity: prov.count==0?0:1,
                      duration: Duration(milliseconds: 300),
                      child: SimpleButton.from(
                          textColor: Colors.red,
                          icon: MdiIcons.alertCircleOutline,
                          text: '${prov.count}',
                          onTap: prov.count==0?null:() => AppScaffold.showMessage(
                            context,
                            text: 'Liczba piosenek, które blokują zapis: ${prov.count}.'
                                '${prov.duplicateIds.isEmpty? '': '\nTa sama nazwa: ${prov.duplicateIds.map((s) => '<b>$s</b>').join(', ')}'}'
                                '${prov.poolErrIds.isEmpty? '': '\nPrzedrostek nie pasuje do przełącznika oficjalna/ukryta: ${prov.poolErrIds.map((s) => '<b>$s</b>').join(', ')}'}',
                          )
                      ),
                    )
                ),

              Consumer<SimilarSongProvider>(
                builder: (context, prov, child) => prov.appError == null
                    ? const SizedBox.shrink()
                    : SimpleButton.from(
                        textColor: Colors.red,
                        icon: MdiIcons.alertOctagonOutline,
                        text: 'Śpiewnik apki',
                        onTap: () => AppScaffold.showMessage(context, text: prov.appError!),
                      ),
              ),

              Expanded(child: Container()),

              SizedBox(height: Dimen.iconFootprint + 2*Dimen.defMarg),

              if(allSongsProv.length>0)
                SimpleButton.from(
                    context: context,
                    margin: EdgeInsets.symmetric(vertical: Dimen.defMarg),
                    onTap: () => AppScaffold.showMessage(context,
                      text: 'Przytrzymaj, by usunąć wszystkie piosenki',
                    ),
                    onLongPress: () => changeWorkshopSongs(context, (workshop) => workshop.clear()),
                    icon: MdiIcons.close,
                    text: 'Zeruj'
                )

            ],
          )
  );

}