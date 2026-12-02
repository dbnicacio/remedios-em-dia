import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/treatment.dart';
import '../domain/usecases/treatment_usecases.dart';
import '../state/app_store.dart';
import 'choices.dart';
import 'medicine_form.dart';
import 'receipt_io.dart';
import 'treatment_widgets.dart';
import 'widgets.dart';

/// Tratamentos que já terminaram, guardados com histórico e receita.
/// Não aparecem em Hoje nem tocam alarme.
class EndedScreen extends StatefulWidget {
  const EndedScreen({super.key});

  @override
  State<EndedScreen> createState() => _EndedScreenState();
}

class _EndedScreenState extends State<EndedScreen> {
  final _search = TextEditingController();
  int? _profileId;
  String? _category;
  TreatmentPeriod _period = TreatmentPeriod.any;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtering =>
      _search.text.trim().isNotEmpty ||
      _profileId != null ||
      _category != null ||
      _period != TreatmentPeriod.any;

  void _clear() => setState(() {
    _search.clear();
    _profileId = null;
    _category = null;
    _period = TreatmentPeriod.any;
  });

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = store.now;
    final all = treatmentEntries(store.data, now, ended: true)
      ..sort((a, b) => _sortDate(b).compareTo(_sortDate(a)));
    final visible = [
      for (final e in all)
        if (matchesQuery(e, _search.text) &&
            (_profileId == null || e.medicine.profileId == _profileId) &&
            (_category == null || e.medicine.category == _category) &&
            inPeriod(e, _period, now))
          e,
    ];
    final categories = {
      for (final e in all)
        if (e.medicine.category.isNotEmpty) e.medicine.category,
    }.toList()..sort();
    final people = store.data.profiles;

    return Scaffold(
      appBar: AppBar(title: const Text('Encerrados')),
      body: PageList(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Buscar por nome ou médico',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (people.length > 1)
                for (final p in people)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: _profileId == p.id,
                    onSelected: (on) => setState(() => _profileId = on ? p.id : null),
                  ),
              FilterChipButton(
                label: _category ?? 'Categoria',
                active: _category != null,
                onTap: () async {
                  final picked = await chooseOption<String?>(
                    context,
                    title: 'Categoria',
                    current: _category,
                    options: [
                      (null, 'Todas'),
                      for (final c in categories) (c, c),
                    ],
                  );
                  if (mounted && picked != _category) setState(() => _category = picked);
                },
              ),
              FilterChipButton(
                label: periodLabel(_period),
                active: _period != TreatmentPeriod.any,
                onTap: () async {
                  final picked = await chooseOption<TreatmentPeriod>(
                    context,
                    title: 'Período',
                    current: _period,
                    options: [for (final p in TreatmentPeriod.values) (p, periodLabel(p))],
                  );
                  if (mounted && picked != null) setState(() => _period = picked);
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    plural(visible.length, 'tratamento encontrado', 'tratamentos encontrados'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (_filtering)
                  TextButton(onPressed: _clear, child: const Text('Limpar filtros')),
              ],
            ),
          ),
          if (all.isEmpty)
            const EmptyState(
              title: 'Nenhum tratamento encerrado',
              message:
                  'Quando um tratamento terminar, ou você encerrar um remédio, ele aparece aqui '
                  'com o histórico e a receita.',
            ),
          if (all.isNotEmpty && visible.isEmpty)
            const EmptyState(
              title: 'Nenhum tratamento com esses filtros',
              message: 'Tente outro nome, outra pessoa ou outro período.',
            ),
          if (visible.isNotEmpty)
            Sheet(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, e) in visible.indexed) ...[
                    if (i > 0) const Divider(indent: 16),
                    _EndedRow(entry: e, store: store),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  DateTime _sortDate(TreatmentEntry e) => e.version.endDate ?? e.version.startDate;
}

class _EndedRow extends StatelessWidget {
  const _EndedRow({required this.entry, required this.store});
  final TreatmentEntry entry;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final m = entry.medicine;
    final receipt = store.data.receipts[m.id];
    // Encerrado à mão não tem data final: mostrar "uso contínuo" seria enganoso.
    final when = m.archived
        ? 'Encerrado à mão · começou em ${formatDate(entry.version.startDate)}'
        : rangeLabel(entry.version);
    final lines = [
      '${entry.profile.name} · $when',
      if (m.doctor.isNotEmpty) 'Receitado por ${m.doctor}',
      if (m.purpose.isNotEmpty) 'Finalidade: ${m.purpose}',
    ];
    return TreatmentRow(
      entry: entry,
      lines: lines,
      hasReceipt: receipt != null,
      actions: [
        OutlinedButton(
          onPressed: () => _reuse(context),
          child: const Text('Usar de novo'),
        ),
        if (receipt != null)
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ReceiptViewer(
                  title: 'Receita de ${m.name}',
                  kind: receipt.kind,
                  load: () => store.receiptBytes(receipt),
                ),
              ),
            ),
            child: const Text('Ver receita'),
          ),
      ],
      menu: PopupMenuButton<String>(
        tooltip: 'Opções de ${m.fullName}',
        itemBuilder: (_) => [
          if (m.archived) const PopupMenuItem(value: 'back', child: Text('Voltar para ativos')),
        ],
        onSelected: (value) async {
          if (value == 'back') {
            final ok = await guard(context, () => store.setArchived(m, archived: false));
            if (ok && context.mounted) showMessage(context, '${m.name} voltou para Remédios');
          }
        },
      ),
    );
  }

  /// Copia o tratamento para um cadastro novo. A pessoa confere tudo antes de salvar.
  Future<void> _reuse(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Usar ${entry.medicine.fullName} de novo?',
      message:
          'Só tome de novo com orientação médica. Uma receita antiga pode não servir para agora, '
          'e o médico pode ter mudado a dose ou o remédio.\n\n'
          'O app copia nome, dose, horários e detalhes. A receita não é copiada, e o estoque '
          'começa vazio.',
      action: 'Copiar e conferir',
    );
    if (!ok || !context.mounted) return;
    final template = reuseTemplate(entry.medicine, entry.version, store.now);
    await openMedicineForm(context, template: template);
  }
}
