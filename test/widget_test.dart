import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lounge_os/pages/login_page.dart';

void main() {
  testWidgets('Login-Seite zeigt die Eingabefelder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const TestApp(),
    );

    expect(find.text('LoungeOS'), findsOneWidget);
    expect(find.text('E-Mail'), findsOneWidget);
    expect(find.text('Passwort'), findsOneWidget);
    expect(find.text('Anmelden'), findsOneWidget);
  });
}

class TestApp extends StatelessWidget {
  const TestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: LoginPage(),
    );
  }
}