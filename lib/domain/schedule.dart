import 'dart:convert';

import 'format.dart';
import 'models.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Soma dias pelo calendário, sem depender de dias terem 24 horas.
DateTime addDays(DateTime d, int n) =>
    DateTime(d.year, d.month, d.day + n, d.hour, d.minute);

int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime floorMinute(DateTime d) =>
    DateTime(d.year, d.month, d.day, d.hour, d.minute);

/// Identidade de um horário pelo relógio local. Continua igual se o celular
/// mudar de fuso.
String slotKey(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}'
      'T${two(d.hour)}:${two(d.minute)}';
}

typedef Slot = ({DateTime at, Centi dose});

bool _matchesDay(ScheduleVersion v, DateTime day) {
  if (day.isBefore(v.startDate)) return false;
  if (v.endDate != null && day.isAfter(v.endDate!)) return false;
  return switch (v.kind) {
    RepeatKind.daily => true,
    RepeatKind.weekdays => v.weekdays.contains(day.weekday),
    RepeatKind.interval =>
      daysBetween(v.startDate, day) % (v.everyDays < 1 ? 1 : v.everyDays) == 0,
  };
}

/// Doses previstas em [from, to), respeitando a vigência de cada versão.
Iterable<Slot> slotsFor(
  List<ScheduleVersion> versions,
  DateTime from,
  DateTime to,
) sync* {
  for (var i = 0; i < versions.length; i++) {
    final v = versions[i];
    if (v.paused) continue;
    final start = v.effectiveFrom.isAfter(from) ? v.effectiveFrom : from;
    var end = to;
    if (i + 1 < versions.length && versions[i + 1].effectiveFrom.isBefore(to)) {
      end = versions[i + 1].effectiveFrom;
    }
    for (var day = dateOnly(start); day.isBefore(end); day = addDays(day, 1)) {
      if (v.endDate != null && day.isAfter(v.endDate!)) break;
      if (!_matchesDay(v, day)) continue;
      for (final minutes in v.times) {
        final at = DateTime(day.year, day.month, day.day, 0, minutes);
        if (!at.isBefore(start) && at.isBefore(end)) {
          yield (at: at, dose: v.dose);
        }
      }
    }
  }
}

ScheduleVersion? versionAt(List<ScheduleVersion> versions, DateTime at) {
  ScheduleVersion? found;
  for (final v in versions) {
    if (!v.effectiveFrom.isAfter(at)) found = v;
  }
  return found ?? (versions.isEmpty ? null : versions.first);
}

/// Agrupa doses por horário e pessoa. Registros sem horário correspondente
/// (por exemplo, depois de uma edição) continuam aparecendo.
List<DoseGroup> groupsBetween(Snapshot s, DateTime from, DateTime to) {
  final records = <(int, String), DoseRecord>{
    for (final r in s.records) (r.medicineId, slotKey(r.scheduledAt)): r,
  };
  final groups = <(String, int), List<DoseEntry>>{};
  // Encerrados à mão não entram em Hoje nem nos alarmes.
  for (final m in s.medicines.where((m) => !m.archived)) {
    final seen = <String>{};
    void add(DateTime at, Centi dose) {
      final key = slotKey(at);
      if (!seen.add(key)) return;
      final record = records[(m.id, key)];
      groups
          .putIfAbsent((key, m.profileId), () => [])
          .add(
            DoseEntry(
              medicine: m,
              at: at,
              dose: record?.dose ?? dose,
              record: record,
            ),
          );
    }

    for (final slot in slotsFor(s.versions[m.id] ?? const [], from, to)) {
      add(slot.at, slot.dose);
    }
    for (final r in s.records) {
      if (r.medicineId == m.id &&
          !r.scheduledAt.isBefore(from) &&
          r.scheduledAt.isBefore(to)) {
        add(r.scheduledAt, r.dose);
      }
    }
  }
  final result = <DoseGroup>[
    for (final e in groups.entries)
      if (s.profile(e.key.$2) case final profile?)
        DoseGroup(profile, e.value.first.at, e.value),
  ];
  result.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.profile.name.compareTo(b.profile.name);
  });
  return result;
}

