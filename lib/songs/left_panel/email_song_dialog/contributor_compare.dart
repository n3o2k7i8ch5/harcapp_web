part of '../email_song_dialog.dart';

// Porównania zgłoszonych autorów z zapamiętanymi (bez widżetów).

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
