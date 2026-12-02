// TDD: o histórico agrupa as doses dos dias anteriores, do mais recente para o mais antigo.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/history.dart';
import 'package:remedios_em_dia/domain/models.dart';

const _ana = Profile(id: 1, name: 'Ana', color: 0);
const _remedio = Medicine(id: 10, profileId: 1, name: 'Remédio A', strength: '50 mg');

DoseRecord _dose(DateTime scheduled, DoseStatus status, {int medicineId = 10, DateTime? at}) =>
    DoseRecord(
      medicineId: medicineId,
      scheduledAt: scheduled,
      status: status,
      dose: 100,
      recordedAt: at ?? scheduled.add(const Duration(minutes: 3)),
    );

void main() {
  final hoje = DateTime(2026, 12, 2, 10, 0);

  test('não mostra as doses de hoje, que já estão na tela Hoje', () {
    final s = Snapshot(
      profiles: const [_ana],
      medicines: const [_remedio],
      records: [_dose(DateTime(2026, 12, 2, 8, 0), DoseStatus.taken)],
    );
    expect(historyByDay(s, hoje), isEmpty);
  });

  test('agrupa por dia, do mais recente para o mais antigo', () {
    final s = Snapshot(
      profiles: const [_ana],
      medicines: const [_remedio],
      records: [
        _dose(DateTime(2026, 11, 30, 20, 0), DoseStatus.skipped),
        _dose(DateTime(2026, 12, 1, 8, 0), DoseStatus.taken),
        _dose(DateTime(2026, 12, 1, 20, 0), DoseStatus.taken),
      ],
    );
    final days = historyByDay(s, hoje);
    expect(days.map((d) => d.day), [DateTime(2026, 12, 1), DateTime(2026, 11, 30)]);
    expect(days.first.entries.map((e) => e.time), ['08:00', '20:00']);
  });

  test('cada registro traz pessoa, remédio, dose, situação e horário do registro', () {
    final s = Snapshot(
      profiles: const [_ana],
      medicines: const [_remedio],
      records: [
        _dose(
          DateTime(2026, 12, 1, 8, 0),
          DoseStatus.taken,
          at: DateTime(2026, 12, 1, 8, 5),
        ),
      ],
    );
    final e = historyByDay(s, hoje).single.entries.single;
    expect(e.person, 'Ana');
    expect(e.medicine, 'Remédio A 50 mg');
    expect(e.status, DoseStatus.taken);
    expect(e.time, '08:00');
    expect(e.recordedAt, '08:05');
  });

  test('registro de remédio que não existe mais é ignorado', () {
    final s = Snapshot(
      profiles: const [_ana],
      medicines: const [_remedio],
      records: [_dose(DateTime(2026, 12, 1, 8, 0), DoseStatus.taken, medicineId: 999)],
    );
    expect(historyByDay(s, hoje), isEmpty);
  });
}
