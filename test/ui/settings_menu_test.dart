// TDD: Ajustes é um menu curto; Família e o resto ficam dentro dele.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';
import 'package:remedios_em_dia/ui/settings_screen.dart';

import 'fake_store.dart';

void main() {
  testWidgets('mostra as entradas do menu', (tester) async {
    await tester.pumpWidget(withStore(FakeStore(), const SettingsScreen()));
    for (final title in ['Família', 'Alarmes', 'Tema', 'Seus dados', 'Sobre o app']) {
      expect(find.widgetWithText(ListTile, title), findsOneWidget, reason: title);
    }
  });

  testWidgets('Família abre a lista de pessoas', (tester) async {
    await tester.pumpWidget(withStore(FakeStore(), const SettingsScreen()));
    await tester.tap(find.widgetWithText(ListTile, 'Família'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar pessoa'), findsOneWidget);
  });

  testWidgets('avisa no menu quando falta uma permissão do alarme', (tester) async {
    const denied = AlarmPermissions(notifications: true, exact: false, fullScreen: true);
    await tester.pumpWidget(withStore(FakeStore(permissions: denied), const SettingsScreen()));
    expect(find.text('Falta uma permissão'), findsOneWidget);
  });
}
