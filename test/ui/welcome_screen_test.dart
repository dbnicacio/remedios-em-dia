// TDD: num app recém-instalado dá para importar sem cadastrar ninguém antes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/ui/welcome_screen.dart';

import 'fake_store.dart';

void main() {
  testWidgets('a primeira tela oferece importar os dados', (tester) async {
    await tester.pumpWidget(withStore(FakeStore(), const WelcomeScreen()));
    await tester.scrollUntilVisible(
      find.text('Importar dados'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.widgetWithText(OutlinedButton, 'Importar dados'), findsOneWidget);
  });
}
