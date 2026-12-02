import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/history.dart';
import '../domain/models.dart';
import '../state/app_store.dart';
import 'widgets.dart';

/// Doses dos últimos dias, já registradas. Só leitura: correções ficam em Hoje.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final days = historyByDay(store.data, store.now);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Histórico')),
      body: PageList(
        children: [
          if (days.isEmpty)
            const EmptyState(
              title: 'Nenhuma dose anterior',
              message: 'As doses tomadas ou puladas nos dias anteriores aparecem aqui.',
            ),
          for (final day in days) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Semantics(
                header: true,
                child: Text(
                  '${weekdayNames[day.day.weekday - 1]}, ${formatDayMonth(day.day)}',
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
            Sheet(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, e) in day.entries.indexed) ...[
                    if (i > 0) const Divider(indent: 16),
                    _HistoryRow(entry: e),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = entry.status == DoseStatus.taken;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.medicine, style: theme.textTheme.titleMedium),
          Text('${entry.person}, previsto para ${entry.time}', style: theme.textTheme.bodyMedium),
          Text(
            taken ? 'Tomado às ${entry.recordedAt}' : 'Pulado às ${entry.recordedAt}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: taken ? theme.colorScheme.secondary : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
