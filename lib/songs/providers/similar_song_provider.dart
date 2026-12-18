import 'dart:async';

import 'package:flutter/material.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/correction_target.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/song_header.dart';
import 'package:harcapp_web/songs/providers/workshop_songs_provider.dart';
import 'package:harcapp_web/songs/utils/song_loader.dart';
import 'package:provider/provider.dart';

/// Podobne piosenki dla edytora: śpiewnik apki (raz, porcjami w tle; same
/// nagłówki z odciskami) plus warsztat (szkice, przebudowywany, gdy zmieni się
/// cokolwiek, co odcisk czyta). Trafienia z obu idą na jedną listę — stąd
/// `SongMatch<Object>`: piosenka to [SongHeader] albo [SongDraft].
///
/// Wyniki są cache'owane po **tożsamości** piosenki i sygnaturze jej treści:
/// o to samo pyta kilku konsumentów naraz (belka, padding edytora, lista),
/// a `CurrentItemProvider.notify()` leci z każdym znakiem. Sygnatura, nie
/// `hashCode` — `SongDraft` jest mutowalny i nie nadpisuje `==`.
///
/// Dwie części osobno: porównanie ze śpiewnikiem apki zależy **tylko** od
/// samej piosenki, więc znak wpisany w innej piosence warsztatu go nie
/// unieważnia — liczy się od nowa tylko mała część „warsztat”. Inaczej każdy
/// znak kazałby wszystkim widocznym kafelkom przeszukiwać cały śpiewnik.
///
/// Przy pisaniu nie liczymy z każdym znakiem: dopóki piosenka albo warsztat
/// zmieniły się mniej niż [settle] temu, oddajemy poprzedni wynik, a po
/// chwili ciszy liczymy od nowa i dajemy znać słuchaczom. Pierwszy wynik dla
/// piosenki liczy się od razu.
class SimilarSongProvider extends ChangeNotifier{

  static SimilarSongProvider of(BuildContext context) => Provider.of<SimilarSongProvider>(context, listen: false);

  SimilarityIndex<SongHeader>? _app;

  /// Warsztat, z którym porównujemy. O jego zmianach mówi nam on sam
  /// ([WorkshopSongsProvider.revision]) — nie czytamy jego tekstów, żeby je wykryć.
  final WorkshopSongsProvider workshop;

  /// Ile ciszy po ostatniej zmianie, zanim policzymy od nowa.
  final Duration settle;

  /// Zmiana warsztatu to możliwa zmiana wyników — dajemy znać dalej, więc
  /// słuchającym wystarcza ten provider, bez osobnego słuchania warsztatu.
  SimilarSongProvider({required this.workshop, this.settle = const Duration(milliseconds: 300)}){
    workshop.addListener(notifyListeners);
  }

  /// Do testów: gotowy indeks zamiast ładowania z assetów; domyślnie bez
  /// czekania na ciszę, żeby każda zmiana od razu dawała nowy wynik.
  @visibleForTesting
  SimilarSongProvider.withIndex(SimilarityIndex<SongHeader> app, {WorkshopSongsProvider? workshop, this.settle = Duration.zero}):
        _app = app,
        workshop = workshop ?? WorkshopSongsProvider([]){
    this.workshop.addListener(notifyListeners);
  }

  /// Czy śpiewnik apki już jest. Przed tym nic nie porównujemy — lepiej
  /// przez chwilę nie ostrzegać, niż ostrzegać „nic nie znaleziono”.
  bool get loaded => _app != null;

  SimilarityIndex<SongDraft>? _workshopIndex;
  int? _workshopIndexRevision;

  /// Odciski piosenek z warsztatu, każdy z numerem wersji piosenki, z której
  /// powstał. To one są prawie całym kosztem indeksu — trzymamy je między
  /// odbudowami, więc po zmianie jednej piosenki liczy się jeden odcisk.
  final Expando<(int, SongSimilarityProfile)> _profiles = Expando();

  /// Po tożsamości piosenki; `Expando`, żeby usunięte z warsztatu nie
  /// wisiały w pamięci.
  final Expando<_SimilarCache> _cache = Expando();
  final Expando<_PublishedSongsComparison> _publishedSongsComparisons = Expando();

