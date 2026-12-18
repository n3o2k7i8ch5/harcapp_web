import 'dart:convert';
import 'package:harcapp_core/comm_widgets/app_tooltip.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';
import 'package:harcapp_core/comm_classes/regexp_email.dart';
import 'package:harcapp_core/comm_widgets/app_bar.dart';
import 'package:harcapp_core/comm_widgets/app_card.dart';
import 'package:harcapp_core/comm_widgets/app_scaffold.dart';
import 'package:harcapp_core/comm_widgets/app_text.dart';
import 'package:harcapp_core/comm_widgets/simple_button.dart';
import 'package:harcapp_core/song_book/submission/submission_contributor.dart';
import 'package:harcapp_core/values/people/registered_contributor_code.dart';
import 'package:harcapp_core/song_book/parse_contrib_email.dart';
import 'package:harcapp_core/song_book/submission/submission_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:harcapp_core/song_book/parse_contrib_email_old_app.dart';
import 'package:harcapp_core/song_book/similarity/similarity_widgets.dart';
import 'package:harcapp_core/song_book/similarity/similarity.dart';
import 'package:harcapp_core/song_book/song_editor/song_draft.dart';
import 'package:harcapp_core/song_book/widgets/song_widget_template.dart';
import 'package:harcapp_core/values/dimen.dart';
import 'package:harcapp_core/values/people/models.dart';
import 'package:harcapp_core/values/people/utils.dart';
import 'package:harcapp_core/values/srodowiska/hufce.dart';
import 'package:harcapp_core/values/srodowiska/models.dart';
import 'package:harcapp_core/comm_classes/app_text_style.dart';
import 'package:harcapp_core/values/strings.dart';
import 'package:harcapp_web/consts.dart';
import 'package:harcapp_web/songs/providers.dart';
import 'package:harcapp_web/songs/song_address.dart';
import 'package:harcapp_web/songs/similar_song_viewer.dart';
import 'package:harcapp_web/songs/song_preview_widget.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

part 'email_song_dialog/preview_panel.dart';
part 'email_song_dialog/contributor_blocks.dart';
part 'email_song_dialog/contributor_compare.dart';
part 'email_song_dialog/song_blocks.dart';
part 'email_song_dialog/section_widgets.dart';

class EmailSongDialog extends StatefulWidget{

  final void Function()? onSaved;

  const EmailSongDialog({this.onSaved, super.key});

  @override
  State<StatefulWidget> createState() => EmailSongDialogState();

}

class EmailSongDialogState extends State<EmailSongDialog> {

  late TextEditingController controller;
  ParsedContribEmail? _parsed;
  String? _parseError;
  /// Coś, o czym trzeba powiedzieć, choć piosenka się wczytała.
  String? _warning;
  String _manualSenderEmail = '';

  String? get _effectiveSenderEmail {
    final fromParse = _parsed?.senderEmail;
    if(fromParse != null && fromParse.trim().isNotEmpty) return fromParse;
    final manual = _manualSenderEmail.trim();
    if(manual.isEmpty || !regExpEmail.hasMatch(manual)) return null;
    return normalizedEmail(manual);
  }

