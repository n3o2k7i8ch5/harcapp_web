part of '../email_song_dialog.dart';

final RegExp _nonAlnumRe = RegExp(r'[^\p{L}\p{N}]', unicode: true);

/// Porównanie „luźne" pól tekstowych: tylko litery i cyfry (Unicode),
/// lowercase. Ignoruje kropki, spacje, cudzysłowy, myślniki, etc.
String _normText(String? s) =>
    s == null ? '' : s.toLowerCase().replaceAll(_nonAlnumRe, '');

bool _srodowiskoEqLoose(Srodowisko? a, Srodowisko? b){
  if(a == null && b == null) return true;
  if(a == null || b == null) return false;
  return a.hufiecSlug?.toLowerCase() == b.hufiecSlug?.toLowerCase()
      && a.choragiewSlug?.toLowerCase() == b.choragiewSlug?.toLowerCase()
      && a.okregSlug?.toLowerCase() == b.okregSlug?.toLowerCase()
      && a.orgSlug?.toLowerCase() == b.orgSlug?.toLowerCase()
      && _normText(a.custom) == _normText(b.custom);
}

bool _personGotSenderEmailAdded(ParsedContribEmail p, String? senderEmail){
  if(p.registered == null || senderEmail == null) return false;
  return !p.registered!.emails.any((e) => normalizedEmail(e) == normalizedEmail(senderEmail));
}

bool _isVeteran(String? senderEmail) => registeredPersonByEmail(senderEmail) != null;

bool _needsUpdate(ParsedContribEmail p, String? senderEmail){
  if(p.registered == null) return false;
  final stored = registeredPersonByEmail(senderEmail);
  if(stored == null) return false;
  final a = stored.person;
  final b = p.registered!.person;
  return a.rankHarc != b.rankHarc
      || a.rankInstr != b.rankInstr
      || _normText(a.name) != _normText(b.name)
      || _normText(a.druzyna) != _normText(b.druzyna)
      || _normText(a.comment) != _normText(b.comment)
      || !_srodowiskoEqLoose(a.srodowisko, b.srodowisko);
}

class _SenderBlock extends StatefulWidget {

  /// Adres wyciągnięty przez parser z treści mejla — `null`, jeśli parser
  /// nic nie znalazł.
  final String? parsedSenderEmail;
  /// Wybrany ostatecznie adres (z parsera lub z ręcznego wpisania).
  final String? effectiveSenderEmail;
  /// Wywoływane, gdy użytkownik zmienia ręczny wpis.
  final ValueChanged<String> onManualChanged;

  const _SenderBlock({
    required this.parsedSenderEmail,
    required this.effectiveSenderEmail,
    required this.onManualChanged,
  });

  @override
  State<_SenderBlock> createState() => _SenderBlockState();
}

class _SenderBlockState extends State<_SenderBlock> {

  late TextEditingController _manualController;