  /// Ostatnio widziany stan piosenki (jej sygnatura + wersja warsztatu)
  /// — po nim poznajemy, że właśnie coś się zmieniło.
  final Expando<String> _seen = Expando();
  Timer? _settleTimer;
  bool _settling = false;

  /// Czy stan [key] piosenki [song] jest świeży, a więc trzeba jeszcze
  /// poczekać. Każda nowa zmiana odsuwa przeliczenie o [settle].
  bool _stillChanging(SongDraft song, String key){
    if(settle == Duration.zero) return false;
    if(_seen[song] != key){
      _seen[song] = key;
      _settling = true;
      _settleTimer?.cancel();
      _settleTimer = Timer(settle, (){
        _settling = false;
        notifyListeners();
      });
    }
    return _settling;
  }

  @override
  void dispose(){
    _settleTimer?.cancel();
    workshop.removeListener(notifyListeners);
    super.dispose();
  }

  /// Czemu śpiewnik apki się nie wczytał — np. przeglądarka bez bazy.
  /// Wtedy nic nie porównujemy, a lista piosenek pokazuje ten błąd.
  String? appError;

  void init() async {
    try {
      _app = await loadPublishedSongsSimilarityIndex();
    } on Object catch(e){
      appError = 'Śpiewnik apki się nie wczytał ($e). Do tego czasu nie ma porównań.';
    }
    notifyListeners();
  }

  /// Nagłówek piosenki z apki po id (także bez członu `@wykonawca`).
  SongHeader? byId(String id) => _app?.byId(id);

  /// Indeks warsztatu w jego obecnej wersji. Odbudowa tylko po zmianie
  /// [WorkshopSongsProvider.revision], a i wtedy liczą się odciski wyłącznie
  /// tych piosenek, które się zmieniły — reszta przychodzi z [_profiles].
  SimilarityIndex<SongDraft> _currentWorkshopIndex(){
    if(_workshopIndex == null || _workshopIndexRevision != workshop.revision){
      _workshopIndex = SimilarityIndex([
        for(SongDraft song in workshop.songs) (song: song, profile: _profileOf(song)),
      ]);
      _workshopIndexRevision = workshop.revision;
    }
    return _workshopIndex!;
  }

  /// Odcisk [song] w indeksie warsztatu w jego obecnej wersji.
  @visibleForTesting
  SongSimilarityProfile workshopProfileOf(SongDraft song){
    SimilarityIndex<SongDraft> index = _currentWorkshopIndex();
    return index.profiles[index.songs.indexWhere((s) => identical(s, song))];
  }

  SongSimilarityProfile _profileOf(SongDraft song){
    int revision = workshop.revisionOf(song);
    if(_profiles[song] case (final cachedRevision, final profile) when cachedRevision == revision)
      return profile;

    SongSimilarityProfile profile = SongSimilarityProfile.of(song.asEntered());
    _profiles[song] = (revision, profile);
    return profile;
  }

  /// Wszystko, co zależy tylko od [song] i śpiewnika apki: odcisk, pierwowzór
  /// w apce i trafienia w apce.
  _PublishedSongsComparison _publishedSongsComparisonOf(SongDraft song, String sig, SimilarityIndex<SongHeader> app){
    _PublishedSongsComparison? cached = _publishedSongsComparisons[song];
    if(cached != null && cached.signature == sig) return cached;

    SongSimilarityProfile profile = SongSimilarityProfile.of(song.asEntered());
    final target = correctionTargetLookupOf(song, app);
    SongHeader? original = target?.song;
    // Odcisk pierwowzoru jest tylko w indeksie (treści nie trzymamy), więc
    // porównanie bierzemy stamtąd — po id znalezionego nagłówka, które
    // w śpiewniku apki jest jedno.
    SongMatch<SongHeader>? originalMatch = original == null? null: app.matchTo(original.id, profile);
    _PublishedSongsComparison result = _PublishedSongsComparison(
      signature: sig,
      profile: profile,
      original: originalMatch == null? null: OriginalMatch(originalMatch, guessed: target!.guessed),
      matches: app.matches(profile, source: MatchSource.published, exclude: (s) => identical(s, original)),
    );
    _publishedSongsComparisons[song] = result;
    return result;
  }

  /// Pierwowzór poprawki jako trafienie z dowodami, albo `null`, gdy [song]
  /// niczego nie poprawia albo pierwowzoru nie ma ani w apce, ani w warsztacie.
  OriginalMatch? originalMatchOf(SongDraft song) => _compute(song).original;

