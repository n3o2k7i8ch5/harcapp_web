import 'page_hidden_stub.dart'
    if (dart.library.js_interop) 'page_hidden_web.dart' as platform;

/// Woła [callback], gdy strona chowa się albo zamyka (przełączenie karty,
/// zminimalizowanie, odświeżenie, zamknięcie) — ostatnia pewna chwila, żeby
/// dopisać to, co czeka na zapis. Zwraca funkcję, która przestaje słuchać.
/// Poza przeglądarką (testy) nic nie robi.
void Function() onPageHidden(void Function() callback) => platform.onPageHidden(callback);
