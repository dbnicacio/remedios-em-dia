// Com a fonte do celular em 2x, a dose precisa continuar visível no alarme e os
// campos do cadastro não podem cortar o texto.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';
import 'package:remedios_em_dia/ui/alarm_screen.dart';
import 'package:remedios_em_dia/ui/history_screen.dart';
import 'package:remedios_em_dia/ui/medicine_form.dart';
import 'package:remedios_em_dia/ui/theme.dart';
import 'package:remedios_em_dia/state/app_store.dart';
import 'package:remedios_em_dia/domain/format.dart';

import 'fake_store.dart';

final _slot = DateTime(2026, 12, 3, 8);

FakeStore _loja() => FakeStore()
  ..data = Snapshot(
    profiles: const [Profile(id: 1, name: 'Rex', color: 0, kind: ProfileKind.pet)],
    medicines: const [
      Medicine(id: 1, profileId: 1, name: 'Amoxicilina com clavulanato', strength: '250 mg'),
      Medicine(id: 2, profileId: 1, name: 'Xarope'),
    ],
    versions: {
      1: [ScheduleVersion(medicineId: 1, effectiveFrom: DateTime(2026, 12), startDate: DateTime(2026, 12), times: const [480], dose: 100)],
    },
    records: [
      DoseRecord(medicineId: 1, scheduledAt: DateTime(2026, 12, 2, 8), status: DoseStatus.taken, dose: 100, recordedAt: DateTime(2026, 12, 2, 8, 5)),
      DoseRecord(medicineId: 2, scheduledAt: DateTime(2026, 12, 2, 9), status: DoseStatus.taken, dose: 100, recordedAt: DateTime(2026, 12, 2, 9, 5)),
    ],
  );

Future<void> _abrir(WidgetTester t, Widget tela, {double escala = 1}) async {
  // As medidas só valem com a fonte do app.
  await t.runAsync(() async {
    final fonte = FontLoader('Atkinson')
      ..addFont(rootBundle.load('assets/fonts/AtkinsonHyperlegibleNext-Regular.ttf'));
    await fonte.load();
  });
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = escala;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  await t.pumpWidget(
    StoreScope(
      store: _loja(),
      child: MaterialApp(theme: buildTheme(Brightness.light), home: tela),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('alarme com fonte 2x mostra a dose acima do botão', (t) async {
    final intent = AlarmIntent.parse(dosePayload(1, _slot, [1]))!;
    await _abrir(t, AlarmScreen(intent: intent), escala: 2);
    final dose = t.getRect(find.text(formatDose(100, DoseUnit.tablet)));
    final botao = t.getRect(find.widgetWithText(FilledButton, 'Dei'));
    expect(dose.bottom, lessThanOrEqualTo(botao.top));
    // Os demais botões continuam alcançáveis, rolando.
    await t.scrollUntilVisible(find.text('Pular dose'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Adiar 10 min'), findsOneWidget);
  });

  testWidgets('cadastro com fonte 2x empilha a quantidade e o tipo', (t) async {
    await _abrir(t, const MedicineForm(), escala: 2);
    final quantidade = t.getRect(find.widgetWithText(TextFormField, 'Quanto dar'));
    final tipo = t.getRect(find.byType(DropdownButtonFormField<DoseUnit>));
    expect(tipo.top, greaterThanOrEqualTo(quantidade.bottom));
  });

  testWidgets('cadastro com fonte normal mantém os campos lado a lado', (t) async {
    await _abrir(t, const MedicineForm());
    final quantidade = t.getRect(find.widgetWithText(TextFormField, 'Quanto dar'));
    final tipo = t.getRect(find.byType(DropdownButtonFormField<DoseUnit>));
    expect(tipo.left, greaterThan(quantidade.right));
  });

  testWidgets('histórico alinha todos os registros à esquerda', (t) async {
    await _abrir(t, const HistoryScreen());
    expect(
      t.getTopLeft(find.text('Xarope')).dx,
      t.getTopLeft(find.text('Amoxicilina com clavulanato 250 mg')).dx,
    );
  });
}
