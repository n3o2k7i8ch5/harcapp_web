import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:harcapp_core/comm_widgets/app_toast.dart';

/// Krótki komunikat na środku strony.
void showMessage(
    BuildContext context,
    String text,
    { String? buttonText,
      void Function()? onButtonPressed,
      Color? backgroundColor,
      Color? textColor,
      Duration duration = const Duration(seconds: 3)
    }){

  if(kIsWeb){
    Fluttertoast.showToast(
      msg: text,
      toastLength: Toast.LENGTH_LONG,
      gravity: ToastGravity.CENTER,
      backgroundColor: backgroundColor,
      textColor: textColor,
      fontSize: 16.0,
      webPosition: 'center',
      timeInSecForIosWeb: duration.inSeconds,
      webShowClose: true,
    );
    return;
  }

  showAppToast(
      context,
      text: text,
      background: backgroundColor,
      textColor: textColor,
      duration: duration,

      buttonText: buttonText,
      onButtonPressed: () => onButtonPressed==null?null:onButtonPressed()
  );

}
