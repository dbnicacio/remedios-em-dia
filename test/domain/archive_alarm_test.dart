// TDD: um tratamento encerrado à mão não gera alarme nem aviso de compra.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';

void main() {
  final agora = DateTime(2026, 12, 2, 7);
  const ana = Profile(id: 1, name: 'Ana', color: 0);

  Snapshot snap({required bool archived}) => Snapshot(
    profiles: const [ana],
    medicines: [
      Medicine(id: 1, profileId: 1, name: 'Remédio A', archived: archived, packSize: 3000),
    ],
    versions: {
      1: [
        ScheduleVersion(
          effectiveFrom: DateTime(2026, 11, 1),
          times: const [480],
          startDate: DateTime(2026, 11, 1),
          dose: 100,
        ),
      ],
    },
    stock: const {1: 500},
  );

  test('ativo gera alarmes de dose', () {
    expect(planAlarms(snap(archived: false), agora).where((a) => a.kind == AlarmKind.ring), isNotEmpty);
  });

  test('encerrado à mão não gera nenhum alarme', () {
    expect(planAlarms(snap(archived: true), agora), isEmpty);
  });

  test('encerrado à mão não aparece em Hoje', () {
    expect(groupsForDay(snap(archived: true), agora), isEmpty);
  });
}
