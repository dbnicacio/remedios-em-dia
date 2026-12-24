// A troca de celular precisa levar a repetição, a pausa e a cor. Sem isso, um
// remédio de 90 em 90 dias chega no celular novo tocando todo dia.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/backup.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';

final _agora = DateTime(2026, 12, 1, 14, 0);

Snapshot _snap({
  RepeatKind kind = RepeatKind.daily,
  Set<int> weekdays = const {},
  int everyDays = 1,
  bool paused = false,
}) => Snapshot(
  profiles: const [Profile(id: 1, name: 'Ana', color: 3)],
  medicines: const [Medicine(id: 1, profileId: 1, name: 'Vermífugo')],
  versions: {
    1: [
      ScheduleVersion(
        medicineId: 1,
        effectiveFrom: DateTime(2026, 11, 1),
        startDate: DateTime(2026, 11, 1),
        times: const [480],
        dose: 100,
        kind: kind,
        weekdays: weekdays,
        everyDays: everyDays,
        paused: paused,
      ),
    ],
  },
);

Future<BackupContent> _idaEVolta(Snapshot s) async =>
    decodeBackup(await encodeBackup(s, _agora));

/// O arquivo exportado, com os campos do remédio trocados.
Future<String> _alterado(Map<String, Object?> campos) async {
  final root =
      jsonDecode(await encodeBackup(_snap(), _agora)) as Map<String, dynamic>;
  final med =
      ((root['data'] as Map)['meds'] as List).single as Map<String, dynamic>;
  med.addAll(campos);
  return jsonEncode(root);
}

void main() {
  test('intervalo de dias continua igual', () async {
    final r = await _idaEVolta(_snap(kind: RepeatKind.interval, everyDays: 90));
    final v = r.snapshot.versions[1]!.single;
    expect(v.kind, RepeatKind.interval);
    expect(v.everyDays, 90);
    expect(v.startDate, DateTime(2026, 11, 1));
  });

  test('dias da semana continuam iguais', () async {
    final r = await _idaEVolta(
      _snap(kind: RepeatKind.weekdays, weekdays: const {1, 4}),
    );
    final v = r.snapshot.versions[1]!.single;
    expect(v.kind, RepeatKind.weekdays);
    expect(v.weekdays, {1, 4});
  });

  test('remédio pausado continua pausado', () async {
    final r = await _idaEVolta(_snap(paused: true));
    expect(r.snapshot.versions[1]!.single.paused, isTrue);
  });

  test('cor do perfil continua a mesma', () async {
    final r = await _idaEVolta(_snap());
    expect(r.snapshot.profiles.single.color, 3);
  });

  test('repetição inválida é recusada', () async {
    for (final campos in <Map<String, Object?>>[
      {'kind': 'mensal'},
      {'kind': 'interval', 'every': 0},
      {'kind': 'weekdays', 'weekdays': <int>[]},
      {'kind': 'weekdays', 'weekdays': [8]},
    ]) {
      await expectLater(
        decodeBackup(await _alterado(campos)),
        throwsA(isA<BackupFailure>()),
        reason: '$campos',
      );
    }
  });
}
