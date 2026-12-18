import 'dart:convert';
import 'package:harcapp_core/comm_widgets/app_tooltip.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_widgets/app_dropdown.dart';
import 'package:harcapp_core/comm_widgets/dialog/base.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/comm_widgets/floating_container.dart';
import 'package:harcapp_core/comm_widgets/search_field.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_web/songs/left_panel/song_tile.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_web/song_book/song_stores.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import 'song_json_editor_dialog.dart';
import 'import_conflict_dialog.dart';
import 'import_selection_dialog.dart';
import 'progress_dialog.dart';
import '../song_file_drop.dart';
import 'email_song_dialog.dart';
import '../new_song_buttons.dart';

enum NewSongType implements IconTextEnum{
  importSongs,
  newSong,
  newSongExample,
  newSongFromJson,
  newSongEmpty,
  newSongFromEmail;

  IconData get icon{
    switch(this){
      case NewSongType.importSongs: return MdiIcons.trayArrowUp;
      case NewSongType.newSong: return MdiIcons.musicNotePlus;
      case NewSongType.newSongExample: return MdiIcons.musicCircleOutline;
      case NewSongType.newSongFromJson: return MdiIcons.codeBraces;
      case NewSongType.newSongEmpty: return MdiIcons.squareRoundedOutline;
      case NewSongType.newSongFromEmail: return MdiIcons.emailOutline;
    }
  }

  String get text{
    switch(this){
      case NewSongType.importSongs: return 'Importuj piosenki';
      case NewSongType.newSong: return 'Nowa piosenka';
      case NewSongType.newSongExample: return 'Przykładowa piosenka';
      case NewSongType.newSongFromJson: return 'Piosenka z kodu';
      case NewSongType.newSongEmpty: return 'Pusta piosenka';
      case NewSongType.newSongFromEmail: return 'Piosenka z mejla';
    }
  }

  /// Akcja kryjąca się za danym typem. `newSong` to tylko rozwijane menu -
  /// samo w sobie nic nie robi.
  void handle(BuildContext context){
    switch(this){
      case NewSongType.importSongs: handleImportSongsTap(context); break;
      case NewSongType.newSong: break;
      case NewSongType.newSongExample: handleExampleSongTap(context); break;
      case NewSongType.newSongFromJson: handleNewSongFromJson(context); break;
      case NewSongType.newSongEmpty: handleNewSongEmptyTap(context); break;
      case NewSongType.newSongFromEmail: handleNewSongFromEmail(context); break;
    }
  }
}

class SongListView extends StatefulWidget{

  final void Function(int)? onItemTap;

  const SongListView({this.onItemTap});

  @override
  State<StatefulWidget> createState() => SongListViewState();

}

class SongListViewState extends State<SongListView>{

  late ScrollController controller;

  @override
  void initState() {
    controller = ScrollController();
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SongFileDropZone(
    child: Consumer<WorkshopSongsProvider>(
      builder: (context, allSongsProv, child) =>
      allSongsProv.length==0?
      NoSongsWidget():
      Column(
        children: [

          Expanded(
            child: Consumer3<WorkshopSongsProvider, CurrentItemProvider, SearchListProvider>(
                builder: (context, allSongsProv, currItemProv, searchListProv, child) =>
                    CustomScrollView(
                      controller: controller,
                      physics: BouncingScrollPhysics(),
                      slivers: [

                        FloatingContainer.child(
                            child: Padding(
                              padding: EdgeInsets.all(Dimen.defMarg),
                              child: SearchField(
                                hint: 'Szukaj',
                                margin: EdgeInsets.zero,
                                color: background_(context),
                                onChanged: searchListProv.changeSearchPhrase,
                                onTextCleared: () => searchListProv.changeSearchPhrase(''),
                              ),
                            ),
                            height: Dimen.iconFootprint + 2*Dimen.defMarg
                        ),

                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                                  (context, index) => SongTile(
                                searchListProv.get(index)!,
                                controller,
                                onTap: () => widget.onItemTap?.call(index),
                              ),
                              childCount: searchListProv.length
                          ),
                        )

                      ],
                    )
            ),
          ),

          Material(
            clipBehavior: Clip.hardEdge,
            color: cardEnab_(context),
            child: Container(
              color: backgroundIcon_(context),
              child: SizedBox(
                height: Dimen.iconFootprint,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [

                    Expanded(
                        child: AppTooltip(
                          message: 'Importuj piosenki',
                          child: SimpleButton(
                              radius: 0,
                              child: Icon(NewSongType.importSongs.icon),
                              onTap: () => handleImportSongsTap(context)
                          ),
                        )
                    ),

                    Expanded(
                      child: AppTooltip(
                          message: 'Nowa piosenka',
                          child: Consumer<EmailSongUnlockProvider>(
                            builder: (context, emailUnlockProv, _) => AppDropdown<NewSongType>(
                                child: SimpleButton.from(
                                    context: context,
                                    margin: EdgeInsets.zero,
                                    radius: null,
                                    icon: NewSongType.newSong.icon,
                                    onTap: null
                                ),
                                onSelected: (value) => value.handle(context),
                                items: [
                                  NewSongType.newSongExample,
                                  NewSongType.newSongFromJson,
                                  NewSongType.newSongEmpty,
                                  if(emailUnlockProv.unlocked)
                                    NewSongType.newSongFromEmail,
                                ]
                            ),
                          )

                      ),
                    )

                  ],
                ),
              ),
            ),
          )

        ],
      )
    ),
  );

}