  @override
  void initState() {
    super.initState();
    _manualController = TextEditingController();
  }

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  Widget _warningIcon(String message) => AppTooltip(
    message: message,
    child: Icon(
      MdiIcons.alertCircle,
      color: Colors.orange.shade800,
      size: Dimen.textSizeBig + 2,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final parsed = widget.parsedSenderEmail;
    final isHarcappInbox = parsed != null && parsed.toLowerCase() == kHarcappEmail;

    final Widget body;
    final Widget? trailing;

    if(parsed != null){
      body = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: AppText(parsed, size: Dimen.textSizeBig, selectable: true)),
          if(isHarcappInbox) ...[
            SizedBox(width: Dimen.defMarg),
            _warningIcon('To adres skrzynki HarcAppa — najpewniej parser '
                'wyciągnął zły adres z cytowanej odpowiedzi.'),
          ],
        ],
      );
      trailing = SimpleButton.from(
        context: context,
        margin: EdgeInsets.zero,
        padding: EdgeInsets.all(Dimen.defMarg),
        iconSize: Dimen.iconSmallSize,
        icon: MdiIcons.contentCopy,
        onTap: () {
          Clipboard.setData(ClipboardData(text: parsed));
          AppScaffold.showMessage(context, text: 'Skopiowano!');
        },
      );
    } else {
      // Brak wykrytego adresu — pozwalamy wpisać ręcznie.
      final manualEmpty = widget.effectiveSenderEmail == null;
      body = TextField(
        controller: _manualController,
        onChanged: widget.onManualChanged,
        style: AppTextStyle(fontSize: Dimen.textSizeBig, color: textEnab_(context)),
        decoration: InputDecoration(
          hintText: 'Wpisz adres nadawcy',
          hintStyle: AppTextStyle(fontSize: Dimen.textSizeBig, color: hintEnab_(context)),
          border: InputBorder.none,
          isCollapsed: true,
        ),
      );
      trailing = manualEmpty
          ? Padding(
              padding: EdgeInsets.symmetric(horizontal: Dimen.defMarg),
              child: _warningIcon('Parser nie znalazł adresu nadawcy — wpisz go ręcznie, '
                  'inaczej zgoda nie zostanie zapisana w piosence.'),
            )
          : null;
    }

    return _SectionCard(
      child: _IconRow(icon: MdiIcons.emailOutline, child: body, trailing: trailing),
    );
  }
}

class _PersonBlock extends StatefulWidget {

  final RegisteredContributor registered;
  final bool addedSenderEmail;
  final bool isVeteran;
  final bool hasUpdate;
  final List<String> parseWarnings;

  const _PersonBlock({
    required this.registered,
    required this.addedSenderEmail,
    required this.isVeteran,
    required this.hasUpdate,
    this.parseWarnings = const [],
  });

  @override
  State<_PersonBlock> createState() => _PersonBlockState();

}

class _PersonBlockState extends State<_PersonBlock> with SingleTickerProviderStateMixin {

  late TabController _tabController;

  /// Hufiec zastosowany z sugestii — null jeśli nie zastosowano.
  Hufiec? _appliedHufiec;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _appliedHufiec = _detectHufiec(widget.registered.person.srodowisko);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  RegisteredContributor get _effective {
    if(_appliedHufiec == null) return widget.registered;
    final p = widget.registered.person;
    return RegisteredContributor(
      person: Person(
        name: p.name,
        rankHarc: p.rankHarc,
        rankInstr: p.rankInstr,
        druzyna: p.druzyna,
        srodowisko: Srodowisko.hufiec(
          _appliedHufiec!.slug,
          showChoragiew: false,
          showOkreg: false,
        ),
        comment: p.comment,
      ),
      emails: widget.registered.emails,
      userKey: widget.registered.userKey,
    );
  }

  /// Szuka hufca pasującego do `custom` w danym [Srodowisko]. Zwraca `null`,
  /// jeśli struktura nie jest pusta lub `custom` < 3 znaki.
  static Hufiec? _detectHufiec(Srodowisko? s){
    if(s == null) return null;
    if(s.hufiecSlug != null || s.choragiewSlug != null || s.okregSlug != null || s.orgSlug != null) return null;
    final t = (s.custom ?? '').trim().toLowerCase();
    if(t.length < 3) return null;
    for(final h in hufce){
      final n = h.name.toLowerCase();
      if(n.contains(t) || t.contains(n)) return h;
    }
    return null;
  }

  String get _dartCode => registeredContributorDartCode(_effective);
  String get _jsonCode => const JsonEncoder.withIndent('  ').convert({
    ..._effective.person.toApiJsonMap(),
    'email': _effective.emails,
  });

  String get _activeCode => _tabController.index == 0 ? _dartCode : _jsonCode;

