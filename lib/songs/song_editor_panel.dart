import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/title_show_row_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/contributor_ref_list_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/piosenkomat_header_widget.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/add_buttons_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/basic_data_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/refren_template.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/scroll_to_bottom.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_origins_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_parts_list_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/tags_widget.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/router.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/similar_song_banner.dart';
import 'package:harcapp_web/songs/song_editor_no_song_widget.dart';
import 'package:harcapp_web/songs/song_part_editor.dart';
import 'package:provider/provider.dart';

import '../consts.dart';

class SongEditorPanel extends StatefulWidget{

  final bool workspaceAlwaysVisible;

  const SongEditorPanel({required this.workspaceAlwaysVisible});

  @override
  State<StatefulWidget> createState() => SongEditorPanelState();

}

class SongEditorPanelState extends State<SongEditorPanel>{

  static const double SEPARATOR_HEIGHT = 42;

  late ScrollController scrollController;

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

  void _updateBindingIfNeeded(BuildContext context) {
    final bindProv = BindTitleFileNameProvider.of(context);
    if (bindProv.bindTitle) {
      CurrentItemProvider.of(context).setLclIdFromTitleAndPerformer(withPerformer: bindProv.bindPerformer);
      SongFileNameDupErrProvider.of(context).checkAllDups(context);
    }
  }

  /// Which verse (from 1) the part at [index] of the song is: the refrains
  /// in between are not counted.
  static int _verseNumber(SongRaw song, int index) => song.songParts
      .take(index + 1)
      .where((part) => part.element != song.refrenPart.element)
      .length;

  Future<void> _editPart({
    required BuildContext context,
    required dynamic part,
    required VoidCallback onAfterChange,
    int? verseNumber,
    bool barrierDismissible = true,
  }) async {
    String text = part.getText();
    String chords = part.chords;
    bool shifted = part.shift;
    bool isError = part.isError;

    // Only the check button keeps the changes; back (the dialog's, the
    // browser's) or a tap outside drops them.
    final bool? confirmed = await showRoutedDialog<bool>(
      context,
      location: pathSongPartEditorOf(AllSongsProvider.of(context).keyOf(CurrentItemProvider.of(context).song)!),
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) => Center(
        child: SizedBox(
          width: songDialogWidth,
          child: SongPartEditor(
            initText: text,
            initChords: chords,
            initShifted: shifted,
            isRefren: part.isRefren(dialogContext),
            verseNumber: verseNumber,
            onTextChanged: (newText, errCount) {
              text = newText;
              isError = errCount != 0;
            },
            onChordsChanged: (newChords, errCount) {
              chords = newChords;
              isError = errCount != 0;
            },
            onShiftedChanged: (newShifted) {
              shifted = newShifted;
            },
          ),
        ),
      ),
    );

    if(confirmed != true) return;

