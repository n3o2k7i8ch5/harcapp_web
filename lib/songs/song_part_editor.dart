import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_bar.dart';
import 'package:harcapp_core/comm_widgets/app_button.dart';
import 'package:harcapp_core/song_book/song_editor/providers.dart';
import 'package:harcapp_core/song_book/song_editor/song_raw.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/error_widget.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/song_part_editor_template.dart';
import 'package:harcapp_web/common/routed_dialog/routed_dialog.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/part_chord_player.dart';
import 'package:harcapp_web/songs/part_editor_panels.dart';
import 'package:provider/provider.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_core/song_book/song_editor/widgets/song_part_editor_template/providers.dart';

/// Which verse (from 1) the part at [index] of [song] is: the refrains in
/// between are not counted.
int verseNumberAt(SongRaw song, int index) => song.songParts
    .take(index + 1)
    .where((part) => !_isRefren(song, part))
    .length;

/// The verse number [number] (from 1) of [song], or null when there is no
/// such verse.
SongPart? verseOf(SongRaw song, int number){
  if(number < 1) return null;
  return song.songParts.where((part) => !_isRefren(song, part)).skip(number - 1).firstOrNull;
}

bool _isRefren(SongRaw song, SongPart part) => part.element == song.refrenPart.element;

/// The editor of the part of a song named by the address
/// ([songPartEditorLocation]), or null when the address names no part of a song of
/// the workshop.
RoutedDialog? songPartEditorDialogAt(BuildContext context, GoRouterState state){
  String? key = state.pathParameters[workshopSongKeyParam];
  SongRaw? song = key == null ? null : AllSongsProvider.of(context).songByKey(key);
  if(song == null) return null;

  String partParam = state.pathParameters[songPartParam] ?? '';
  // The refrain is not dismissed by a tap outside: it is longer to write.
  if(partParam == refrenPartSegment)
    return RoutedDialog((_) => SongPartEditorDialog(song: song, part: song.refrenPart), barrierDismissible: false);

  int? number = int.tryParse(partParam);
  // Only the address as the app writes it.
  if(number == null || '$number' != partParam) return null;
  SongPart? verse = verseOf(song, number);
  if(verse == null) return null;
  return RoutedDialog((_) => SongPartEditorDialog(song: song, part: verse, verseNumber: number));
}

/// The editor of [part] of [song] as a dialog: the check keeps the changes,
/// back (the dialog's, the browser's) or a tap outside drops them.
class SongPartEditorDialog extends StatefulWidget{

  final SongRaw song;
  final SongPart part;

  /// Which verse [part] is (from 1); null for the refrain.
  final int? verseNumber;

  const SongPartEditorDialog({required this.song, required this.part, this.verseNumber, super.key});

  bool get isRefren => verseNumber == null;

  @override
  State<SongPartEditorDialog> createState() => _SongPartEditorDialogState();

}

class _SongPartEditorDialogState extends State<SongPartEditorDialog>{

  // The draft: kept only by the check.
  late String text = widget.part.getText();
  late String chords = widget.part.chords;
  late bool shifted = widget.part.shift;
  late bool isError = widget.part.isError;

  bool showErrBar = true;

  String get title => widget.isRefren ? 'Refren' : 'Zwrotka ${widget.verseNumber}';

  void _onChordsChanged(String newChords, int errCount){
    chords = newChords;
    isError = errCount != 0;
  }