  /// Wszystkie podobne piosenki z apki i z warsztatu, od najsilniejszej.
  /// Bez samej [song] i bez jej pierwowzoru — ten idzie osobno,
  /// przez [originalMatchOf].
  List<SongMatch<Object>> matchesFor(SongDraft song) => _compute(song).matches;

  /// Najsilniejsze trafienie — do ikonki na liście i koloru belki.
  MatchLevel? strongestLevelFor(SongDraft song) => matchesFor(song).firstOrNull?.level;

  _SimilarCache _compute(SongDraft song){
    SimilarityIndex<SongHeader>? app = _app;
    if(app == null) return const _SimilarCache.empty();

    // Sygnatura tylko pytanej piosenki — ona bywa spoza warsztatu (piosenka
    // z maila), więc jej wersji warsztat nie zna. Jedna piosenka to tanio.
    int workshopRevision = workshop.revision;
    String sig = songContentSignature(song);
    _SimilarCache? cached = _cache[song];
    if(cached != null && cached.signature == sig && cached.workshopRevision == workshopRevision)
      return cached;
    // Właśnie piszesz: poprzedni wynik, przeliczenie po chwili ciszy.
    if(cached != null && _stillChanging(song, '$sig\x03$workshopRevision'))
      return cached;

    SimilarityIndex<SongDraft> workshopIndex = _currentWorkshopIndex();

    _PublishedSongsComparison publishedSongsComparison = _publishedSongsComparisonOf(song, sig, app);
    SongSimilarityProfile profile = publishedSongsComparison.profile;

    // Pierwowzór, który [song] **deklaruje**, że poprawia — najpierw w apce,
    // potem w warsztacie (po „zachowaj obie” oryginał leży obok poprawki).
    // W warsztacie id się powtarza, więc porównujemy ze znalezioną piosenką,
    // a nie z tym, co dałoby ponowne szukanie po jej id.
    OriginalMatch? originalMatch = publishedSongsComparison.original;
    if(originalMatch == null)
      if(correctionTargetLookupOf(song, workshopIndex) case final found?)
        originalMatch = OriginalMatch(
          SongMatch.of(profile, found.song, _profileOf(found.song), source: MatchSource.workshop),
          guessed: found.guessed,
        );

    Object? original = originalMatch?.match.song;
    bool skip(SongDraft s) => identical(s, song) || identical(s, original);
    List<SongMatch<Object>> matches = [
      ...publishedSongsComparison.matches,
      ...workshopIndex.matches(profile, source: MatchSource.workshop, exclude: skip),
    ]..sort(compareSongMatches);

    _SimilarCache result = _SimilarCache(sig, workshopRevision, originalMatch, matches);
    _cache[song] = result;
    return result;
  }

}

/// Pierwowzór poprawki. [guessed]: to domysł — piosenkomat sam zgadł, którą
/// piosenkę autor poprawiał, albo id pasuje dopiero bez członu `@wykonawca`.
class OriginalMatch{

  final SongMatch<Object> match;
  final bool guessed;

  const OriginalMatch(this.match, {required this.guessed});

  /// Dopisek do podpisu, gdy [guessed]. Bez powodu — bywają dwa, a „inny
  /// wykonawca” przy celu zgadniętym przez piosenkomat kłamał.
  static const String guessedText = 'zgadnięta';

}

/// Porównanie piosenki z warsztatu ze śpiewnikiem: jej odcisk, pierwowzór
/// w śpiewniku (gdy to poprawka) i podobne piosenki ze śpiewnika. Liczone od
/// nowa dopiero, gdy zmieni się ta piosenka ([signature]).
class _PublishedSongsComparison{

  final String signature;
  final SongSimilarityProfile profile;
  final OriginalMatch? original;
  final List<SongMatch<SongHeader>> matches;

  const _PublishedSongsComparison({required this.signature, required this.profile, required this.original, required this.matches});

}

class _SimilarCache{

  final String? signature;
  final int? workshopRevision;
  final OriginalMatch? original;
  final List<SongMatch<Object>> matches;

  const _SimilarCache(this.signature, this.workshopRevision, this.original, this.matches);
  const _SimilarCache.empty(): this(null, null, null, const []);

}
