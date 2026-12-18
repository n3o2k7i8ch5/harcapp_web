part of '../email_song_dialog.dart';

class _SongPreviewBlock extends StatefulWidget {

  final SongDraft song;

  const _SongPreviewBlock({required this.song, super.key});

  @override
  State<_SongPreviewBlock> createState() => _SongPreviewBlockState();

}

class _SongPreviewBlockState extends State<_SongPreviewBlock> {

  late ScrollController scrollController;
  late SongBaseSettings settings;

  @override
  void initState() {
    scrollController = ScrollController();
    settings = SongBaseSettings();
    super.initState();
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SongWidgetTemplate(
    widget.song.preview,
    settings,
    cacheSizes: false,
    scrollController: scrollController,
  );

}

class _AlreadyExistsBanner extends StatelessWidget {

  final SongDraft song;

  const _AlreadyExistsBanner({required this.song});

  @override
  Widget build(BuildContext context) => Consumer<SimilarSongProvider>(
    builder: (context, simProv, _){
      if(!simProv.loaded) return const SizedBox.shrink();

      // Piosenka z mejla jeszcze nie jest w warsztacie, ale porównujemy ją
      // i z apką, i z warsztatem — do niego zaraz trafi.
      List<SongMatch<Object>> matches = simProv.matchesFor(song);
      if(matches.isEmpty) return const SizedBox.shrink();

      SongMatch<Object> best = matches.first;
      Color color = matchLevelColor(best.level);

      return Padding(
        padding: EdgeInsets.only(top: Dimen.defMarg),
        child: Material(
          borderRadius: BorderRadius.circular(AppCard.bigRadius),
          color: color.withValues(alpha: 0.12),
          clipBehavior: Clip.hardEdge,
          child: InkWell(
            onTap: () => showSimilarSongViewer(
              context,
              currentSong: song,
              matches: matches,
              currentLabel: 'z mejla',
            ),
            child: Row(
              children: [
                Padding(
                  padding: EdgeInsets.all(Dimen.iconMarg),
                  child: Icon(MdiIcons.musicBoxMultiple, color: color),
                ),
                Expanded(
                  child: Text(
                    similarSongsSummary(matches),
                    style: AppTextStyle(
                      color: color,
                      fontWeight: weightHalfBold,
                      fontSize: Dimen.textSizeBig,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(Dimen.iconMarg),
                  child: Icon(MdiIcons.eye, color: color),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

}
