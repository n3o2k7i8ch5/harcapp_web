import 'package:flutter/material.dart';

/// Strona na czas, gdy baza w przeglądarce jest zajęta przez inną kartę ze
/// starszą wersją HarcAppa i nie da się jej zaktualizować. Zamiast pustej
/// strony mówimy, co zrobić; gdy baza się zwolni, start idzie dalej sam
/// i tę stronę zastępuje właściwa aplikacja.
class DatabaseBlockedPage extends StatelessWidget{

  const DatabaseBlockedPage({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HarcApp',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Builder(
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'HarcApp jest otwarty w innej karcie',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tamta karta ma starszą wersję strony i blokuje jej aktualizację. '
                    'Zamknij ją albo odśwież — ta strona wczyta się wtedy sama.',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

}
