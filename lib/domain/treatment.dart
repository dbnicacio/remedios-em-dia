import 'models.dart';
import 'schedule.dart';
import 'text.dart';

/// Um tratamento acabou quando foi encerrado à mão ou quando a data final já passou.
/// Tratamentos encerrados saem de Hoje, dos alarmes e de Compras.
bool isEnded(Medicine m, List<ScheduleVersion> versions, DateTime today) {
  if (m.archived) return true;
  if (versions.isEmpty) return false;
  final end = versions.last.endDate;
  return end != null && end.isBefore(dateOnly(today));
}

/// Remédios que precisam de compra agora. Encerrados não entram: não há o que comprar.
/// A barra de navegação e a tela de Compras usam esta mesma regra.
List<Medicine> medicinesNeedingPurchase(Snapshot s, DateTime today) => [
  for (final m in s.medicines)
    if (m.trackStock &&
        !isEnded(m, s.versions[m.id] ?? const [], today) &&
        forecastFor(s, m, today).shouldBuy)
      m,
];

/// Remédios encerrados ([ended] = true) ou em uso ([ended] = false), com o
/// resumo para busca e filtros. Quem não tem pessoa ou horário não entra.
List<TreatmentEntry> treatmentEntries(Snapshot s, DateTime today, {required bool ended}) {
  final result = <TreatmentEntry>[];
  for (final m in s.medicines) {
    final profile = s.profile(m.profileId);
    final versions = s.versions[m.id] ?? const <ScheduleVersion>[];
    if (profile == null || versions.isEmpty) continue;
    if (isEnded(m, versions, today) != ended) continue;
    final buySoon =
        !ended && m.trackStock && forecastFor(s, m, today).shouldBuy;
    result.add(TreatmentEntry(
      medicine: m,
      profile: profile,
      version: versions.last,
      buySoon: buySoon,
      today: today,
    ));
  }
  return result;
}

enum TreatmentSituation { inUse, paused, endingSoon, buySoon }

/// Um remédio com o que a busca e os filtros precisam saber sobre ele.
class TreatmentEntry {
  const TreatmentEntry({
    required this.medicine,
    required this.profile,
    required this.version,
    required this.buySoon,
    required this.today,
  });

  final Medicine medicine;
  final Profile profile;

  /// Horário mais recente, que é o que vale hoje.
  final ScheduleVersion version;

  /// Verdadeiro quando o estoque manda comprar (ver [forecastFor]).
  final bool buySoon;
  final DateTime today;

  bool get ended => isEnded(medicine, [version], today);

  TreatmentSituation get situation {
    if (version.paused) return TreatmentSituation.paused;
    if (buySoon) return TreatmentSituation.buySoon;
    final end = version.endDate;
    if (end != null) {
      final days = daysBetween(dateOnly(today), end);
      if (days >= 0 && days <= 7) return TreatmentSituation.endingSoon;
    }
    return TreatmentSituation.inUse;
  }
}

/// Busca por nome, concentração, categoria, médico e finalidade. Ignora
/// maiúsculas e acentos, então "antibiotico" acha "Antibiótico".
bool matchesQuery(TreatmentEntry e, String query) {
  final q = foldText(query);
  if (q.isEmpty) return true;
  final m = e.medicine;
  return [m.name, m.strength, m.category, m.doctor, m.purpose].any(
    (field) => foldText(field).contains(q),
  );
}

enum TreatmentPeriod { any, last3Months, last12Months, thisYear }

/// Um tratamento está no período se esteve em uso em algum dia dele.
bool inPeriod(TreatmentEntry e, TreatmentPeriod period, DateTime today) {
  if (period == TreatmentPeriod.any) return true;
  final t = dateOnly(today);
  final (DateTime from, DateTime to) = switch (period) {
    TreatmentPeriod.last3Months => (DateTime(t.year, t.month - 3, t.day), t),
    TreatmentPeriod.last12Months => (DateTime(t.year - 1, t.month, t.day), t),
    TreatmentPeriod.thisYear => (DateTime(t.year), DateTime(t.year, 12, 31)),
    TreatmentPeriod.any => (t, t),
  };
  final start = e.version.startDate;
  final end = e.version.endDate ?? DateTime(9999);
  return !start.isAfter(to) && !end.isBefore(from);
}
