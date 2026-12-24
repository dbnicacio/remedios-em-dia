// Busca no histórico por data: o que foi tomado no dia marcado, e a que horas,
// inclusive fora da janela de dias que o app mantém carregada.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/ui/history_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_store.dart';

class _Loja extends FakeStore {
  final pedidos = <DateTime>[];

  @override
  Future<List<DoseRecord>> recordsOn(DateTime day) async {
    pedidos.add(day);
    if (day != DateTime(2026, 12, 2)) return const [];
    return [
      DoseRecord(medicineId: 1, scheduledAt: DateTime(2026, 12, 2, 8), status: DoseStatus.taken, dose: 100, recordedAt: DateTime(2026, 12, 2, 8, 5)),
    ];
  }
}

_Loja _loja() => _Loja()
  ..data = const Snapshot(
    profiles: [Profile(id: 1, name: 'Ana', color: 0)],
    medicines: [Medicine(id: 1, profileId: 1, name: 'Losartana', strength: '50 mg')],
  );

Future<void> _escolher(WidgetTester t, String dia) async {
  await t.tap(find.byTooltip('Buscar por data'));
  await t.pumpAndSettle();
  await t.tap(find.text(dia));
  await t.tap(find.text('OK'));
  await t.pumpAndSettle();
}

void main() {
  sqfliteFfiInit();

  test('o repositório devolve as doses de um dia antigo, só desse dia', () async {
    final repo = await Repository.open(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    final pessoa = await repo.addProfile('Ana', 0);
    final remedio = await repo.addMedicine(
      Medicine(profileId: pessoa, name: 'Losartana'),
      ScheduleVersion(effectiveFrom: DateTime(2026), startDate: DateTime(2026), times: const [0, 1439], dose: 100),
    );
    for (final slot in [DateTime(2026, 3, 9, 23, 59), DateTime(2026, 3, 10), DateTime(2026, 3, 10, 23, 59), DateTime(2026, 3, 11)]) {
      await repo.record(pessoa, slot, [remedio], DoseStatus.taken, now: slot);
    }

    final doDia = await repo.recordsOn(DateTime(2026, 3, 10, 15));

    expect([for (final r in doDia) r.scheduledAt]..sort(), [DateTime(2026, 3, 10), DateTime(2026, 3, 10, 23, 59)]);
    // A carga normal continua limitada aos últimos dias.
    expect((await repo.load(now: DateTime(2026, 12, 3))).records, isEmpty);
  });

  testWidgets('escolher um dia mostra o remédio e os horários', (t) async {
    final loja = _loja();
    await t.pumpWidget(withStore(loja, const HistoryScreen()));

    await _escolher(t, '2');

    expect(loja.pedidos, [DateTime(2026, 12, 2)]);
    expect(find.text('quarta, 2 de dezembro'), findsOneWidget);
    expect(find.text('Losartana 50 mg'), findsOneWidget);
    expect(find.text('Ana, previsto para 08:00'), findsOneWidget);
    expect(find.text('Tomado às 08:05'), findsOneWidget);
  });

  testWidgets('dia sem registro avisa, e dá para voltar a todos os dias', (t) async {
    await t.pumpWidget(withStore(_loja(), const HistoryScreen()));

    await _escolher(t, '1');
    expect(find.text('Nenhuma dose registrada'), findsOneWidget);

    await t.tap(find.text('Ver todos os dias'));
    await t.pumpAndSettle();
    expect(find.text('Nenhuma dose anterior'), findsOneWidget);
  });

  testWidgets('a lista avisa que cobre só os últimos dias, mesmo vazia', (t) async {
    await t.pumpWidget(withStore(_loja(), const HistoryScreen()));
    expect(find.textContaining('A lista mostra os últimos 30 dias'), findsOneWidget);

    await _escolher(t, '2');
    expect(find.textContaining('A lista mostra'), findsNothing);
  });

  testWidgets('voltar do Android com um dia escolhido volta à lista', (t) async {
    await t.pumpWidget(withStore(_loja(), Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const HistoryScreen())),
        child: const Text('abrir'),
      ),
    )));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await _escolher(t, '2');

    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Histórico'), findsOneWidget);
    expect(find.text('Ver todos os dias'), findsNothing);

    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('data digitada errada diz o que fazer', (t) async {
    await t.pumpWidget(withStore(_loja(), const HistoryScreen()));
    await t.tap(find.byTooltip('Buscar por data'));
    await t.pumpAndSettle();
    expect(find.text('Qual dia?'), findsOneWidget);
    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();

    // O calendário do teste está em inglês: mês/dia/ano.
    await t.enterText(find.byType(TextField), '12/30/2026');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('Escolha de 2020 até hoje.'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'abc');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('Use dia/mês/ano.'), findsOneWidget);
  });
}
