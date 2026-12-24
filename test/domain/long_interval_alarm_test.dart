// Intervalos longos: a próxima dose precisa de alarme mesmo além dos 30 dias
// que o app agenda de uma vez.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';

final _agora = DateTime(2026, 12, 1, 14, 0);
final _inicio = DateTime(2026, 11, 30);

ScheduleVersion _versao(
  int id,
  int everyDays, {
  DateTime? fim,
  bool paused = false,
}) => ScheduleVersion(
  medicineId: id,
  effectiveFrom: _inicio,
  startDate: _inicio,
  endDate: fim,
  times: const [480],
  kind: RepeatKind.interval,
  everyDays: everyDays,
  dose: 100,
  paused: paused,
);

Snapshot _snap(List<ScheduleVersion> versions) => Snapshot(
  profiles: const [Profile(id: 1, name: 'Ana', color: 0)],
  medicines: [
    for (final v in versions)
      Medicine(
        id: v.medicineId,
        profileId: 1,
        name: 'Remédio ${v.medicineId}',
        trackStock: false,
      ),
  ],
  versions: {
    for (final v in versions) v.medicineId: [v],
  },
);

/// Primeiro toque de cada dose agendada.
List<DateTime> _toques(Snapshot s) => [
  for (final a in planAlarms(s, _agora))
    if (a.key.startsWith('d|') && a.key.endsWith('|0')) a.at,
];

void main() {
  // 90 dias depois de 30/11/2026.
  final proxima = DateTime(2027, 2, 28, 8, 0);

  test('só um remédio trimestral: a próxima dose já fica agendada', () {
    expect(_toques(_snap([_versao(1, 90)])), [proxima]);
  });

  test('junto com um diário, o trimestral também fica agendado', () {
    final toques = _toques(_snap([_versao(1, 1), _versao(2, 90)]));
    expect(toques, contains(proxima));
  });

  test('a dose distante já vai com as repetições', () {
    final alarmes = planAlarms(_snap([_versao(1, 90)]), _agora);
    expect(alarmes.where((a) => a.key.startsWith('d|')), hasLength(doseStages));
  });

  test('dose anual também é agendada', () {
    expect(_toques(_snap([_versao(1, 365)])), [DateTime(2027, 11, 30, 8, 0)]);
  });

  test('tratamento que termina antes da próxima dose não agenda nada', () {
    final s = _snap([_versao(1, 90, fim: DateTime(2027, 1, 31))]);
    expect(_toques(s), isEmpty);
  });

  test('remédio pausado não agenda nada', () {
    expect(_toques(_snap([_versao(1, 90, paused: true)])), isEmpty);
  });
}
