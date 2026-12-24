import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/history.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/wording.dart';
import '../state/app_store.dart';
import 'widgets.dart';

/// Doses dos últimos dias, já registradas, ou de qualquer dia escolhido no
/// calendário. Só leitura: correções ficam em Hoje.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  /// Dia escolhido no calendário; sem ele, a tela mostra os últimos dias.
  DateTime? _day;
  Future<List<DoseRecord>>? _records;

  Future<void> _pickDay() async {
    final store = StoreScope.of(context);
    final today = dateOnly(store.now);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? addDays(today, -1),
      firstDate: DateTime(2020),
      lastDate: today,
      helpText: 'Qual dia?',
      errorInvalidText: 'Escolha de 2020 até hoje.',
      errorFormatText: 'Use dia/mês/ano.',
      // Acima disso os números dos dias não cabem na grade e saem cortados.
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = picked;
      _records = store.recordsOn(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final day = _day;
    final days = day == null ? historyByDay(store.data, store.now) : const <HistoryDay>[];
    final screen = Scaffold(
      appBar: AppBar(
        title: const Text('Histórico'),
        actions: [
          IconButton(
            tooltip: 'Buscar por data',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: _pickDay,
          ),
        ],
      ),
      body: day == null
          ? PageList(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'A lista mostra os últimos $historyDays dias. '
                    'Para datas mais antigas, use o calendário.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (days.isEmpty)
                  const EmptyState(
                    title: 'Nenhuma dose anterior',
                    message: 'As doses tomadas ou puladas nos dias anteriores aparecem aqui.',
                  )
                else
                  for (final d in days) ..._daySection(context, d),
              ],
            )
          : FutureBuilder(
              key: ValueKey(day),
              future: _records,
              builder: (context, snapshot) {
                final records = snapshot.data;
                return PageList(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _day = null),
                        icon: const Icon(Icons.close),
                        label: const Text('Ver todos os dias'),
                      ),
                    ),
                    if (snapshot.hasError)
                      const EmptyState(
                        title: 'Não foi possível ler o histórico',
                        message: 'Feche esta tela e tente de novo.',
                      )
                    else if (records != null)
                      ..._chosenDay(context, historyOfDay(store.data, day, records)),
                  ],
                );
              },
            ),
    );
    // Com um dia escolhido, voltar desfaz a escolha antes de sair da tela.
    return PopScope(
      canPop: day == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _day = null);
      },
      child: screen,
    );
  }

  List<Widget> _chosenDay(BuildContext context, HistoryDay d) {
    if (d.entries.isNotEmpty) return _daySection(context, d);
    return [
      EmptyState(
        title: 'Nenhuma dose registrada',
        message: 'Não há dose tomada ou pulada em ${formatDate(d.day)}.',
      ),
    ];
  }

  List<Widget> _daySection(BuildContext context, HistoryDay day) {
    final year = day.day.year == StoreScope.of(context).now.year ? '' : ' de ${day.day.year}';
    return [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Semantics(
          header: true,
          child: Text(
            '${weekdayNames[day.day.weekday - 1]}, ${formatDayMonth(day.day)}$year',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ),
      Sheet(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, e) in day.entries.indexed) ...[
              if (i > 0) const Divider(indent: 16),
              _HistoryRow(entry: e),
            ],
          ],
        ),
      ),
    ];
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
            taken ? '${entry.kind.recorded} às ${entry.recordedAt}' : 'Pulado às ${entry.recordedAt}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: taken ? theme.colorScheme.secondary : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
