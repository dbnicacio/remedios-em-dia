import 'models.dart';

const _months = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', //
  'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];
const weekdayNames = [
  'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo', //
];
const weekdayShort = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];

String _two(int n) => n.toString().padLeft(2, '0');

String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String formatMinutes(int m) => '${_two(m ~/ 60)}:${_two(m % 60)}';

String formatDayMonth(DateTime d) => '${d.day} de ${_months[d.month - 1]}';

String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// Número em português: 150 vira "1,5".
String formatNumber(Centi value) {
  final whole = value ~/ 100;
  final rest = value % 100;
  if (rest == 0) return '$whole';
  final decimals = _two(rest);
  return '$whole,${decimals.endsWith('0') ? decimals[0] : decimals}';
}

/// Quantidade com unidade. Comprimidos partidos aparecem como fração.
String formatDose(Centi value, DoseUnit unit) {
  const fractions = {25: '¼', 50: '½', 75: '¾'};
  final fraction = fractions[value % 100];
  final number = unit == DoseUnit.tablet && fraction != null
      ? '${value >= 100 ? value ~/ 100 : ''}$fraction'
      : formatNumber(value);
  // "1½ comprimido" e "0 comprimidos": singular para (0, 2).
  final singular = value > 0 && value < 200;
  return '$number ${singular ? unit.singular : unit.plural}';
}

/// Aceita vírgula ou ponto e até duas casas. Devolve nulo se for inválido.
Centi? parseCenti(String text) {
  final match = RegExp(
    r'^(\d{1,6})(?:[.,](\d{1,2}))?$',
  ).firstMatch(text.trim());
  if (match == null) return null;
  final decimals = (match.group(2) ?? '').padRight(2, '0');
  return int.parse(match.group(1)!) * 100 + int.parse(decimals);
}

String formatDuration(Duration d) {
  final minutes = d.inMinutes;
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

String plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String describeSchedule(ScheduleVersion v) {
  final times = v.times.map(formatMinutes).join(', ');
  final days = switch (v.kind) {
    RepeatKind.daily => 'Todos os dias',
    RepeatKind.interval =>
      v.everyDays == 1 ? 'Todos os dias' : 'A cada ${v.everyDays} dias',
    RepeatKind.weekdays => () {
      final sorted = v.weekdays.toList()..sort();
      final text = sorted.map((d) => weekdayShort[d - 1]).join(', ');
      return text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1);
    }(),
  };
  return '$days, às $times';
}

/// Data no formato AAAA-MM-DD, como no arquivo de troca.
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
