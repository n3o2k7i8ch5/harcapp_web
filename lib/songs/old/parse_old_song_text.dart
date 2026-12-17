import 'package:harcapp_core/values/people/contributor_ref.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/youtube_video_id.dart';
import 'package:harcapp_core/values/people/models.dart';
import 'package:harcapp_web/songs/old/song_basic_data.dart';
import 'package:harcapp_web/songs/old/song_element_old.dart';

/// Piosenka ze starego formatu tekstowego (separatory `<` i `>`).
SongDraft parseOldSongText(String id, String text){
  SongBasicData1 basicData = SongBasicData1.parse(id, text);

  List<String> parts = text.split('<');

  SongPart refrenPart = SongPart.empty();
  bool hasRefren = parts[1].isNotEmpty;
  if (hasRefren) {
    SongElementOld refrenElementOld = SongElementOld.decodeOld(parts[1]);
    refrenPart = SongPart(refrenElementOld.getText(), refrenElementOld.getChords(), true);
  }

  String? firstElementChords;
  List<SongPart> songParts = [];
  for(int i=2; i<parts.length; i++)
  {
    if (parts[i].isEmpty) {
      if(!hasRefren) throw FormatException('parseOldSongText: powtórzenie refrenu bez refrenu');
      songParts.add(SongPart.repeat(refrenPart));
      continue;
    }

    List<String> zwrotkaElements = parts[i].split('>');
    firstElementChords ??= zwrotkaElements[0];

    SongElementOld songElementOld = SongElementOld.decodeOld(parts[i], firstElementChords: firstElementChords);
    songParts.add(SongPart(songElementOld.getText(), songElementOld.getChords(), false));
  }

  return SongDraft(
    id: id,
    title: basicData.title,
    hidTitles: [],
    authors: [basicData.author],
    composers: [],
    performers: [basicData.performer],
    contribRefs: [ContributorRef(person: Person(name: basicData.moderator), emailRef: null, userKeyRef: null)],
    contributorData: null,
    youtubeVideoId: basicData.youtubeLink==null?
      null:
      youtubeVideoIdFromLink(basicData.youtubeLink!),

    tags: basicData.tags,

    releaseDate: null,
    showRelDateMonth: false,
    showRelDateDay: false,

    hasRefren: hasRefren,
    refrenPart: refrenPart,

    songParts: songParts,
  );
}
