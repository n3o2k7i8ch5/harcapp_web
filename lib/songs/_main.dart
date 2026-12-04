import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_classes/common.dart';
import 'package:harcapp_web/common/base_scaffold.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_web/songs/song_contribution_rules_acceptance_manager.dart';
import 'package:harcapp_web/songs/song_editor_panel.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';
import 'package:provider/provider.dart';

import '../consts.dart';
import 'left_panel/left_panel.dart';

/// Warsztat piosenek. Pokazuje piosenkę z adresu strony ([workshopSongKey], patrz
/// [SongFromAddress]) — albo żadnej.
class SongsPage extends StatefulWidget{

  final bool openDrawerIfCollapsed;

  /// Klucz pokazanej piosenki ([AllSongsProvider.keyOf]) z adresu strony.
  final String? workshopSongKey;

  const SongsPage({this.openDrawerIfCollapsed = true, this.workshopSongKey, super.key});

  @override
  State<StatefulWidget> createState() => SongsPageState();
  
}

class SongsPageState extends State<SongsPage>{

  static const double collapseWidth = AppLayout.collapseWidth;

  bool get openDrawerIfCollapsed => widget.openDrawerIfCollapsed;

  late GlobalKey<ScaffoldState> scaffoldKey;

  Future<void> tryOpenDrawerIfCollapsed() async {
    // Z piosenką w adresie lista nie zasłania od razu tej piosenki.
    if(!openDrawerIfCollapsed || widget.workshopSongKey != null || MediaQuery.of(context).size.width>collapseWidth)
      return;

    await Future.delayed(Duration.zero);

    scaffoldKey.currentState?.openDrawer();
  }

  void asyncInitState() async {
    await SongContributionRulesAcceptanceManager.ensureRulesAccepted(context);
    if(!mounted) return;
    // Warsztat wraca z przeglądarki taki, jaki był — z ewentualnymi
    // powtórzonymi nazwami plików do pokazania.
    if(AllSongsProvider.of(context).length > 0)
      SongFileNameDupErrProvider.of(context).checkAllDups(context);
  }

  @override
  void initState() {

    scaffoldKey = GlobalKey();
    post(tryOpenDrawerIfCollapsed);

    post(asyncInitState);
    super.initState();
  }
  
  @override
  Widget build(BuildContext context) => SongFromAddress(
    workshopSongKey: widget.workshopSongKey,
    child: LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints){

        bool drawerAlwaysVisible = constraints.maxWidth>collapseWidth;
        final double margin = pageMargin(context);

        return BaseScaffold(
          scaffoldKey: scaffoldKey,
          backgroundColor: background_(context),
          drawer: drawerAlwaysVisible?
          null:
          Drawer(
            backgroundColor: background_(context),
            child: Padding(
              padding: EdgeInsets.only(left: margin, right: margin, bottom: margin),
              child: LeftPanel(
                onItemTap: (index) => Navigator.pop(context),
                withBackButton: true,
              ),
            ),
            width: drawerWidth,
          ),
          body: Consumer<SongPreviewProvider>(
            builder: (context, songPreviewProv, child) => Row(
              children: [

                if(drawerAlwaysVisible)
                  SizedBox(
                      width: drawerWidth,
                      child: Padding(
                        padding: EdgeInsets.only(left: margin, right: margin, bottom: margin),
                        child: LeftPanel(),
                      )
                  ),

                Expanded(
                    child: Padding(
                        padding: drawerAlwaysVisible?
                        EdgeInsets.only(right: margin, bottom: margin):
                        EdgeInsets.only(left: margin, right: margin, bottom: margin),

                        child: SongEditorPanel(workspaceAlwaysVisible: drawerAlwaysVisible)
                    )
                ),

                if(constraints.maxWidth>1280 && songPreviewProv.showSong)
                  SizedBox(
                    width: songPreviewWidth,
                    child: Padding(
                        padding: EdgeInsets.only(bottom: margin, right: margin),
                        child:
                        SongPreviewWidget()
                    ),
                  )
              ],
            ),
          )
        );
      }
    ),
  );

}