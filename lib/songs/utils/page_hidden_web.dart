import 'dart:js_interop';

import 'package:web/web.dart' as web;

void Function() onPageHidden(void Function() callback){
  // `visibilitychange` przychodzi też na telefonach, gdzie `pagehide` przy
  // zamykaniu karty potrafi nie przyjść; `pagehide` łapie resztę.
  final JSFunction onVisibilityChange = ((web.Event _){
    if(web.document.visibilityState == 'hidden') callback();
  }).toJS;
  final JSFunction onPageHide = ((web.Event _) => callback()).toJS;

  web.document.addEventListener('visibilitychange', onVisibilityChange);
  web.window.addEventListener('pagehide', onPageHide);

  return (){
    web.document.removeEventListener('visibilitychange', onVisibilityChange);
    web.window.removeEventListener('pagehide', onPageHide);
  };
}
