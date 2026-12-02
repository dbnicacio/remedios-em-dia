import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/format.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';

final day = DateTime(2026, 12, 1); // terça-feira

ScheduleVersion version({
  DateTime? from,
  List<int> times = const [8 * 60, 20 * 60],
  RepeatKind kind = RepeatKind.daily,
  Set<int> weekdays = const {},
  int every = 1,
  DateTime? end,
  int dose = 100,
  bool paused = false,
}) => ScheduleVersion(
  medicineId: 1,
  effectiveFrom: from ?? day,
  times: times,
  kind: kind,
  weekdays: weekdays,
  everyDays: every,
  startDate: day,
  endDate: end,
  dose: dose,
  paused: paused,
);

Snapshot snapshot({
  List<ScheduleVersion>? versions,
  List<DoseRecord> records = const [],
  List<Snooze> snoozes = const [],
  int stock = 100000,
}) => Snapshot(
  profiles: const [Profile(id: 1, name: 'Ana', color: 0)],
  medicines: const [
    Medicine(id: 1, profileId: 1, name: 'Remédio A', leadDays: 5),
  ],
  versions: {
    1: versions ?? [version()],
  },
  records: records,
  snoozes: snoozes,
  stock: {1: stock},
);

DoseRecord taken(DateTime at) => DoseRecord(
  medicineId: 1,
  scheduledAt: at,
  status: DoseStatus.taken,
  dose: 100,
  recordedAt: at,
);