  void confirm(){
    SongPart part = widget.part;
    part.setText(text);
    part.chords = chords;
    part.shift = shifted;
    part.isError = isError;

    // The workshop saves it, the editor under the dialog shows it.
    AllSongsProvider.of(context).edited(widget.song);
    CurrentItemProvider.of(context).notify();
    if(widget.isRefren) RefrenPartProvider.of(context).notify();

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: songDialogWidth,
      child: Padding(
        padding: const EdgeInsets.all(Dimen.sideMarg),
        child: SongPartEditorTemplate(
          initText: widget.part.getText(),
          initChord: widget.part.chords,
          initShifted: widget.part.shift,
          isRefren: widget.isRefren,
          onTextChanged: (newText, errCount){
            text = newText;
            isError = errCount != 0;
          },
          onChordsChanged: _onChordsChanged,
          onShiftedChanged: (newShifted) => shifted = newShifted,
          // Back (the app bar's default) drops the changes, the check keeps them.
          topBuilder: (context, state) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Jasny pasek: z niego wystaje zakładka kostki, w kolorze panelu
              // gryfu pod spodem.
              Consumer<PartEditorPanelsProvider>(
                builder: (context, panels, _) => AppBarX(
                  backgroundColor: background_(context),
                  title: title,
                  actions: [
                    _Tab(
                      shown: panels.chordPlayer,
                      color: cardEnab_(context),
                      child: AppButton(
                        icon: Icon(panels.chordPlayer ? MdiIcons.guitarPick : MdiIcons.guitarPickOutline),
                        tooltip: panels.chordPlayer ? 'Schowaj gryf' : 'Pokaż gryf',
                        onTap: () => panels.chordPlayer = !panels.chordPlayer,
                      ),
                    ),
                    AppButton(
                      icon: Icon(MdiIcons.check),
                      onTap: confirm,
                    ),
                  ],
                ),
              ),
              Consumer<PartEditorPanelsProvider>(
                builder: (context, panels, _) => _AnimatedReveal(
                  shown: panels.chordPlayer,
                  child: PartChordPlayer(chords: ChordsProvider.of(context).controller),
                ),
              ),
            ],
          ),
          bottomBuilder: (context, state) => Column(
            children: [
              ButtonsWidget(
                isRefren: widget.isRefren,
                onAlertTap: () => setState(() => showErrBar = !showErrBar),
                errorsShown: showErrBar,
                onChordsChanged: _onChordsChanged,
              ),
              ErrorListWidget(showErrBar),
            ],
          ),
        ),
      ),
    ),
  );

}

/// [child] wysuwa się (i chowa) pionowo, gdy [shown] się zmienia.
class _AnimatedReveal extends StatelessWidget{

  final bool shown;
  final Widget child;

  const _AnimatedReveal({required this.shown, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 250),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, animation) => SizeTransition(
      sizeFactor: animation,
      axisAlignment: -1,
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: shown ? child : const SizedBox(width: double.infinity),
  );

}

/// Zakładka w kolorze [color] za przyciskiem paska [child], jak wybrana
/// karta przeglądarki: od góry przycisku do dołu paska, gdzie wklęsłymi
/// łukami po bokach przechodzi w panel pod nim. Wysuwa się z panelu, gdy
/// [shown].
///
/// Rysuje się na pasku tak jak splash przycisku ([Ink]), więc jest zawsze
/// tam, gdzie przycisk, a splash — na jej wierzchu.
class _Tab extends StatelessWidget{

  static const Duration duration = Duration(milliseconds: 250);

  final bool shown;
  final Color color;
  final Widget child;

  const _Tab({required this.shown, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: shown ? 1 : 0),
    duration: duration,
    curve: shown ? Curves.easeOutCubic : Curves.easeInCubic,
    builder: (context, rise, child) => Ink(
      decoration: rise == 0 ? null : ShapeDecoration(color: color, shape: _TabBorder(rise)),
      child: child,
    ),
    child: child,
  );

}

/// Obrys zakładki wokół przycisku wyśrodkowanego w pasku: sięga do dołu
/// paska (wysokości [kToolbarHeight], jak [AppBarX]), [rise] (0..1) — na ile
/// jest wysunięta.
class _TabBorder extends ShapeBorder{

  /// Zaokrąglenie górnych rogów zakładki.
  static const double radius = 12;

  /// Łuki, którymi zakładka przechodzi w panel.
  static const double fillet = 8;

  final double rise;

  const _TabBorder(this.rise);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}){
    // Dół paska: przycisk jest w nim wyśrodkowany.
    double h = rect.bottom + (kToolbarHeight - rect.height)/2;
    double height = (h - rect.top)*rise;
    double y = h - height;
    double r = radius.clamp(0, height);
    double f = fillet.clamp(0, height);
    double l = rect.left;
    double w = rect.right;

    return Path()
      ..moveTo(l - f, h)
      ..quadraticBezierTo(l, h, l, h - f)
      ..lineTo(l, y + r)
      ..quadraticBezierTo(l, y, l + r, y)
      ..lineTo(w - r, y)
      ..quadraticBezierTo(w, y, w, y + r)
      ..lineTo(w, h - f)
      ..quadraticBezierTo(w, h, w + f, h)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}){}

  @override
  ShapeBorder scale(double t) => this;

  @override
  bool operator ==(Object other) => other is _TabBorder && other.rise == rise;

  @override
  int get hashCode => rise.hashCode;

}
