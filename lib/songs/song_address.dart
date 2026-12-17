import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/common.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/harcthought/harcapp_links.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/songs/providers.dart';

// Wybraną piosenkę warsztatu trzyma adres strony (`/song/<klucz>`, klucz
// z [WorkshopSongsProvider.keyOf]) — i tylko on. Kto chce pokazać piosenkę,
// zmienia adres ([openSong], [replaceShownSong]); warsztat pokazuje to, co
// w nim jest ([SongFromAddress]). Dzięki temu wybór przetrwa odświeżenie,
// a „wstecz” w przeglądarce wraca do poprzedniej piosenki.
//
// Adres działa tylko w tej przeglądarce, która trzyma piosenkę — piosenki
// przekazuje się eksportem i importem, nie linkiem.
//
// Tu są wszystkie adresy warsztatu: wzorce tras (`path…`, z parametrami)
// i gotowe adresy (`…Location`).

/// Warsztat bez wybranej piosenki.
const String pathSong = HarcappLinks.songContributionTemplate;

/// Parametr adresu z kluczem piosenki.
const String workshopSongKeyParam = 'workshopSongKey';

/// Wzorzec trasy piosenki warsztatu.
const String pathSongItem = '$pathSong/:$workshopSongKeyParam';

/// Klucz strony warsztatu — tej samej z piosenką i bez, żeby wybór piosenki
/// nie budował warsztatu od nowa.
const ValueKey<String> songWorkshopPageKey = ValueKey('song_workshop');

const String _songPartEditorSegment = 'edycja';

/// Parametr adresu z częścią piosenki w oknie edycji: numer zwrotki (od 1)
/// albo [refrenPartSegment].
const String songPartParam = 'part';

/// Wzorzec trasy okna edycji części piosenki, względem trasy piosenki.
const String pathSongPartEditor = '$_songPartEditorSegment/:$songPartParam';

/// Refren w adresie okna edycji.
const String refrenPartSegment = 'refren';

/// Adres piosenki warsztatu o kluczu [workshopSongKey].
String songLocation(String workshopSongKey) => '$pathSong/$workshopSongKey';

/// Adres okna edycji zwrotki nr [verseNumber] (od 1) piosenki o kluczu
/// [workshopSongKey] — albo jej refrenu, gdy [verseNumber] to `null`.
String songPartEditorLocation(String workshopSongKey, {int? verseNumber}) =>
    '${songLocation(workshopSongKey)}/$_songPartEditorSegment/${verseNumber ?? refrenPartSegment}';

/// Pokazuje [song] jako nowy krok w historii przeglądarki. Gdy adres już na
/// nią wskazuje, pokazuje ją od nowa — np. po zmianie jej treści spoza
/// edytora.
void openSong(BuildContext context, SongDraft song){
  String location = _locationOf(context, song);
  GoRouter router = GoRouter.of(context);
  if(router.state.uri.path == location) _showInEditor(context, song);
  else router.go(location);
}

/// Otwiera okno edycji zwrotki nr [verseNumber] (od 1) piosenki [song] — albo
/// jej refrenu, gdy [verseNumber] to `null` — jako krok w historii.
void openSongPartEditor(BuildContext context, SongDraft song, {int? verseNumber}) => openRoutedDialog(
  context,
  songPartEditorLocation(WorkshopSongsProvider.of(context).keyOf(song)!, verseNumber: verseNumber),
);

/// Pokazuje [song] (albo żadną) w miejscu obecnego kroku historii — gdy
/// pokazana piosenka zniknęła z warsztatu. Jej adres nie zostaje
/// w historii jako ślepy zaułek.
void replaceShownSong(BuildContext context, SongDraft? song){
  String location = song == null ? pathSong : _locationOf(context, song);
  GoRouter router = GoRouter.of(context);
  Router.neglect(context, () => router.go(location));
}

/// Piosenka, którą pokazuje adres, albo `null`.
SongDraft? shownSong(BuildContext context){
  String? key = GoRouter.of(context).state.pathParameters[workshopSongKeyParam];
  return key == null ? null : WorkshopSongsProvider.of(context).songByKey(key);
}

/// Zmienia skład warsztatu ([change]). Gdy zniknęła z niego pokazana
/// piosenka, w jej miejscu w historii pokazuje tę, która zajęła jej pozycję
/// na liście (albo ostatnią; albo żadną, gdy lista jest pusta).
void changeWorkshopSongs(BuildContext context, void Function(WorkshopSongsProvider workshop) change){
  WorkshopSongsProvider workshop = WorkshopSongsProvider.of(context);
  SongDraft? shown = shownSong(context);
  int index = shown == null ? -1 : workshop.songs.indexOf(shown);

  change(workshop);

  if(shown == null || workshop.keyOf(shown) != null) return;
  List<SongDraft> songs = workshop.songs;
  replaceShownSong(context, songs.isEmpty ? null : songs[index.clamp(0, songs.length - 1)]);
}

String _locationOf(BuildContext context, SongDraft song) =>
    songLocation(WorkshopSongsProvider.of(context).keyOf(song)!);

/// Pokazuje [song] w edytorze: robi to [SongFromAddress], gdy adres wskazuje
/// na piosenkę, i [openSong], gdy już wskazywał.
void _showInEditor(BuildContext context, SongDraft song){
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
    SongDraft? song = key == null ? null : WorkshopSongsProvider.of(context).songByKey(key);
    if(song != null){
      _showInEditor(context, song);
      return;
    }

    SongPreviewProvider.of(context).showSong = false;
    if(key == null) return;

    replaceShownSong(context, null);
    AppScaffold.showMessage(
      context,
      text: SongFromAddress.unknownSongMessage,
      duration: const Duration(seconds: 8),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;

}