List<DoseGroup> groupsForDay(Snapshot s, DateTime day) =>
    groupsBetween(s, dateOnly(day), addDays(dateOnly(day), 1));

/// Previsão de um remédio: até quando o estoque cobre e quando comprar.
class StockForecast {
  const StockForecast({
    required this.balance,
    required this.today,
    this.lastCoveredAt,
    this.runsOutAt,
    this.remindOn,
    this.missingToFinish,
  });

  /// Saldo para exibição, nunca negativo.
  final Centi balance;
  final DateTime today;

  /// Última dose que o estoque cobre. Nulo se nenhuma for coberta.
  final DateTime? lastCoveredAt;

  /// Primeira dose que o estoque não cobre. Nulo se cobre todo o horizonte.
  final DateTime? runsOutAt;

  /// Dia em que o aviso de compra começa.
  final DateTime? remindOn;

  /// Unidades que faltam para terminar o tratamento. Nulo se o uso é contínuo.
  final Centi? missingToFinish;

  bool get covers => runsOutAt == null;
  bool get shouldBuy => remindOn != null && !remindOn!.isAfter(today);
  int? get daysLeft => runsOutAt == null ? null : daysBetween(today, runsOutAt!);
}

/// Horizonte para tratamentos de uso contínuo: 100 anos. Evita laço infinito
/// sem afirmar que o estoque dura menos do que dura de fato.
const _forecastHorizonDays = 36500;

/// Último dia do tratamento, se houver. Usa a versão de horários mais recente.
DateTime? _treatmentEnd(List<ScheduleVersion> versions) =>
    versions.isEmpty ? null : versions.last.endDate;

/// Simula dose a dose as doses ainda não registradas, a partir de hoje.
/// Uma dose de hoje já passada, ainda sem registro, continua contando.
StockForecast forecast(
  List<ScheduleVersion> versions,
  Set<String> resolved,
  Centi stock,
  int leadDays,
  DateTime now,
) {
  final today = dateOnly(now);
  final balance = stock < 0 ? 0 : stock;
  final end = _treatmentEnd(versions);
  final horizon = end ?? addDays(today, _forecastHorizonDays);
  var left = balance;
  DateTime? lastCovered;
  DateTime? out;
  var uncovered = 0;
  for (final slot in slotsFor(versions, today, addDays(horizon, 1))) {
    if (resolved.contains(slotKey(slot.at))) continue;
    uncovered += slot.dose;
    if (out == null) {
      if (left < slot.dose) {
        out = slot.at;
      } else {
        left -= slot.dose;
        lastCovered = slot.at;
      }
    }
    // Sem fim, a primeira falta já responde a pergunta; com fim, precisa do total.
    if (out != null && end == null) break;
  }
  return StockForecast(
    balance: balance,
    today: today,
    lastCoveredAt: lastCovered,
    runsOutAt: out,
    remindOn: out == null ? null : addDays(dateOnly(out), -leadDays),
    missingToFinish: end == null ? null : (uncovered - balance).clamp(0, 1 << 52).toInt(),
  );
}

StockForecast forecastFor(Snapshot s, Medicine m, DateTime now) => forecast(
  s.versions[m.id] ?? const [],
  {
    for (final r in s.records)
      if (r.medicineId == m.id) slotKey(r.scheduledAt),
  },
  s.stock[m.id] ?? 0,
  m.leadDays,
  now,
);

enum AlarmKind { ring, missed, buy, reopen }

class PlannedAlarm {
  const PlannedAlarm({
    required this.key,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
    this.timeout,
    this.profileKind = ProfileKind.person,
  });

  /// De quem é a dose, para os botões da notificação.
  final ProfileKind profileKind;

  /// Identidade estável, convertida em um ID numérico pelo banco.
  final String key;
  final AlarmKind kind;
  final DateTime at;
  final String title;
  final String body;
  final String payload;
  final Duration? timeout;
}

