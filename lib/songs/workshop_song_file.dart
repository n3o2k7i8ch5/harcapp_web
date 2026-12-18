import 'package:flutter/foundation.dart';
import 'package:harcapp_core/song_book/hrcpsng_file.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';

/// Piosenki z pliku `.hrcpsng` do okna importu: ukryte, potem oficjalne,
/// z położeniem przełącznika oficjalna/ukryta ([hiddenMap]) i zdublowanymi
/// id — te wczytują się jako osobne piosenki, ale blokują zapis.
typedef WorkshopSongFile = ({List<SongDraft> songs, Map<SongDraft, bool> hiddenMap, List<String> duplicateIds});

/// [WorkshopSongFile] z bajtów pliku: zip albo stary JSON
/// ([HrcpsngFile.decodeDrafts]). Rzuca [HrcpsngImportError].
WorkshopSongFile readWorkshopSongFile(List<int> bytes){
  final HrcpsngSongs<SongDraft> file = HrcpsngFile.decodeDrafts(bytes);
  return (
    songs: [...file.hidden, ...file.official],
    hiddenMap: {
      for(SongDraft song in file.hidden) song: true,
      for(SongDraft song in file.official) song: false,
    },
    duplicateIds: file.duplicateIds,
  );
}

/// Piosenki z kilku plików naraz (wybranych albo upuszczonych) do okna
/// importu i [messages] dla człowieka: czemu pliku nie da się otworzyć, że
/// ma zdublowane id albo że piosenek nie ma.
typedef WorkshopSongFilesRead = ({List<SongDraft> songs, Map<SongDraft, bool> hiddenMap, List<String> messages});

/// Czyta każdy z [filesBytes] ([readWorkshopSongFile]); plik, którego nie da
/// się otworzyć, nie zatrzymuje pozostałych. Pełny błąd idzie do logu,
/// do [WorkshopSongFilesRead.messages] — sam opis.
WorkshopSongFilesRead readWorkshopSongFiles(List<List<int>> filesBytes){
  final List<SongDraft> songs = [];
  final Map<SongDraft, bool> hiddenMap = {};
  final List<String> messages = [];
  bool anyUnreadable = false;
  for(List<int> bytes in filesBytes){
    final WorkshopSongFile file;
    try {
      file = readWorkshopSongFile(bytes);
    } on HrcpsngImportError catch(e){
      debugPrint('readWorkshopSongFiles: $e');
      messages.add('Nie da się otworzyć pliku piosenek: ${e.message}');
      anyUnreadable = true;
      continue;
    }
    // Wczytać wolno — zapisać nie, dopóki duplikatów nie usuniesz.
    if(file.duplicateIds.isNotEmpty)
      messages.add('W pliku są zdublowane id: ${file.duplicateIds.join(', ')}. '
          'Zapis będzie zablokowany, dopóki ich nie usuniesz albo nie zmienisz im id.');
    songs.addAll(file.songs);
    hiddenMap.addAll(file.hiddenMap);
  }
  if(songs.isEmpty && !anyUnreadable)
    messages.add(filesBytes.length == 1? 'W pliku nie ma piosenek': 'W plikach nie ma piosenek');
  return (songs: songs, hiddenMap: hiddenMap, messages: messages);
}
