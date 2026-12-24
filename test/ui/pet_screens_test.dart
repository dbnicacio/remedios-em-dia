// As telas com um pet falam com quem cuida dele; sem pet, nada muda.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/ui/category_screens.dart';
import 'package:remedios_em_dia/ui/family_screen.dart';
import 'package:remedios_em_dia/ui/medicine_form.dart';
import 'package:remedios_em_dia/ui/today_screen.dart';
import 'package:remedios_em_dia/ui/welcome_screen.dart';

import 'fake_store.dart';

FakeStore _loja(ProfileKind kind) => FakeStore()
  ..data = Snapshot(
    profiles: [Profile(id: 1, name: 'Rex', color: 0, kind: kind)],
    medicines: const [Medicine(id: 1, profileId: 1, name: 'Remédio')],
    versions: {
      1: [
        ScheduleVersion(
          medicineId: 1,
          effectiveFrom: DateTime(2026, 12, 1),
          startDate: DateTime(2026, 12, 1),
          times: const [480],
          dose: 100,
        ),
      ],
    },
  );

Future<void> _abrir(WidgetTester t, ProfileKind kind, Widget tela) async {
  t.view.physicalSize = const Size(390, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(withStore(_loja(kind), tela));
  await t.pump();
}

void main() {
  testWidgets('Hoje: pet usa "Dei"', (t) async {
    await _abrir(t, ProfileKind.pet, const Scaffold(body: TodayScreen()));
    expect(find.text('Dei'), findsOneWidget);
    expect(find.text('Tomei'), findsNothing);
    expect(find.text('0 de 1 dose dada'), findsOneWidget);
    expect(find.byIcon(Icons.pets), findsOneWidget);
  });

  testWidgets('Hoje: pessoa continua como antes', (t) async {
    await _abrir(t, ProfileKind.person, const Scaffold(body: TodayScreen()));
    expect(find.text('Tomei'), findsOneWidget);
    expect(find.text('0 de 1 dose tomada'), findsOneWidget);
    expect(find.byIcon(Icons.pets), findsNothing);
  });

  testWidgets('cadastro de pet pergunta pelo veterinário', (t) async {
    await _abrir(t, ProfileKind.pet, const MedicineForm());
    expect(find.text('Quanto dar'), findsOneWidget);
    await t.tap(find.text('Detalhes'));
    await t.pumpAndSettle();
    expect(find.text('Veterinário que receitou'), findsOneWidget);
  });

  testWidgets('categorias de pet só aparecem para pet', (t) async {
    await _abrir(t, ProfileKind.pet, const CategoryPickerScreen(current: '', pet: true));
    expect(find.text('Vermífugo'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await _abrir(t, ProfileKind.person, const CategoryPickerScreen(current: ''));
    expect(find.text('Vermífugo'), findsNothing);
  });

  testWidgets('Família oferece adicionar pet', (t) async {
    await _abrir(t, ProfileKind.person, const FamilyScreen());
    expect(find.text('Família'), findsOneWidget);
    await t.tap(find.text('Adicionar pet'));
    await t.pumpAndSettle();
    expect(find.text('Salvar pet'), findsOneWidget);
  });

  testWidgets('dá para começar o app só com um pet', (t) async {
    await _abrir(t, ProfileKind.person, const WelcomeScreen());
    await t.tap(find.text('Pet'));
    await t.pump();
    expect(find.textContaining('veterinário'), findsOneWidget);
  });
}
