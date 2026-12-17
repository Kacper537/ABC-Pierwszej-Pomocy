import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:abc_pierwszej_pomocy/screens/home_screen.dart';

// Test ekranu głównego: skróty przenoszą do właściwych zakładek.
void main() {
  Future<int?> tapTile(WidgetTester tester, String label) async {
    int? openedTab;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeScreen(onNavigateToTab: (tab) => openedTab = tab)),
    ));
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    return openedTab;
  }

  testWidgets('Ekran główny pokazuje skróty do modułów', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeScreen(onNavigateToTab: (_) {})),
    ));

    expect(find.text('Baza wiedzy'), findsOneWidget);
    expect(find.text('Sprawdź wiedzę'), findsOneWidget);
    expect(find.text('Interaktywne Scenariusze'), findsOneWidget);
  });

  testWidgets('Skrót "Baza wiedzy" otwiera zakładkę nauki', (tester) async {
    expect(await tapTile(tester, 'Baza wiedzy'), 1);
  });

  testWidgets('Skrót "Sprawdź wiedzę" otwiera zakładkę quizu', (tester) async {
    expect(await tapTile(tester, 'Sprawdź wiedzę'), 2);
  });

  testWidgets('Skrót do scenariuszy otwiera zakładkę scenariuszy', (tester) async {
    expect(await tapTile(tester, 'Interaktywne Scenariusze'), 3);
  });
}