  @override
  void initState() {
    controller = TextEditingController();
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _onTextChanged(String text){
    if(text.trim().isEmpty){
      setState((){ _parsed = null; _parseError = null; _warning = null; });
      return;
    }
    // Treść pliku zgłoszenia też wolno wkleić: to zwykły JSON.
    if(text.trimLeft().startsWith('{') && _applySubmissionFile(text)) return;
    try {
      final result = parseContribEmail(text);
      setState((){ _parsed = result; _parseError = null; _warning = null; });
    } catch(e){
      setState((){ _parsed = null; _parseError = e.toString(); _warning = null; });
    }
  }

  /// Nowy format: piosenka jest w załączniku, a treść mejla niesie sam
  /// dopisek autora.
  Future<void> _pickSubmissionFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: [kSubmissionFileExtension],
    );
    if(file == null) return;
    final bytes = await file.readAsBytes();
    _applySubmissionFile(utf8.decode(bytes));
  }

  /// `true`, gdy to był plik zgłoszenia — także uszkodzony, którego nie
  /// ratujemy starym parserem.
  bool _applySubmissionFile(String raw){
    try {
      final file = SongSubmissionFile.decode(raw);
      setState((){
        _parsed = ParsedContribEmail.fromSubmissionFile(file, controller.text);
        _parseError = null;
        _warning = file.submissions.length > 1
            ? 'W pliku jest ${file.submissions.length} zgłoszeń — wczytane jest '
                'pierwsze. Resztę wczytaj osobno.'
            : null;
      });
      return true;
    } on SubmissionFileError catch(e){
      setState((){ _parsed = null; _parseError = e.message; _warning = null; });
      return true;
    } catch(_){
      return false;
    }
  }

  RegisteredContributor? get _enrichedRegistered {
    final registered = _parsed?.registered;
    if(registered == null) return null;
    final senderEmail = _effectiveSenderEmail;
    if(senderEmail == null) return registered;
    if(registered.emails.any((e) => e.toLowerCase() == senderEmail.toLowerCase())) return registered;
    return RegisteredContributor(
      person: registered.person,
      emails: [...registered.emails, senderEmail],
      userKey: registered.userKey,
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.of(context).size.height * 0.85,
    child: Column(
      children: [

        AppBarX(title: 'Piosenka z mejla'),

        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

              SizedBox(
                width: songPreviewWidth + 24,
                child: Padding(
                  padding: EdgeInsets.all(Dimen.defMarg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [

                      // Zgłoszenia z apki jadą plikiem.
                      SimpleButton.from(
                        context: context,
                        icon: MdiIcons.paperclip,
                        text: 'Wczytaj plik zgłoszenia (.$kSubmissionFileExtension)',
                        onTap: _pickSubmissionFile,
                      ),

                      SizedBox(height: Dimen.defMarg),

                      Expanded(child: _SectionCard(
                    child: TextField(
                      maxLines: null,
                      expands: true,
                      controller: controller,
                      textAlignVertical: TextAlignVertical.top,
                      onChanged: _onTextChanged,
                      style: TextStyle(color: textEnab_(context), fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Wklej treść mejla z piosenką (włącznie z nagłówkami '
                          'Gmaila) albo sam plik zgłoszenia',
                        hintStyle: TextStyle(color: hintEnab_(context)),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isCollapsed: true,
                      ),
                    ),
                  )),

                    ],
                  ),
                ),
              ),

              SizedBox(
                width: songPreviewWidth + 24,
                child: _PreviewPanel(
                  parsed: _parsed,
                  parseError: _parseError,
                  rawEmpty: controller.text.trim().isEmpty,
                  enrichedRegistered: _enrichedRegistered,
                  effectiveSenderEmail: _effectiveSenderEmail,
                  onManualSenderEmailChanged: (value) =>
                      setState(() => _manualSenderEmail = value),
                ),
              ),

            ],
          ),
        ),

        if(_warning case final warning?)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: Dimen.sideMarg, vertical: Dimen.defMarg),
            child: Text(
              warning,
              style: AppTextStyle(color: Colors.red, fontWeight: weightHalfBold),
            ),
          ),

        Material(
          color: cardEnab_(context),
          child: SimpleButton(
            radius: 0,
            padding: EdgeInsets.all(Dimen.iconMarg),
            onTap: _parsed == null ? null : _save,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(MdiIcons.plus, color: _parsed == null ? iconDisab_(context) : iconEnab_(context)),
                SizedBox(width: Dimen.iconMarg),
                Text(
                  'Dodaj piosenkę',
                  style: AppTextStyle(
                    fontWeight: weightHalfBold,
                    color: _parsed == null ? iconDisab_(context) : iconEnab_(context),
                  ),
                ),
              ],
            ),
          ),
        ),

      ],
    ),
  );

  void _save(){
    if(_parsed == null){
      AppScaffold.showMessage(context, text: 'Najpierw wklej poprawnie sformatowanego mejla.');
      return;
    }

    final parsedSong = _parsed!.song;
    // Ta sama reguła, co w piosenkomacie: zgoda (albo „brak”) i adres nadawcy
    // w jedynej karcie osoby, a nie obok niej.
    applySubmissionContributor(_parsed!, sender: _effectiveSenderEmail);

    parsedSong.id = parsedSong.idFromTitle(
        withPerformer: BindTitleFileNameProvider.of(context).bindPerformer);

    WorkshopSongsProvider.of(context).addOff(parsedSong);
    widget.onSaved?.call();
    openSong(context, parsedSong);
    Navigator.pop(context);
  }

}