void main() {
  group('horários', () {
    test('cadastro no meio do dia não cria dose passada', () {
      final slots = slotsFor(
        [version(from: day.add(const Duration(hours: 10)))],
        day,
        addDays(day, 1),
      );
      expect(slots.map((s) => s.at.hour), [20]);
    });

    test('mudança a partir de amanhã mantém os horários de hoje', () {
      final slots = slotsFor(
        [
          version(),
          version(from: addDays(day, 1), times: [9 * 60]),
        ],
        day,
        addDays(day, 2),
      ).toList();
      expect(slots.map((s) => s.at.hour), [8, 20, 9]);
    });

    test('dias da semana, intervalo, término e pausa', () {
      int count(ScheduleVersion v) =>
          slotsFor([v], day, addDays(day, 7)).length;
      const one = [480];
      expect(
        count(version(times: one, kind: RepeatKind.weekdays, weekdays: {1, 3})),
        2,
      );
      expect(
        count(version(times: one, kind: RepeatKind.interval, every: 3)),
        3,
      );
      expect(count(version(times: one, end: addDays(day, 1))), 2);
      expect(count(version(paused: true)), 0);
    });

    test('registro continua visível depois que o horário muda', () {
      final groups = groupsForDay(
        snapshot(
          versions: [
            version(times: [600]),
          ],
          records: [taken(DateTime(2026, 12, 1, 8))],
        ),
        day,
      );
      expect(groups.map((g) => g.at.hour), [8, 10]);
      expect(groups.first.pending, isEmpty);
    });
  });

  group('estoque', () {
    test('30 comprimidos, 2 por dia: duram 15 dias e avisam 5 antes', () {
      final f = forecast([version()], {}, 3000, 5, day);
      expect(f.runsOutAt, DateTime(2026, 12, 16, 8));
      expect(f.remindOn, DateTime(2026, 12, 11));
      expect(f.daysLeft, 15);
      expect(f.shouldBuy, isFalse);
    });

    test('dose já registrada não é descontada de novo', () {
      final f = forecast(
        [version()],
        {slotKey(DateTime(2026, 12, 1, 8))},
        100,
        5,
        DateTime(2026, 12, 1, 9),
      );
      expect(f.runsOutAt, DateTime(2026, 12, 2, 8));
    });

    test('meia dose e sobra menor que uma dose', () {
      final f = forecast(
        [
          version(times: [480], dose: 150),
        ],
        {},
        400,
        1,
        day,
      );
      expect(f.runsOutAt, DateTime(2026, 12, 3, 8));
    });

    test('tratamento coberto pelo estoque não pede compra', () {
      final f = forecast([version(end: addDays(day, 4))], {}, 1000, 5, day);
      expect(f.runsOutAt, isNull);
      expect(f.shouldBuy, isFalse);
    });

    test('saldo negativo aparece como zero', () {
      expect(forecast([version()], {}, -300, 5, day).balance, 0);
    });
  });

  group('alarmes', () {
    final now = DateTime(2026, 12, 1, 7);
    List<PlannedAlarm> forSlot(List<PlannedAlarm> all, DateTime slot) =>
        all.where((a) => a.key.startsWith('d|1|${slotKey(slot)}|')).toList();

    test('toca, repete duas vezes e termina com aviso silencioso', () {
      final slot = DateTime(2026, 12, 1, 8);
      final alarms = forSlot(planAlarms(snapshot(), now), slot);
      expect(alarms.map((a) => a.at.minute), [0, 10, 20, 30]);
      expect(alarms.last.kind, AlarmKind.missed);
      expect(jsonDecode(alarms.first.payload)['m'], [1]);
    });

    test('dose registrada não toca', () {
      final slot = DateTime(2026, 12, 1, 8);
      final plan = planAlarms(snapshot(records: [taken(slot)]), now);
      expect(forSlot(plan, slot), isEmpty);
    });

    test('adiar recomeça a sequência no novo horário', () {
      final slot = DateTime(2026, 12, 1, 8);
      final alarms = forSlot(
        planAlarms(
          snapshot(snoozes: [Snooze(1, slot, DateTime(2026, 12, 1, 8, 15))]),
          DateTime(2026, 12, 1, 8, 5),
        ),
        slot,
      );
      expect(alarms.map((a) => a.at.minute), [15, 25, 35, 45]);
    });

    test('dois remédios da mesma pessoa tocam em um só alarme', () {
      final base = snapshot();
      final plan = planAlarms(
        Snapshot(
          profiles: base.profiles,
          medicines: [
            ...base.medicines,
            const Medicine(id: 2, profileId: 1, name: 'Remédio B'),
          ],
          versions: {1: base.versions[1]!, 2: base.versions[1]!},
          stock: const {1: 100000, 2: 100000},
        ),
        now,
      );
      final first = forSlot(plan, DateTime(2026, 12, 1, 8)).first;
      expect(first.body.split('\n'), hasLength(2));
      expect(jsonDecode(first.payload)['m'], [1, 2]);
    });

    test('lembrete de compra repete às 9h até a compra', () {
      final buys = planAlarms(
        snapshot(stock: 400),
        now,
      ).where((a) => a.kind == AlarmKind.buy).toList();
      expect(buys, hasLength(buyDays));
      expect(buys.first.at, DateTime(2026, 12, 1, 9));
      expect(
        planAlarms(snapshot(), now).where((a) => a.kind == AlarmKind.buy),
        isEmpty,
      );
    });

    test('rotina cheia fica abaixo do limite e avisa antes de acabar', () {
      final plan = planAlarms(
        snapshot(
          versions: [
            version(times: [for (var h = 0; h < 24; h++) h * 60]),
          ],
        ),
        now,
      );
      expect(plan.length, lessThan(450));
      expect(plan.map((a) => a.key).toSet(), hasLength(plan.length));
      final lastRing = plan.lastWhere((a) => a.kind == AlarmKind.ring);
      final reopen = plan.singleWhere((a) => a.kind == AlarmKind.reopen);
      expect(reopen.at.isBefore(lastRing.at), isTrue);
    });
  });

  test('quantidades em português', () {
    expect(parseCenti('0,5'), 50);
    expect(parseCenti('2.25'), 225);
    expect(parseCenti('-1'), isNull);
    expect(parseCenti('abc'), isNull);
    expect(formatDose(50, DoseUnit.tablet), '½ comprimido');
    expect(formatDose(150, DoseUnit.tablet), '1½ comprimido');
    expect(formatDose(3000, DoseUnit.drop), '30 gotas');
    expect(formatDose(250, DoseUnit.ml), '2,5 ml');
  });
}
