import 'models.dart';
import 'schedule.dart';

/// Uma dose de um dia anterior, pronta para mostrar.
class HistoryEntry {
  const HistoryEntry({
    required this.person,
    required this.medicine,
    required this.status,
    required this.time,
    required this.recordedAt,
    this.kind = ProfileKind.person,
  });

  final ProfileKind kind;
  final String person;
  final String medicine;
  final DoseStatus status;

  /// Horário previsto da dose, HH:MM.
  final String time;

  /// Horário em que a dose foi registrada, HH:MM.
  final String recordedAt;
}

class HistoryDay {
  const HistoryDay({required this.day, required this.entries});
  final DateTime day;
  final List<HistoryEntry> entries;
}

/// Doses registradas em dias anteriores a [today], do dia mais recente para o mais antigo.
/// As de hoje ficam na tela Hoje, então não aparecem aqui.
List<HistoryDay> historyByDay(Snapshot s, DateTime today) {
  final limit = dateOnly(today);
  final byDay = <DateTime, List<DoseRecord>>{};
  for (final r in s.records) {
    final day = dateOnly(r.scheduledAt);
    if (day.isBefore(limit)) byDay.putIfAbsent(day, () => []).add(r);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      if (historyOfDay(s, day, byDay[day]!) case final d when d.entries.isNotEmpty) d,
  ];
}

/// As doses [records] de um [day], na ordem do horário previsto. Os nomes vêm
/// de [s]; registro de remédio que não existe mais fica de fora.
HistoryDay historyOfDay(Snapshot s, DateTime day, List<DoseRecord> records) {
  final entries = <HistoryEntry>[];
  for (final r in records) {
    final medicine = s.medicine(r.medicineId);
    if (medicine == null) continue;
    final person = s.profile(medicine.profileId);
    if (person == null) continue;
    entries.add(HistoryEntry(
      person: person.name,
      kind: person.kind,
      medicine: medicine.fullName,
      status: r.status,
      time: _hhmm(r.scheduledAt),
      recordedAt: _hhmm(r.recordedAt),
    ));
  }
  return HistoryDay(day: dateOnly(day), entries: entries..sort((a, b) => a.time.compareTo(b.time)));
}

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
