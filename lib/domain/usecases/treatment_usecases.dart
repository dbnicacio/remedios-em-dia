import '../models.dart';
import '../ports.dart';
import '../schedule.dart';

/// Rascunho de um tratamento novo, copiado de um encerrado.
class ReuseTemplate {
  const ReuseTemplate({
    required this.medicine,
    required this.version,
    required this.initialStock,
    required this.sourceName,
  });

  final Medicine medicine;
  final ScheduleVersion version;

  /// Nome do tratamento de origem, para mostrar "Copiado de…" na tela.
  final String sourceName;

  /// Sempre zero: o estoque é o que a pessoa tem agora, não o do tratamento antigo.
  final Centi initialStock;
}

/// Copia um tratamento encerrado. Não copia a receita, porque a receita antiga
/// pode não valer mais, e começa hoje mantendo a duração que o tratamento teve.
ReuseTemplate reuseTemplate(Medicine original, ScheduleVersion last, DateTime today) {
  final t = dateOnly(today);
  final end = last.endDate;
  final duration = end == null ? null : daysBetween(last.startDate, end);
  return ReuseTemplate(
    medicine: original.copyWith(id: 0, archived: false),
    version: ScheduleVersion(
      effectiveFrom: t,
      times: last.times,
      kind: last.kind,
      weekdays: last.weekdays,
      everyDays: last.everyDays,
      startDate: t,
      endDate: duration == null ? null : addDays(t, duration),
      dose: last.dose,
    ),
    initialStock: 0,
    sourceName: original.fullName,
  );
}

/// Encerra um tratamento à mão, ou volta a ativá-lo. Nada é apagado.
class ArchiveTreatment {
  const ArchiveTreatment({required this.repository});

  final AppRepository repository;

  Future<void> call(int medicineId, {required bool archived}) =>
      repository.setArchived(medicineId, archived);
}
