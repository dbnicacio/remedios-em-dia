import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/treatment.dart';
import 'theme.dart';
import 'widgets.dart';

/// Uma linha de tratamento: remédio, pessoa, dados e as ações da tela.
class TreatmentRow extends StatelessWidget {
  const TreatmentRow({
    super.key,
    required this.entry,
    required this.lines,
    this.hasReceipt = false,
    this.onTap,
    this.actions = const [],
    this.menu,
  });

  final TreatmentEntry entry;

  /// Textos extras, como posologia, datas e finalidade.
  final List<String> lines;
  final bool hasReceipt;
  final VoidCallback? onTap;

  /// Botões que aparecem embaixo da linha.
  final List<Widget> actions;

  /// Menu de opções no canto, quando houver.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = entry.medicine;
    final muted = entry.ended;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Pocket(
                unit: m.unit,
                color: muted
                    ? theme.colorScheme.outline
                    : personColor(context, entry.profile.color),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.fullName, style: theme.textTheme.titleMedium),
                  for (final line in lines)
                    Text(line, style: theme.textTheme.bodyMedium),
                  if (m.category.isNotEmpty || hasReceipt)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (m.category.isNotEmpty) _Tag(text: m.category),
                          if (hasReceipt)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.attach_file, size: 16, color: theme.colorScheme.primary),
                                const SizedBox(width: 2),
                                Text(
                                  'Receita anexada',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  if (actions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(spacing: 8, runSpacing: 4, children: actions),
                    ),
                ],
              ),
            ),
            ?menu,
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

/// Período de encerramento como texto para a tela.
String periodLabel(TreatmentPeriod p) => switch (p) {
  TreatmentPeriod.any => 'Qualquer data',
  TreatmentPeriod.last3Months => 'Últimos 3 meses',
  TreatmentPeriod.last12Months => 'Últimos 12 meses',
  TreatmentPeriod.thisYear => 'Este ano',
};

/// Situação como texto para a tela.
String situationLabel(TreatmentSituation s) => switch (s) {
  TreatmentSituation.inUse => 'Em uso',
  TreatmentSituation.paused => 'Alarmes pausados',
  TreatmentSituation.endingSoon => 'Terminam em breve',
  TreatmentSituation.buySoon => 'Comprar logo',
};

/// Intervalo do tratamento, em texto: "De 02/09 a 09/09/2025" ou "Desde 10/03/2026".
String rangeLabel(ScheduleVersion v) {
  final start = formatDate(v.startDate);
  final end = v.endDate;
  if (end == null) return 'Desde $start · uso contínuo';
  return 'De $start a ${formatDate(end)}';
}

/// Botão de chip que abre uma folha de escolha, com o valor atual no rótulo.
class FilterChipButton extends StatelessWidget {
  const FilterChipButton({super.key, required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Text(label),
    selected: active,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    avatar: Icon(Icons.arrow_drop_down, size: 18, color: active ? Theme.of(context).colorScheme.onSecondaryContainer : null),
  );
}
