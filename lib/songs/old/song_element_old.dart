import 'package:harcapp_core/comm_classes/text_utils.dart';

class SongElementOld{
  final String _text;
  final String _chords;

  const SongElementOld(this._text, this._chords);

  static SongElementOld decodeOld(String element, {String? firstElementChords}){
    String text, chords;
    List<String> parts = element.split('>');
    text = parts[1];

    if(parts[0] != '1') chords =  _decodeChords(parts[0]);
    else if(firstElementChords != null) chords =  _decodeChords(firstElementChords);
    else throw Exception();

    return SongElementOld(text, chords);
  }

  String getText() => _text;

  String getChords() => _chords;

  static String _decodeChords(String encodedChords){
    String output = "";
    List<String> chordLines = encodedChords.split("\n");

    for(int i=0; i<chordLines.length; i++) {

      String? firstChar;
      if(chordLines[i].length>0)
        firstChar = chordLines[i].substring(0, 1);
      else
        firstChar = null;

      if (chordLines[i].length > 0 && isDigit(firstChar!))
        output += chordLines[int.parse(chordLines[i])] + "\n";
      else
        output += chordLines[i] + "\n";
    }

    if(output.length > 0)
      output = output.substring(0, output.length - 1); //(0, -1) ?

    return output;
  }
}
