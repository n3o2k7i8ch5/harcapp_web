import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/common.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/harcthought/harcapp_links.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_web/songs/providers.dart';

// Wybraną piosenkę warsztatu trzyma adres strony (`/song/<klucz>`, klucz
// z [AllSongsProvider.keyOf]) — i tylko on. Kto chce pokazać piosenkę,
// zmienia adres ([openSong], [openSongInstead]); warsztat pokazuje to, co
// w nim jest ([SongFromAddress]). Dzięki temu wybór przetrwa odświeżenie,
// a „wstecz” w przeglądarce wraca do poprzedniej piosenki.
//
// Adres działa tylko w tej przeglądarce, która trzyma piosenkę — piosenki
// przekazuje się eksportem i importem, nie linkiem.

/// Warsztat bez wybranej piosenki.
const String pathSongWorkshop = HarcappLinks.songContributionTemplate;

/// Parametr adresu z kluczem piosenki.
const String workshopSongKeyParam = 'workshopSongKey';

/// Adres piosenki warsztatu o kluczu [workshopSongKey].
String pathSongOf(String workshopSongKey) => '$pathSongWorkshop/$workshopSongKey';

/// Parametr adresu z częścią piosenki w oknie edycji: numer zwrotki (od 1)
/// albo [refrenPartSegment].
const String songPartParam = 'part';

/// Adres okna edycji części piosenki, względem adresu piosenki.
const String songPartEditorPath = 'edycja/:$songPartParam';

/// Refren w adresie okna edycji.
const String refrenPartSegment = 'refren';

/// Adres okna edycji zwrotki nr [verseNumber] (od 1) piosenki o kluczu
/// [workshopSongKey] — albo jej refrenu, gdy [verseNumber] to `null`.
String pathSongPartOf(String workshopSongKey, {int? verseNumber}) =>
    '${pathSongOf(workshopSongKey)}/edycja/${verseNumber ?? refrenPartSegment}';

/// Pokazuje [song] jako nowy krok w historii przeglądarki. Gdy adres już na
/// nią wskazuje, pokazuje ją od nowa — np. po zmianie jej treści spoza
/// edytora.
void openSong(BuildContext context, SongRaw song){
  String location = _locationOf(context, song);
  GoRouter router = GoRouter.of(context);
  if(router.state.uri.path == location) showSongInEditor(context, song);
  else router.go(location);
}

/// Pokazuje [song] (albo żadną) w miejscu obecnego kroku historii — gdy
/// pokazana piosenka zniknęła z warsztatu. Jej adres nie zostaje
/// w historii jako ślepy zaułek.
void openSongInstead(BuildContext context, SongRaw? song){
  String location = song == null ? pathSongWorkshop : _locationOf(context, song);
  GoRouter router = GoRouter.of(context);
  Router.neglect(context, () => router.go(location));
}

String _locationOf(BuildContext context, SongRaw song) =>
    pathSongOf(AllSongsProvider.of(context).keyOf(song)!);

/// Pokazuje [song] w edytorze. Woła to [SongFromAddress], gdy adres wskazuje
/// na piosenkę — reszta zmienia adres.
void showSongInEditor(BuildContext context, SongRaw song){
  SongPreviewProvider.of(context).showSong = true;
  CurrentItemProvider.of(context).song = song;

  BindTitleFileNameProvider.of(context).setSetBasedOnSong(song);
  SongEditorPanelProvider.notify_(context);
  TagsProvider.of(context).set(song.tags);
}

/// Pokazuje w warsztacie piosenkę z adresu ([workshopSongKey]) albo żadnej. Klucza,
/// którego nie ma w warsztacie (piosenka usunięta, link z cudzej
/// przeglądarki), nie zostawia w adresie.
class SongFromAddress extends StatefulWidget{

  /// Klucz piosenki z adresu strony; `null` — bez piosenki.
  final String? workshopSongKey;

  final Widget child;

  const SongFromAddress({required this.workshopSongKey, required this.child, super.key});

  static const String unknownSongMessage =
      'Tej piosenki nie ma w Twoim warsztacie. Żeby przekazać piosenkę, wyeksportuj ją i zaimportuj u siebie.';

  @override
  State<SongFromAddress> createState() => _SongFromAddressState();

}

class _SongFromAddressState extends State<SongFromAddress>{

  // Po budowaniu: pokazanie piosenki zmienia providery, których słucha
  // budowane właśnie drzewo.

  @override
  void initState() {
    super.initState();
    post(_show);
  }

  @override
  void didUpdateWidget(SongFromAddress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if(widget.workshopSongKey != oldWidget.workshopSongKey) post(_show);
  }

  void _show(){
    if(!mounted) return;

    String? key = widget.workshopSongKey;
    SongRaw? song = key == null ? null : AllSongsProvider.of(context).songOf(key);
    if(song != null){
      showSongInEditor(context, song);
      return;
    }

    SongPreviewProvider.of(context).showSong = false;
    if(key == null) return;

    openSongInstead(context, null);
    AppScaffold.showMessage(
      context,
      text: SongFromAddress.unknownSongMessage,
      duration: const Duration(seconds: 8),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;

}