class NoSongsWidget extends StatelessWidget{

  static const double paddingVal = 32.0;

  const NoSongsWidget();

  @override
  Widget build(BuildContext context) => Center(
    child: ListView(
      padding: const EdgeInsets.all(paddingVal),
      shrinkWrap: true,
      children: [

        NewSongButton(NewSongType.importSongs),

        SizedBox(height: Dimen.sideMarg),

        Icon(MdiIcons.circleMedium, color: hintEnab_(context)),

        SizedBox(height: Dimen.sideMarg),

        NewSongButton(NewSongType.newSongExample),

        NewSongButton(NewSongType.newSongEmpty),

        Consumer<EmailSongUnlockProvider>(
          builder: (context, prov, _) => prov.unlocked?
          NewSongButton(NewSongType.newSongFromEmail):
          const SizedBox.shrink(),
        ),

        NewSongButton(NewSongType.newSongFromJson),

      ],
    ),
  );

}

void handleImportSongsTap(BuildContext context) async {

  final PlatformFile? file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: [kSongFileExtension],
  );

  if(file==null)
    return;

  importSongsFromFiles(context, [await file.readAsBytes()]);

}

Future<void> importSongsFromFiles(BuildContext context, List<Uint8List> filesBytes) async {

  List<SongDraft> parsedSongs = [];
  Map<SongDraft, bool> hiddenMap = {};

  await runWithProgress(
      context,
      text: filesBytes.length == 1? 'Wczytywanie pliku...': 'Wczytywanie plików...',
      work: (){
        for(Uint8List bytes in filesBytes){
          var (List<SongDraft> songs, Map<SongDraft, bool> map) = parseSongsFromBytes(context, bytes);
          parsedSongs.addAll(songs);
          hiddenMap.addAll(map);
        }
      }
  );

  if(parsedSongs.isEmpty) return;
  if(!context.mounted) return;

  showImportSelectionDialog(
      context,
      songs: parsedSongs,
      onImport: (selectedSongs) => handleSelectedSongsImport(
          context,
          selectedSongs,
          {for(SongDraft song in selectedSongs) song: hiddenMap[song]!}
      )
  );

}

/// Wpuszcza wybrane piosenki do warsztatu, a o każdą, która zastaje w nim
/// piosenkę o tym samym id, najpierw pyta: zastąpić, pominąć czy zostawić obie.
void handleSelectedSongsImport(BuildContext context, List<SongDraft> songs, Map<SongDraft, bool> hiddenMap){

  List<ImportConflict> conflicts =
      findImportConflicts(songs, WorkshopSongsProvider.of(context).songs);

  if(conflicts.isEmpty){
    addImportedSongs(context, songs, hiddenMap);
    return;
  }

  showImportConflictDialog(
      context,
      conflicts: conflicts,
      onResolved: (choices){

        // Pominiętych nie wnosimy wcale; zastępowane zdejmujemy z warsztatu.
        List<SongDraft> toAdd = songs.where((song) =>
            choices[song] != ImportConflictChoice.keepOld
        ).toList();

        List<SongDraft> replaced = [
          for(ImportConflict conflict in conflicts)
            if(choices[conflict.imported] == ImportConflictChoice.replace)
              ...conflict.existing
        ];

        if(toAdd.isEmpty){
          AppScaffold.showMessage(context, text: 'Nic nie zaimportowano - wszędzie zostały stare piosenki');
          return;
        }

        addImportedSongs(
            context,
            toAdd,
            {for(SongDraft song in toAdd) song: hiddenMap[song]!},
            replaced: replaced
        );

      }
  );

}

