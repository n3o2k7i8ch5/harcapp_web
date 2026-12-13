import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/song_book/import_hrcpsng.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:web/web.dart' as web;

// Przeciąganie plików z piosenkami (.hrcpsng) na stronę.
//
// Przeglądarka mówi o przeciąganiu całemu oknu, nie widżetom. Dlatego słucha
// go jedno miejsce na stronę ([SongFileDropScope]), a widżety tylko mówią,
// gdzie wolno upuścić ([SongFileDropZone]). Strona wie przez to, kiedy nad
// oknem wisi plik — nawet gdy żadnej strefy akurat nie widać — i może na to
// odpowiedzieć układem: np. wysunąć schowany panel ze strefą.
//
// Plik trafia tam, gdzie trafiłoby kliknięcie w tym samym miejscu (ten sam
// test trafienia): strefa przykryta np. oknem dialogowym go nie dostanie,
// a gdy okno przykrywa całą stronę, strona w ogóle nie zgłasza przeciągania.

/// Słucha przeciągania plików nad oknem i oddaje je strefie
/// ([SongFileDropZone]), nad którą je upuszczono.
class SongFileDropScope extends StatefulWidget{

  /// Nad stroną zaczęto przeciągać pliki (`true`) albo skończono: wyniesiono
  /// je, porzucono albo upuszczono (`false`).
  final void Function(bool active)? onDragChanged;

  /// W strefie upuszczono pliki z piosenkami (inne pliki są pomijane).
  final void Function(List<Uint8List> filesBytes) onFilesDropped;

  final Widget child;

  const SongFileDropScope({this.onDragChanged, required this.onFilesDropped, required this.child, super.key});

  @override
  State<StatefulWidget> createState() => _SongFileDropScopeState();

}

class _SongFileDropScopeState extends State<SongFileDropScope>{

  late final Map<String, JSFunction> _listeners = {
    'dragenter': ((web.DragEvent event) => _handleDragEnter(event)).toJS,
    'dragover': ((web.DragEvent event) => _handleDragOver(event)).toJS,
    'dragleave': ((web.DragEvent event) => _handleDragLeave(event)).toJS,
    'drop': ((web.DragEvent event){ _handleDrop(event); }).toJS,
  };

  /// Ile elementów strony pliki weszły, a z ilu jeszcze nie wyszły. Wejście
  /// w nowy element przychodzi przed wyjściem ze starego, więc zero znaczy
  /// tylko jedno: pliki są poza oknem (albo przeciąganie przerwano).
  int _depth = 0;

  bool _active = false;
  _SongFileDropZoneState? _hovered;

  @override
  void initState() {
    super.initState();
    _listeners.forEach((type, listener) => web.document.addEventListener(type, listener));
  }

  @override
  void dispose() {
    _listeners.forEach((type, listener) => web.document.removeEventListener(type, listener));
    super.dispose();
  }

  static bool _isFileDrag(web.DragEvent event) =>
      event.dataTransfer?.types.toDart.any((type) => type.toDart == 'Files') ?? false;

  /// Co pod kursorem trafiłoby kliknięcie: strona (czy nic jej nie
  /// przykrywa) i strefa (albo żadna).
  (bool page, _SongFileDropZoneState? zone) _hitTest(web.DragEvent event){
    HitTestResult hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      hit,
      Offset(event.clientX.toDouble(), event.clientY.toDouble()),
      View.of(context).viewId,
    );
    Iterable<Object?> marks = hit.path
        .map((entry) => entry.target)
        .whereType<RenderMetaData>()
        .map((target) => target.metaData);