    part.setText(text);
    part.chords = chords;
    part.shift = shifted;
    part.isError = isError;
    onAfterChange();
  }

  @override
  Widget build(BuildContext context) => Consumer2<SongEditorPanelProvider, SongPreviewProvider>(
    builder: (context, prov, showSongProv, child){

      if(!showSongProv.showSong)
        return Padding(
          padding: EdgeInsets.only(top: 54.0),
          child: SongEditorNoSongWidget(workspaceAlwaysVisible: widget.workspaceAlwaysVisible),
        );

      return Stack(
        children: [
          Consumer2<SimilarSongProvider, CurrentItemProvider>(
            builder: (context, simProv, currProv, _){
              bool bannerVisible = similarSongBannerVisible(simProv, currProv);
              return AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(top: bannerVisible ? _bannerSpace : 0),
                child: _buildPartsList(context, currProv),
              );
            },
          ),
          Positioned(
            top: Dimen.iconMarg * 2,
            left: 0,
            right: 0,
            child: SimilarSongBanner(),
          ),
        ],
      );
    },
  );

  static const double _bannerSpace = Dimen.iconMarg * 2 + Dimen.iconFootprint + Dimen.defMarg;

  Widget _buildPartsList(BuildContext context, CurrentItemProvider currItemProv) => SongPartsListWidget(
        maxDialogWidth: appDialogMaxWidth,
        onPartTap: (index) async {
          await _editPart(
            context: context,
            part: currItemProv.song.songParts[index],
            verseNumber: _verseNumber(currItemProv.song, index),
            onAfterChange: () => currItemProv.notify(),
          );
        },
        controller: scrollController,
        header: Column(
          children: [

            SizedBox(height: Dimen.iconMarg),

            // Karta piosenkomatu — tylko przy piosenkach z jego plików:
            // werdykt, badge POPRAWKA (z tytułem poprawianej piosenki),
            // pastylki z uwagami, rozmowa z autorem i pole odpowiedzi.
            Consumer<SimilarSongProvider>(
              builder: (context, simProv, _) => PiosenkomatHeaderWidget(
                padding: EdgeInsets.only(bottom: Dimen.defMarg),
                titleOfAppSong: (id) => simProv.byId(id)?.title,
              ),
            ),

            TitleShortcutRowWidget(
              title: 'Identyfikator piosenki',
              textAlign: TextAlign.left,
            ),

            Material(
              color: backgroundIcon_(context),
              borderRadius: BorderRadius.circular(AppCard.bigRadius),
              clipBehavior: Clip.hardEdge,
              child: Column(
                children: [

                  Consumer<BindTitleFileNameProvider>(
                    builder: (context, prov, child) => _BindIdToggleRow(
                      label: 'Powiąż z tytułem',
                      value: prov.bindTitle,
                      onChanged: (value){
                        prov.bindTitle = value;
                        if(prov.bindTitle)
                          CurrentItemProvider.of(context).setLclIdFromTitleAndPerformer(withPerformer: prov.bindPerformer);
                        SongFileNameDupErrProvider.of(context).checkAllDups(context);
                      },
                    ),
                  ),

                  Divider(height: 1, color: hintEnab_(context).withValues(alpha: 0.12)),

                  Consumer2<BindTitleFileNameProvider, CurrentItemProvider>(
                    builder: (context, bindTitleFileNameProv, currItemProv, child){
                      bool hasPerformer = currItemProv.performersController.isContentNotEmpty;
                      return _BindIdToggleRow(
                        label: 'Powiąż z wykonawcą',
                        value: hasPerformer && bindTitleFileNameProv.bindPerformer,
                        onChanged: !hasPerformer ? null : (value){
                          bindTitleFileNameProv.bindPerformer = value;
                          if(bindTitleFileNameProv.bindTitle)
                            CurrentItemProvider.of(context).setLclIdFromTitleAndPerformer(withPerformer: value);
                          SongFileNameDupErrProvider.of(context).checkAllDups(context);
                        },
                      );
                    },
                  ),

                ],
              ),
            ),

            SizedBox(height: Dimen.defMarg),

            TitleShortcutRowWidget(
              title: 'Info. ogólne',
              textAlign: TextAlign.left,
            ),

            SizedBox(height: Dimen.defMarg),

            BasicDataWidget(
              onChangedTitle: (String text) => _updateBindingIfNeeded(context),
              onChangedHiddenTitles: (List<String> texts) => currItemProv.notify(),
              onChangedAuthor: (List<String> texts) => currItemProv.notify(),
              onChangedComposer: (List<String> texts) => currItemProv.notify(),
              onChangedPerformer: (List<String> texts){
                currItemProv.notify();
                _updateBindingIfNeeded(context);
              },
              onChangedYT: (String? text) => currItemProv.notify(),
            ),

            const SizedBox(height: Dimen.defMarg),

            SongOriginsWidget(
              onChanged: (_) => currItemProv.notify(),
            ),

            const SizedBox(height: Dimen.defMarg),

            const ContributorRefListWidget(),

            const SizedBox(height: Dimen.defMarg),

            SongTagsWidget(
              linear: false,
              // Z powiadomieniem: przez [CurrentItemProvider] warsztat
              // dowiaduje się o każdej zmianie w edytorze, tagów też.
              onChanged: (List<String> tags) => currItemProv.setTags(tags),
            ),

            SizedBox(height: SEPARATOR_HEIGHT),

            RefrenTemplate(
                accentColor: iconEnab_(context),
                onPartTap: () async {
                  final part = currItemProv.song.refrenPart;
                  await _editPart(
                    context: context,
                    part: part,
                    onAfterChange: () {
                      currItemProv.notify();
                      Provider.of<RefrenPartProvider>(context, listen: false).notify();
                    },
                    barrierDismissible: false,
                  );
                }
            ),

            SizedBox(height: SEPARATOR_HEIGHT),

            TitleShortcutRowWidget(
              title: 'Struktura piosenki',
              textAlign: TextAlign.left,
            )

          ],
        ),
        footer: Material(
          elevation: AppCard.bigElevation,
          borderRadius: BorderRadius.circular(AppCard.bigRadius),
          color: cardEnab_(context),
          child: AddButtonsWidget(onPressed: () => scrollToBottom(scrollController)),
        ),
      );

}

class _BindIdToggleRow extends StatelessWidget {

  final String label;
  final bool value;
  final void Function(bool)? onChanged;

  const _BindIdToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    bool disabled = onChanged == null;
    return InkWell(
      onTap: disabled ? null : () => onChanged!(!value),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: Dimen.iconMarg,
          vertical: Dimen.defMarg,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyle(
                  color: disabled
                      ? textDisab_(context)
                      : (value ? textEnab_(context) : hintEnab_(context)),
                  fontSize: Dimen.textSizeBig,
                ),
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    );
  }

}