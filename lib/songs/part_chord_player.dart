import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:harcapp_core/chords/model/chord_lookup.dart';
import 'package:harcapp_core/chords/widgets/chord_player/chord_player.dart';
import 'package:harcapp_core/chords/widgets/chord_player/chord_player_controller.dart';
import 'package:harcapp_core/chords/widgets/chord_player/fingers_info.dart';
import 'package:harcapp_core/song_book/providers.dart';

/// Odtwarzacz akordów edytowanej części piosenki — gryf, pasek akordów,
/// granie — dla tych akordów, które są właśnie w polu chwytów ([chords]),
/// na instrumencie śpiewnika. Zmiana chwytów od razu zmienia odtwarzacz.
class PartChordPlayer extends StatefulWidget{

  /// Pole chwytów edytora.
  final ValueListenable<TextEditingValue> chords;

  const PartChordPlayer({required this.chords, super.key});

  @override
  State<PartChordPlayer> createState() => _PartChordPlayerState();

}

class _PartChordPlayerState extends State<PartChordPlayer>{

  late List<String> _names;
  late ChordPlayerController _player;

  /// Czy zamiast odtwarzacza jest objaśnienie palców.
  bool _showingInfo = false;

  ChordPlayerController _newPlayer({String? selected}) => ChordPlayerController(
    _names,
    instrument: ChordsDrawTypeProvider.of(context).chordsDrawType,
    selected: selected,
  );

  @override
  void initState() {
    super.initState();
    _names = splitChordNames(widget.chords.value.text);
    _player = _newPlayer();
    widget.chords.addListener(_chordsChanged);
  }

  /// Nowe akordy — nowy odtwarzacz, przy tym samym akordzie, jeśli wciąż jest.
  void _chordsChanged(){
    List<String> names = splitChordNames(widget.chords.value.text);
    if(listEquals(names, _names)) return;

    ChordPlayerController old = _player;
    setState((){
      _names = names;
      _player = _newPlayer(selected: old.name);
    });
    // Po klatce: do tej pory słucha go jeszcze wyświetlany odtwarzacz.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    widget.chords.removeListener(_chordsChanged);
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // Pod objaśnieniem tylko ukryty: akord i granie zostają.
      Offstage(
        offstage: _showingInfo,
        child: ChordPlayer(
          controller: _player,
          // Okno edytora ma już swoje „wstecz”.
          withBack: false,
          onInfo: () => setState(() => _showingInfo = true),
          // Jak w śpiewniku: instrument zmienia się dla całego śpiewnika.
          onInstrumentChanged: (value) => ChordsDrawTypeProvider.of(context).chordsDrawType = value,
        ),
      ),
      if(_showingInfo)
        FingersInfoCard(onBack: () => setState(() => _showingInfo = false)),
    ],
  );

}