    return (marks.contains(this), marks.whereType<_SongFileDropZoneState>().firstOrNull);
  }

  void _setActive(bool active){
    if(_active == active) return;
    _active = active;
    widget.onDragChanged?.call(active);
  }

  void _setHovered(_SongFileDropZoneState? zone){
    if(_hovered == zone) return;
    _hovered?._setHovered(false);
    _hovered = zone;
    _hovered?._setHovered(true);
  }

  /// Przeciąganie się skończyło — czymkolwiek.
  void _end(){
    _depth = 0;
    _setHovered(null);
    _setActive(false);
  }

  void _track(web.DragEvent event){
    // Bez tego przeglądarka po upuszczeniu pliku otworzy go w miejscu
    // strony — także poza strefami i pod dialogiem.
    event.preventDefault();

    var (page, zone) = _hitTest(event);
    event.dataTransfer?.dropEffect = zone == null? 'none': 'copy';
    _setActive(page);
    _setHovered(zone);
  }

  void _handleDragEnter(web.DragEvent event){
    if(!_isFileDrag(event)) return;
    _depth++;
    _track(event);
  }

  void _handleDragOver(web.DragEvent event){
    if(!_isFileDrag(event)) return;
    _track(event);
  }

  void _handleDragLeave(web.DragEvent event){
    if(!_isFileDrag(event)) return;
    _depth = max(0, _depth - 1);
    if(_depth == 0) _end();
  }

  Future<void> _handleDrop(web.DragEvent event) async {
    if(!_isFileDrag(event)) return;
    event.preventDefault();

    var (_, zone) = _hitTest(event);
    _end();
    if(zone == null) return;

    List<Uint8List> filesBytes = [];
    for(web.File file in _files(event)){
      if(!file.name.toLowerCase().endsWith('.$kSongFileExtension')) continue;
      JSArrayBuffer buffer = await file.arrayBuffer().toDart;
      filesBytes.add(buffer.toDart.asUint8List());
    }

    if(filesBytes.isEmpty || !mounted) return;
    widget.onFilesDropped(filesBytes);
  }

  static Iterable<web.File> _files(web.DragEvent event) sync* {
    web.FileList? files = event.dataTransfer?.files;
    for(int i = 0; i < (files?.length ?? 0); i++)
      yield files!.item(i)!;
  }

  @override
  Widget build(BuildContext context) => _HitMark(this, child: widget.child);

}

/// Oznacza [child] tak, by test trafienia w [SongFileDropScope] go
/// rozpoznał: trafiony w każdym miejscu swojego prostokąta — także tam, gdzie
/// pod spodem nic nie łapie kliknięć (puste marginesy) — a przy tym niczego
/// za sobą nie zasłania.
class _HitMark extends MetaData{

  const _HitMark(State mark, {required super.child}):
        super(metaData: mark, behavior: HitTestBehavior.translucent);

}

/// Miejsce, w którym można upuścić pliki z piosenkami. Podświetla się, gdy
/// są nad nim. Upuszczone pliki trafiają do [SongFileDropScope] nad nim.
class SongFileDropZone extends StatefulWidget{

  final Widget child;

  const SongFileDropZone({required this.child, super.key});

  @override
  State<StatefulWidget> createState() => _SongFileDropZoneState();

}

class _SongFileDropZoneState extends State<SongFileDropZone>{

  bool _hovered = false;

  void _setHovered(bool hovered){
    if(_hovered == hovered || !mounted) return;
    setState(() => _hovered = hovered);
  }

  @override
  Widget build(BuildContext context) => _HitMark(
    this,
    child: Stack(
      fit: StackFit.passthrough,
      children: [

        widget.child,

        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _hovered? const _DropHint(): const SizedBox.shrink(),
            ),
          ),
        )

      ],
    ),
  );

}

class _DropHint extends StatelessWidget{

  const _DropHint();

  // Bez elewacji: cień rzucany **na** półprzezroczystą, rozmytą warstwę robił
  // się brudną plamą zamiast uniesienia. Kafelek odcina się samym kolorem
  // i obwódką — tak samo jak belka „taki tytuł już jest”.
  @override
  Widget build(BuildContext context) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
    child: Container(
      color: background_(context).withValues(alpha: .6),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(Dimen.sideMarg),
      child: Container(
        decoration: BoxDecoration(
          color: backgroundIcon_(context),
          borderRadius: BorderRadius.circular(AppCard.bigRadius),
          border: Border.all(
            color: iconEnab_(context).withValues(alpha: 0.25),
            width: 1,
          ),
        ),
        clipBehavior: Clip.hardEdge,
        child: Padding(
          padding: const EdgeInsets.all(Dimen.sideMarg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [

              Icon(MdiIcons.trayArrowDown, size: 32.0, color: iconEnab_(context)),

              const SizedBox(height: Dimen.iconMarg),

              Text(
                'Upuść, by zaimportować',
                textAlign: TextAlign.center,
                style: AppTextStyle(
                  fontSize: Dimen.textSizeBig,
                  fontWeight: weightHalfBold,
                  color: iconEnab_(context),
                ),
              ),

            ],
          ),
        ),
      ),
    ),
  );

}
