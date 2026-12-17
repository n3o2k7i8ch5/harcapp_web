part of '../email_song_dialog.dart';

class _PreviewPanel extends StatelessWidget {

  final ParsedContribEmail? parsed;
  final String? parseError;
  final bool rawEmpty;
  final RegisteredContributor? enrichedRegistered;
  final String? effectiveSenderEmail;
  final ValueChanged<String> onManualSenderEmailChanged;

  const _PreviewPanel({
    required this.parsed,
    required this.parseError,
    required this.rawEmpty,
    required this.enrichedRegistered,
    required this.effectiveSenderEmail,
    required this.onManualSenderEmailChanged,
  });

  @override
  Widget build(BuildContext context) {

    if(rawEmpty)
      return Padding(
        padding: EdgeInsets.all(Dimen.defMarg),
        child: Center(
          child: AppText(
            'Wklej treść mejla po lewej, by zobaczyć podgląd piosenki.',
            color: hintEnab_(context),
            textAlign: TextAlign.center,
            selectable: true,
          ),
        ),
      );

    if(parsed == null)
      return Padding(
        padding: EdgeInsets.all(Dimen.defMarg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(MdiIcons.alertCircleOutline, color: Colors.red, size: 48),
            SizedBox(height: Dimen.defMarg),
            AppText(
              'Nie udało się sparsować mejla.',
              color: Colors.red,
              textAlign: TextAlign.center,
              size: Dimen.textSizeBig,
              selectable: true,
            ),
            if(parseError != null) ...[
              SizedBox(height: Dimen.defMarg),
              SelectableText(
                parseError!,
                style: TextStyle(color: hintEnab_(context), fontSize: 12),
              ),
            ],
          ],
        ),
      );

    final p = parsed!;
    return SingleChildScrollView(
      padding: EdgeInsets.all(Dimen.defMarg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [

          if(p.shape == ContribEmailShape.oldApp) ...[
            const _OldAppFormatBlock(),
            SizedBox(height: Dimen.defMarg),
          ],

          _ConsentBlock(parsed: p, senderEmail: effectiveSenderEmail),

          SizedBox(height: Dimen.defMarg),

          _SenderBlock(
            parsedSenderEmail: p.senderEmail,
            effectiveSenderEmail: effectiveSenderEmail,
            onManualChanged: onManualSenderEmailChanged,
          ),

          if(enrichedRegistered != null) ...[
            SizedBox(height: Dimen.defMarg),
            _PersonBlock(
              registered: enrichedRegistered!,
              addedSenderEmail: _personGotSenderEmailAdded(p, effectiveSenderEmail),
              isVeteran: _isVeteran(effectiveSenderEmail),
              hasUpdate: _needsUpdate(p, effectiveSenderEmail),
              parseWarnings: p.personParseWarnings,
            ),
          ],

          if(p.userMessage != null) ...[
            SizedBox(height: Dimen.defMarg),
            _UserMessageBlock(message: p.userMessage!),
          ],

          SizedBox(height: Dimen.defMarg),

          _AlreadyExistsBanner(song: p.song),

          _SongPreviewBlock(
            song: p.song,
            key: ValueKey(p.song.title + p.song.songParts.length.toString()),
          ),

        ],
      ),
    );
  }

}

class _ConsentBlock extends StatelessWidget {

  final ParsedContribEmail parsed;
  final String? senderEmail;

  const _ConsentBlock({required this.parsed, required this.senderEmail});

  @override
  Widget build(BuildContext context) {

    // To, co zapisze `applySubmissionContributor`: wersja regulaminu
    // z piosenki albo z mejla, a bez zgody — „brak”.
    final version = submissionRulesVersion(parsed);
    final consent = version != kNoConsentRulesVersion;
    final withoutSender = senderEmail == null && parsed.song.contributorData == null;

    final Color color;
    final IconData icon;
    final String message;
    if(!consent){
      color = Colors.red;
      icon = MdiIcons.closeCircleOutline;
      message = 'Autor NIE wyraził zgody na zasady — w piosence zapisze się „$kNoConsentRulesVersion”.';
    } else if(withoutSender){
      color = Colors.orange;
      icon = MdiIcons.alertCircleOutline;
      message = 'Zgoda zapisana w piosence, ale bez adresu nadawcy — podaj go niżej.';
    } else {
      color = Colors.green;
      icon = MdiIcons.checkCircleOutline;
      message = 'Zgoda autora zapisana w piosence';
    }

    return _SectionCard(
      color: color.withValues(alpha: 0.08),
      child: _IconRow(
        icon: icon,
        iconColor: color,
        child: AppText(message, size: Dimen.textSizeBig, selectable: true),
        trailing: consent
            ? Padding(
                padding: EdgeInsets.only(left: Dimen.defMarg),
                child: withoutSender? _Pill.amber(version): _Pill.green(version),
              )
            : null,
      ),
    );
  }

}

class _OldAppFormatBlock extends StatelessWidget {

  const _OldAppFormatBlock();

  @override
  Widget build(BuildContext context) {
    const iconSize = Dimen.textSizeBig + 2;
    const iconGap = Dimen.defMarg;
    final color = Colors.orange.shade900;
    return _SectionCard(
      color: Colors.orange.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(MdiIcons.alertCircle, color: color, size: iconSize),
              SizedBox(width: iconGap),
              Expanded(
                child: SelectableText(
                  'Mejl ze starej apki — odpisz autorowi:',
                  style: AppTextStyle(
                    color: color,
                    fontWeight: weightHalfBold,
                    fontSize: Dimen.textSizeBig,
                  ),
                ),
              ),
              SimpleButton.from(
                context: context,
                margin: EdgeInsets.zero,
                padding: EdgeInsets.all(Dimen.defMarg),
                iconSize: Dimen.iconSmallSize,
                icon: MdiIcons.contentCopy,
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: oldAppReplyMessage));
                  AppScaffold.showMessage(context, text: 'Skopiowano treść odpowiedzi!');
                },
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(left: iconSize + iconGap, top: Dimen.defMarg / 2),
            child: SelectableText(
              oldAppReplyMessage,
              style: TextStyle(color: textEnab_(context), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

}

class _UserMessageBlock extends StatelessWidget {

  final String message;

  const _UserMessageBlock({required this.message});

  @override
  Widget build(BuildContext context) => _SectionCard(
    child: _IconRow(
      icon: MdiIcons.messageOutline,
      crossAxisAlignment: CrossAxisAlignment.start,
      child: AppText(message, size: Dimen.textSizeNormal, selectable: true),
    ),
  );

}