const snoozeDuration = Duration(minutes: 10);
const doseStages = 4;
const buyDays = 7;

/// Dias anteriores que podem ser consultados e corrigidos na tela Hoje.
const historyDays = 30;

const _buyHour = 9;
const _horizonDays = 30;
const _repeatDays = 3;

/// Fabricantes como a Samsung limitam cada app a 500 alarmes.
const _maxDoseAlarms = 260;
const _maxBuyAlarms = 120;

/// Um alarme que já tocou (ou devia ter tocado) não pode ser cancelado pelo sync:
/// a notificação pode estar aberta na tela, esperando a pessoa responder.
bool alarmAlreadyRang(String payload, DateTime now) {
  try {
    final at = (jsonDecode(payload) as Map<String, dynamic>)['at'];
    return at is int && at <= now.millisecondsSinceEpoch;
  } on Object {
    return false;
  }
}

String doseAlarmKey(int profileId, DateTime slot, int stage) =>
    'd|$profileId|${slotKey(slot)}|$stage';

String buyAlarmKey(int medicineId, int n) => 'b|$medicineId|$n';

String dosePayload(int profileId, DateTime slot, List<int> medicines) =>
    jsonEncode({
      'k': 'dose',
      'p': profileId,
      't': slotKey(slot),
      'm': medicines,
    });

/// Próxima dose dos remédios que não têm nenhuma até [horizon], como os de
/// intervalo longo. Sem isso, eles ficariam sem alarme até alguém abrir o app.
Iterable<DoseGroup> _nextBeyond(
  Snapshot s,
  List<DoseGroup> near,
  DateTime now,
  DateTime horizon,
) {
  final covered = {
    for (final g in near)
      for (final e in g.pending)
        if (e.at.isAfter(now)) e.medicine.id,
  };
  // O maior intervalo aceito é de 365 dias.
  final limit = addDays(horizon, 366);
  final found = <(int, String), DoseGroup>{};
  for (final m in s.medicines) {
    if (m.archived || covered.contains(m.id)) continue;
    final versions = s.versions[m.id] ?? const <ScheduleVersion>[];
    for (final next in slotsFor(versions, horizon, limit).take(1)) {
      final end = next.at.add(const Duration(minutes: 1));
      for (final g in groupsBetween(s, next.at, end)) {
        found[(g.profile.id, slotKey(g.at))] = g;
      }
    }
  }
  return found.values;
}

