// TDD: nada pode ficar atrás dos botões de navegação do Android.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/ui/family_screen.dart';
import 'package:remedios_em_dia/ui/widgets.dart';

import 'fake_store.dart';

const _bar = 48.0;
const _height = 800.0;

void _phoneWithButtons(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, _height);
  tester.view.padding = const FakeViewPadding(bottom: _bar);
  tester.view.viewPadding = const FakeViewPadding(bottom: _bar);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('o último item da lista fica acima dos botões do sistema', (tester) async {
    _phoneWithButtons(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageList(
            children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('item $i'))],
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(find.text('item 29')).dy, lessThanOrEqualTo(_height - _bar));
  });

  testWidgets('o botão Salvar pessoa fica acima dos botões do sistema', (tester) async {
    _phoneWithButtons(tester);
    await tester.pumpWidget(withStore(FakeStore(), const FamilyScreen()));
    await tester.tap(find.text('Adicionar pessoa'));
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, 'Salvar pessoa');
    expect(tester.getBottomLeft(button).dy, lessThanOrEqualTo(_height - _bar));
  });
}
