import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The browser's history, as the app sees it: the entries the app adds or
/// replaces, and the back and forward buttons.
class FakeBrowser {
  final WidgetTester tester;
  final List<(String, Object?)> entries = [];
  int current = -1;

  FakeBrowser(this.tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.method != 'routeInformationUpdated') return null;
      final args = call.arguments as Map;
      final entry = (args['uri'] as String, args['state']);
      if (args['replace'] == true && current >= 0) {
        entries[current] = entry;
      } else {
        entries.removeRange(current + 1, entries.length);
        entries.add(entry);
        current++;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, null));
  }

  String get location => entries[current].$1;

  /// The address bar, entry by entry, up to the current one.
  List<String> get trail => entries.take(current + 1).map((e) => e.$1).toList();

  Future<void> _show((String, Object?) entry) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': entry.$1, 'state': entry.$2}),
    ),
    (_) {},
  );

  void back() {
    current--;
    _show(entries[current]);
  }

  void forward() {
    current++;
    _show(entries[current]);
  }

  /// Typed into the address bar (or a link followed): no state with it.
  Future<void> open(String location) async {
    entries.removeRange(current + 1, entries.length);
    entries.add((location, null));
    current++;
    await _show(entries[current]);
  }
}