  Widget _hufiecSuggestionBanner() {
    final applied = _appliedHufiec;
    if(applied != null)
      return Padding(
        padding: EdgeInsets.only(top: Dimen.defMarg),
        child: Align(
          alignment: Alignment.centerLeft,
          child: _Pill.green(
            'Wykryto i użyto: ${applied.name}',
            trailingIcon: MdiIcons.undoVariant,
            onTap: () => setState(() => _appliedHufiec = null),
          ),
        ),
      );

    final suggested = _detectHufiec(widget.registered.person.srodowisko);
    if(suggested == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: Dimen.defMarg),
      child: Align(
        alignment: Alignment.centerLeft,
        child: _Pill.amber(
          'Wykryto: ${suggested.name}',
          trailingIcon: MdiIcons.chevronRight,
          onTap: () => setState(() => _appliedHufiec = suggested),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contentBg = backgroundIcon_(context);
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconRow(
            icon: MdiIcons.accountOutline,
            child: AppText('Osoba dodająca', size: Dimen.textSizeBig, selectable: true),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _VeteranBadge(isVeteran: widget.isVeteran, hasUpdate: widget.hasUpdate),
                SizedBox(width: Dimen.defMarg),
                SimpleButton.from(
                  context: context,
                  margin: EdgeInsets.zero,
                  padding: EdgeInsets.all(Dimen.defMarg),
                  iconSize: Dimen.iconSmallSize,
                  icon: MdiIcons.contentCopy,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _activeCode));
                    AppScaffold.showMessage(context, text: 'Skopiowano!');
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: Dimen.defMarg),
          _FolderTabs(
            activeIndex: _tabController.index,
            contentBg: contentBg,
            labels: const ['Dart', 'JSON'],
            onTap: (i) {
              _tabController.animateTo(i);
              setState((){});
            },
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(Dimen.defMarg + 2),
            decoration: BoxDecoration(
              color: contentBg,
              borderRadius: BorderRadius.only(
                topLeft: _tabController.index == 0 ? Radius.zero : Radius.circular(6),
                topRight: Radius.circular(6),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: SelectableText(
              _activeCode,
              style: TextStyle(
                color: textEnab_(context),
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
          _hufiecSuggestionBanner(),
          if(widget.parseWarnings.isNotEmpty) ...[
            SizedBox(height: Dimen.defMarg),
            _ParseWarningsBlock(warnings: widget.parseWarnings),
          ],
          if(widget.addedSenderEmail) ...[
            SizedBox(height: Dimen.defMarg),
            Center(
              child: AppText(
                'Adres nadawcy dodany automatycznie.',
                color: hintEnab_(context),
                textAlign: TextAlign.center,
                selectable: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

}

class _ParseWarningsBlock extends StatelessWidget {

  final List<String> warnings;

  const _ParseWarningsBlock({required this.warnings});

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
              Flexible(
                child: SelectableText(
                  'Pola nierozpoznane - popraw ręcznie:',
                  style: AppTextStyle(
                    color: color,
                    fontWeight: weightHalfBold,
                    fontSize: Dimen.textSizeBig,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(left: iconSize + iconGap, top: Dimen.defMarg / 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for(final w in warnings)
                  Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: SelectableText(
                      '• $w',
                      style: TextStyle(
                        color: textEnab_(context),
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

class _VeteranBadge extends StatelessWidget {

  final bool isVeteran;
  final bool hasUpdate;

  const _VeteranBadge({required this.isVeteran, this.hasUpdate = false});

  @override
  Widget build(BuildContext context) {
    final base = isVeteran ? _Pill.green('weteran') : _Pill.amber('świeżak');
    if(!isVeteran || !hasUpdate) return base;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        base,
        SizedBox(width: Dimen.defMarg),
        _Pill.amber('aktualizacja'),
      ],
    );
  }

}

class _FolderTabs extends StatelessWidget {

  final int activeIndex;
  final Color contentBg;
  final List<String> labels;
  final void Function(int) onTap;

  const _FolderTabs({
    required this.activeIndex,
    required this.contentBg,
    required this.labels,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for(int i = 0; i < labels.length; i++)
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onTap(i),
            borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: Dimen.defMarg + 4, vertical: 4),
              decoration: BoxDecoration(
                color: i == activeIndex ? contentBg : Colors.transparent,
                borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  color: i == activeIndex ? textEnab_(context) : hintEnab_(context),
                  fontSize: Dimen.textSizeSmall,
                  fontWeight: i == activeIndex ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
    ],
  );

}
