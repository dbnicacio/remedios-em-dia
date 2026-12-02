import 'format.dart';
import 'models.dart';
import 'schedule.dart';

/// Resumos curtos das seções fechadas do cadastro de remédio.

String scheduleSummary({
  required RepeatKind kind,
  Set<int> weekdays = const {},
  int everyDays = 1,
  required DateTime start,
  DateTime? end,
  required DateTime today,
}) {
  final days = switch (kind) {
    RepeatKind.daily => 'Todos os dias',
    RepeatKind.weekdays when weekdays.length == 7 => 'Todos os dias',
    RepeatKind.weekdays when weekdays.isEmpty => 'Nenhum dia escolhido',
    RepeatKind.weekdays => _capitalize(_joinPt([for (final d in weekdays.toList()..sort()) weekdayShort[d - 1]])),
    RepeatKind.interval when everyDays == 2 => 'Dia sim, dia não',
    RepeatKind.interval when everyDays <= 1 => 'Todos os dias',
    RepeatKind.interval => 'A cada $everyDays dias',
  };
  final s = dateOnly(start);
  final t = dateOnly(today);
  final from = s == t
      ? 'começa hoje'
      : s.isBefore(t)
      ? 'desde ${formatDate(s)}'
      : 'começa em ${formatDate(s)}';
  final until = end == null ? 'uso contínuo' : 'até ${formatDate(end)}';
  return '$days · $from · $until';
}

String stockSummary({
  required bool on,
  required DoseUnit unit,
  Centi? packSize,
  int? leadDays,
  Centi? balance,
}) {
  if (!on) return 'Desligado · toque para ser avisado antes de acabar';
  final lead = leadDays == null ? null : 'aviso ${plural(leadDays, 'dia', 'dias')} antes';
  if (balance != null) {
    final left = '${balance >= 200 || balance == 0 ? 'Restam' : 'Resta'} ${formatDose(balance < 0 ? 0 : balance, unit)}';
    return [left, ?lead].join(' · ');
  }
  if (packSize == null || packSize <= 0) return 'Falta dizer quantos vêm na caixa';
  return ['${formatNumber(packSize)} na ${unit.pack}', ?lead].join(' · ');
}

String detailsSummary({
  String category = '',
  String strength = '',
  String purpose = '',
  String doctor = '',
  String notes = '',
  bool hasReceipt = false,
}) {
  final parts = [
    for (final p in [category, strength, purpose, doctor])
      if (p.trim().isNotEmpty) p.trim(),
    if (notes.trim().isNotEmpty) 'com instruções',
    if (hasReceipt) 'com receita',
  ];
  return parts.isEmpty ? 'Categoria, concentração, para que serve, médico, receita' : parts.join(' · ');
}

String _joinPt(List<String> items) =>
    items.length <= 1 ? items.join() : '${items.sublist(0, items.length - 1).join(', ')} e ${items.last}';

String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
