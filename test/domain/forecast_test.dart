// TDD: a previsão de estoque é uma única função do domínio (forecastFor).
// Os cenários vieram do protótipo, já validados contra a conta feita à mão.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';

final _hoje = DateTime(2026, 12, 1, 14, 0);

Snapshot _snap({
  required int stock,
  required int dose,
  required List<int> minutes,
  required DateTime inicio,
  DateTime? fim,
  List<DoseRecord> records = const [],
  int lead = 5,
}) {
  final m = Medicine(id: 1, profileId: 1, name: 'Remédio', leadDays: lead);
  return Snapshot(
    profiles: const [Profile(id: 1, name: 'Ana', color: 0)],
    medicines: [m],
    versions: {
      1: [
        ScheduleVersion(
          medicineId: 1,
          effectiveFrom: inicio,
          times: minutes,
          startDate: inicio,
          endDate: fim,
          dose: dose,
        ),
      ],
    },
    stock: {1: stock},
    records: records,
  );
}

StockForecast _run(Snapshot s, {DateTime? now}) => forecastFor(s, s.medicines.single, now ?? _hoje);

void main() {
  group('previsão de estoque', () {
    test('doses de hoje pendentes contam, mesmo com o horário já passado', () {
      // 19 unidades, 08:00 e 20:00 todo dia. Dose nº 19 = 08:00 de 10/12.
      final f = _run(_snap(
        stock: 1900,
        dose: 100,
        minutes: const [480, 1200],
        inicio: DateTime(2026, 3, 10),
      ));
      expect(f.lastCoveredAt, DateTime(2026, 12, 10, 8, 0));
      expect(f.runsOutAt, DateTime(2026, 12, 10, 20, 0));
      expect(f.remindOn, DateTime(2026, 12, 5));
    });

    test('tratamento com fim: informa quanto falta para terminar', () {
      // 7 doses de 1 unidade e 1 unidade em estoque: faltam 6 = 600 centésimos.
      final f = _run(_snap(
        stock: 100,
        dose: 100,
        minutes: const [480],
        inicio: DateTime(2026, 12, 1),
        fim: DateTime(2026, 12, 7),
      ));
      expect(f.missingToFinish, 600);
    });

    test('estoque cobre todo o tratamento: sem aviso de compra', () {
      final f = _run(_snap(
        stock: 5000,
        dose: 100,
        minutes: const [480],
        inicio: DateTime(2026, 12, 1),
        fim: DateTime(2026, 12, 7),
      ));
      expect(f.runsOutAt, isNull);
      expect(f.missingToFinish, 0);
      expect(f.shouldBuy, isFalse);
    });

    test('frações exatas: 0,3 em doses de 0,1 cobre 3 doses', () {
      final f = _run(
        _snap(stock: 30, dose: 10, minutes: const [480], inicio: DateTime(2026, 12, 1)),
        now: DateTime(2026, 12, 1, 7, 0),
      );
      expect(f.runsOutAt, DateTime(2026, 12, 4, 8, 0));
    });

    test('a previsão vai além de 400 dias (antes travava e dizia "mais de um ano")', () {
      // 1 unidade por dia em 2 anos e 5 meses de tratamento, com estoque para 800 dias.
      final f = _run(_snap(
        stock: 80000,
        dose: 100,
        minutes: const [480],
        inicio: DateTime(2026, 12, 1),
      ));
      expect(f.runsOutAt, isNotNull);
      expect(f.runsOutAt!.difference(_hoje).inDays, closeTo(800, 2));
    });

    test('dose já registrada não é descontada de novo', () {
      final f = _run(
        _snap(
          stock: 1000,
          dose: 100,
          minutes: const [480],
          inicio: DateTime(2026, 12, 1),
          records: [
            DoseRecord(
              medicineId: 1,
              scheduledAt: DateTime(2026, 12, 1, 8, 0),
              status: DoseStatus.taken,
              dose: 100,
              recordedAt: DateTime(2026, 12, 1, 8, 1),
            ),
          ],
        ),
        now: DateTime(2026, 12, 1, 9, 0),
      );
      // 10 unidades restantes para as doses a partir de 2/12, às 08:00.
      expect(f.lastCoveredAt, DateTime(2026, 12, 11, 8, 0));
    });
  });
}