/// Wczytuje piosenki z jednego pliku. Nic jeszcze nie dodaje do śpiewnika.
(List<SongDraft>, Map<SongDraft, bool>) parseSongsFromBytes(BuildContext context, Uint8List bytes) {

  String hrcpsng;
  try {
    hrcpsng = utf8.decode(bytes);
  } catch(e, s){
    AppScaffold.showMessage(context, text: 'Błąd odczytu pliku (błąd kodowania binarnego): $e');
    debugPrint('Błąd odczytu pliku: $e\n$s');
    return ([], {});
  }

  var songsResult;
  try {
    songsResult = importHrcpsng(hrcpsng);
  } catch(e, s){
    AppScaffold.showMessage(context, text: 'Błąd importu piosenek: $e');
    debugPrint('Błąd importu piosenek: $e\n$s');
    return ([], {});
  }
  List<SongDraft> offSongs = songsResult.$1;
  List<SongDraft> hiddenSongs = songsResult.$2;

  // Wczytać wolno — zapisać nie, dopóki duplikatów nie usuniesz.
  final duplicates = hrcpsngDuplicateIds(hrcpsng);
  if(duplicates.isNotEmpty)
    AppScaffold.showMessage(context, text: 'W pliku są zdublowane id: ${duplicates.join(', ')}. '
        'Zapis będzie zablokowany, dopóki ich nie usuniesz albo nie zmienisz im id.');

  List<SongDraft> songs = hiddenSongs.cast<SongDraft>() + offSongs.cast<SongDraft>();
  Map<SongDraft, bool> hiddenMap = {for(SongDraft song in songs) song: hiddenSongs.contains(song)};

  return (songs, hiddenMap);

}

/// Dodaje do śpiewnika piosenki wybrane w oknie importu. [replaced] to te,
/// które import zastępuje - znikają z warsztatu, a cofnięcie je przywraca.
Future<void> addImportedSongs(
    BuildContext context,
    List<SongDraft> songs,
    Map<SongDraft, bool> hiddenMap,
    { List<SongDraft> replaced = const [] }) async {

  if(songs.isEmpty) return;

  WorkshopSongsProvider allSongsProv = WorkshopSongsProvider.of(context);

  // Przynależność (oficjalna/niejawna) zdejmujemy przed usunięciem - po nim
  // provider już jej nie zna, a cofnięcie musi ją oddać.
  Map<SongDraft, bool> replacedHiddenMap = {
    for(SongDraft song in replaced) song: allSongsProv.isHidden(song)??song.isHidden
  };

  await runWithProgress(
      context,
      text: songs.length == 1?
      'Importowanie piosenki...':
      'Importowanie ${songs.length} piosenek...',
      work: (){
        if(replaced.isNotEmpty) allSongsProv.removeAll(replaced);
        allSongsProv.addAll(songs, hiddenMap);

        if(!context.mounted) return;

        openSong(context, songs.first);
      }
  );

  if(!context.mounted) return;

  String text =
      songs.length == 1?
      'Zaimportowano 1 piosenkę':
      'Zaimportowano ${songs.length} piosenek';

  if(replaced.isNotEmpty)
    text += replaced.length == 1?
    ', podmieniono 1':
    ', podmieniono ${replaced.length}';

  AppScaffold.showMessage(
      context,
      text: text,
      buttonText: 'Cofnij',
      onButtonPressed: () => undoSongImport(context, songs, replacedHiddenMap),
      duration: const Duration(seconds: 10)
  );

}

/// Cofa import - usuwa dokładnie te piosenki, które przed chwilą doszły,
/// i oddaje te, które import podmienił.
Future<void> undoSongImport(BuildContext context, List<SongDraft> songs, [Map<SongDraft, bool> replaced = const {}]) async {

  if(!context.mounted) return;

  // Cofnięcie przerabia dokładnie tyle samo, co import - też pod oknem.
  await runWithProgress(
      context,
      text: 'Cofanie importu...',
      work: () => changeWorkshopSongs(context, (workshop){
        workshop.removeAll(songs);
        if(replaced.isNotEmpty) workshop.addAll(replaced.keys.toList(), replaced);
      }),
  );

}

const String _exampleSongId = 'o!_addio_pomidory@kabaret_starszych_panow';

/// Przykładowa piosenka do warsztatu — prosto z bazy śpiewnika apki.
Future<void> handleExampleSongTap(BuildContext context) async {

  Song? published;
  try {
    published = await (await openSongBook()).song(_exampleSongId);
  } on Object catch(e){
    debugPrint('Przykładowa piosenka: $e');
  }

  if(!context.mounted) return;

  if(published == null) {
    AppScaffold.showMessage(context, text: 'Nie udało się wczytać przykładowej piosenki');
    return;
  }

  // `copy` zdejmuje `contributor_data` — jak przy każdej piosence branej
  // ze śpiewnika do warsztatu.
  SongDraft song = SongDraft.fromSong(published).copy();

  WorkshopSongsProvider.of(context).addOff(song);
  openSong(context, song);

}

void handleNewSongFromJson(BuildContext context) => openBaseDialog(
    context: context,
    maxWidth: songDialogWidth,
    builder: (context) => SongJsonEditorDialog(null)
);

void handleNewSongFromEmail(BuildContext context) => openBaseDialog(
    context: context,
    maxWidth: 2 * (songPreviewWidth + 24) + 2,
    builder: (context) => EmailSongDialog()
);

SongDraft handleNewSongEmptyTap(BuildContext context){

  SongDraft song = SongDraft.empty();
  song.id = SongPool.official.idPrefix;
  WorkshopSongsProvider.of(context).addOff(song);
  openSong(context, song);

  return song;
}
