import 'package:web/web.dart' as web;

void Function()? get browserHistoryBack => () => web.window.history.back();