/// Calcula todos os alarmes que deveriam estar agendados agora.
///
/// Cada dose toca no horário, repete depois de 10 e 20 minutos e, aos 30,
/// deixa um aviso silencioso. Para caber no limite do Android, as repetições
/// só são agendadas para os próximos dias. O resto é reabastecido sempre que
/// alguém usa o app ou responde a um alarme.
List<PlannedAlarm> planAlarms(Snapshot s, DateTime now) {
  final snoozes = {
    for (final z in s.snoozes) (z.profileId, slotKey(z.slot)): z.until,
  };
  final horizon = addDays(dateOnly(now), _horizonDays);
  final repeatUntil = now.add(const Duration(days: _repeatDays));
  final rings = <PlannedAlarm>[];

  final near = groupsBetween(s, now.subtract(const Duration(days: 1)), horizon);
  final far = _nextBeyond(s, near, now, horizon);

  for (final group in [...near, ...far]) {
    // Pausar também interrompe as repetições de uma dose que já tocou.
    final pending = group.pending
        .where(
          (e) =>
              e.at.isAfter(now) ||
              versionAt(s.versions[e.medicine.id] ?? const [], now)?.paused !=
                  true,
        )
        .toList();
    if (pending.isEmpty) continue;
    final base = snoozes[(group.profile.id, slotKey(group.at))] ?? group.at;
    final body = pending
        .map(
          (e) =>
              '${e.medicine.fullName}: ${formatDose(e.dose, e.medicine.unit)}',
        )
        .join('\n');
    final payload =
        jsonDecode(
              dosePayload(group.profile.id, group.at, [
                for (final e in pending) e.medicine.id,
              ]),
            )
            as Map<String, dynamic>;
    // Uma dose distante pode tocar sem ninguém ter aberto o app: já vai com as
    // repetições.
    final repeats = base.isBefore(repeatUntil) || !group.at.isBefore(horizon);

    for (var stage = 0; stage < (repeats ? doseStages : 1); stage++) {
      final at = base.add(Duration(minutes: 10 * stage));
      if (!at.isAfter(now)) continue;
      final missed = stage == doseStages - 1;
      final timeout = missed
          ? null
          : repeats
          ? const Duration(minutes: 5)
          : const Duration(minutes: 15);
      rings.add(
        PlannedAlarm(
          key: doseAlarmKey(group.profile.id, group.at, stage),
          kind: missed ? AlarmKind.missed : AlarmKind.ring,
          at: at,
          title: missed
              ? '${group.profile.name}: dose das ${formatTime(group.at)} sem registro'
              : '${group.profile.name}, hora do remédio (${formatTime(group.at)})',
          body: body,
          // O horário e a duração entram no conteúdo para que uma mudança
          // neles force o reagendamento.
          // A configuração entra no conteúdo: mudar formato ou som reagenda o alarme.
          payload: jsonEncode({
            ...payload,
            'at': at.millisecondsSinceEpoch,
            // Só para pet, para o alarme de pessoa continuar idêntico ao de antes.
            if (group.profile.kind == ProfileKind.pet) 'pet': true,
            'x': timeout?.inMinutes ?? 0,
            'cfg': '${s.settings.format.name}-${s.settings.sound.name}',
          }),
          timeout: timeout,
          profileKind: group.profile.kind,
        ),
      );
    }
  }
  rings.sort((a, b) => a.at.compareTo(b.at));
  final truncated = rings.length > _maxDoseAlarms;
  final doses = rings.take(_maxDoseAlarms).toList();

  final buys = <PlannedAlarm>[];
  for (final m in s.medicines.where((m) => m.trackStock && !m.archived)) {
    final f = forecastFor(s, m, now);
    if (f.remindOn == null) continue;
    final first = f.shouldBuy ? f.today : f.remindOn!;
    for (var n = 0; n < buyDays; n++) {
      final day = addDays(first, n);
      final at = DateTime(day.year, day.month, day.day, _buyHour);
      if (!at.isAfter(now) || at.isAfter(horizon)) continue;
      final who = s.profile(m.profileId)?.name ?? '';
      buys.add(
        PlannedAlarm(
          key: buyAlarmKey(m.id, n),
          kind: AlarmKind.buy,
          at: at,
          title: 'Comprar ${m.fullName}',
          body:
              'O estoque de $who cobre as doses até '
              '${formatDayMonth(f.runsOutAt!)}, às ${formatTime(f.runsOutAt!)}.',
          payload: jsonEncode({
            'k': 'buy',
            'm': m.id,
            'at': at.millisecondsSinceEpoch,
          }),
        ),
      );
    }
  }
  buys.sort((a, b) => a.at.compareTo(b.at));

  final result = [...doses, ...buys.take(_maxBuyAlarms)];
  if (doses.isNotEmpty) {
    // Se ninguém usar o app por muito tempo, avisa antes de os alarmes
    // agendados acabarem.
    final end = truncated ? doses.last.at : horizon;
    final at = DateTime(end.year, end.month, end.day - 2, 10);
    if (at.isAfter(now)) {
      result.add(
        PlannedAlarm(
          key: 'reopen',
          kind: AlarmKind.reopen,
          at: at,
          title: 'Abra o app para manter os alarmes',
          body: 'Os alarmes agendados estão acabando. Abrir o app já renova.',
          payload: jsonEncode({'k': 'reopen', 'at': at.millisecondsSinceEpoch}),
        ),
      );
    }
  }
  return result;
}
