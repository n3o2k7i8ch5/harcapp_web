import 'package:flutter/material.dart';
import 'package:harcapp_core/comm_classes/color_pack.dart';

import '../top_navigation_bar.dart';

class BaseScaffold extends StatelessWidget{

  final GlobalKey? scaffoldKey;
  final Widget? drawer;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final Color? backgroundColor;
  final bool avoidKeyboard;
  final bool extendBody;

  const BaseScaffold({
    this.scaffoldKey,
    this.drawer,
    required this.body,
    this.backgroundColor,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.avoidKeyboard = true,
    this.extendBody = false,
    super.key
  });

  @override
  Widget build(BuildContext context) {
    final showBottomNav = MainBottomNavBar.shouldShow(context);
    
    return MediaQuery.removePadding(
      context: context,
      child: Scaffold(
        key: scaffoldKey,
        appBar: TopNavigationBar(withMenuIcon: drawer!=null),
        drawer: drawer,
        body: body,
        backgroundColor: backgroundColor ?? background_(context),
        bottomNavigationBar: bottomNavigationBar ?? (showBottomNav ? const MainBottomNavBar() : null),
        floatingActionButton: floatingActionButton,
        resizeToAvoidBottomInset: avoidKeyboard,
        extendBody: extendBody,
      ),
    );
  }

}
