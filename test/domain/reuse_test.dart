// TDD: "Usar de novo" copia o remédio encerrado, sem receita e começando hoje.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/usecases/treatment_usecases.dart';

void main() {
  final hoje = DateTime(2026, 12, 2);

  final original = Medicine(
    id: 5,
    profileId: 1,
    name: 'Remédio B',
    strength: '500 mg',
    unit: DoseUnit.capsule,
    doctor: 'Dr. Paulo',
    purpose: 'Infecção de garganta',
    category: 'Antibiótico',
    packSize: 2100,
    leadDays: 4,
    archived: true,
  );

  test('copia os dados do remédio e a dose, mas não o id nem o encerramento', () {
    final v = ScheduleVersion(
      effectiveFrom: DateTime(2025, 9, 2),
      times: const [480, 960],
      startDate: DateTime(2025, 9, 2),
      endDate: DateTime(2025, 9, 9),
      dose: 100,
    );
    final t = reuseTemplate(original, v, hoje);
    expect(t.medicine.id, 0);
    expect(t.medicine.archived, isFalse);
    expect(t.medicine.name, 'Remédio B');
    expect(t.medicine.category, 'Antibiótico');
    expect(t.medicine.doctor, 'Dr. Paulo');
    expect(t.medicine.packSize, 2100);
    expect(t.medicine.leadDays, 4);
  });

  test('começa hoje e mantém a duração do tratamento anterior', () {
    final v = ScheduleVersion(
      effectiveFrom: DateTime(2025, 9, 2),
      times: const [480, 960],
      startDate: DateTime(2025, 9, 2),
      endDate: DateTime(2025, 9, 9),
      dose: 100,
    );
    final t = reuseTemplate(original, v, hoje);
    expect(t.version.startDate, hoje);
    expect(t.version.endDate, DateTime(2026, 12, 9));
    expect(t.version.times, const [480, 960]);
  });

  test('tratamento de uso contínuo continua sem data final', () {
    final v = ScheduleVersion(
      effectiveFrom: DateTime(2025, 9, 2),
      times: const [480],
      startDate: DateTime(2025, 9, 2),
      dose: 100,
    );
    expect(reuseTemplate(original, v, hoje).version.endDate, isNull);
  });

  test('o estoque começa vazio: a pessoa informa o que tem', () {
    final v = ScheduleVersion(effectiveFrom: DateTime(2025, 9, 2), times: const [480], startDate: DateTime(2025, 9, 2), dose: 100);
    expect(reuseTemplate(original, v, hoje).initialStock, 0);
  });
}
