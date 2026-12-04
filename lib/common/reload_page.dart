import 'reload_page_stub.dart'
    if (dart.library.js_interop) 'reload_page_web.dart' as platform;

/// Wczytuje stronę od nowa (w przeglądarce — tę samą, pod tym samym adresem).
/// Poza przeglądarką (testy) nic nie robi.
void reloadPage() => platform.reloadPage();
