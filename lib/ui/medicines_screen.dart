import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/wording.dart';
import '../domain/schedule.dart';
import '../domain/treatment.dart';
import '../state/app_store.dart';
import 'choices.dart';
import 'ended_screen.dart';
import 'medicine_form.dart';
import 'treatment_widgets.dart';
import 'widgets.dart';

/// A barra de filtros só aparece a partir desta quantidade. Quem toma poucos
/// remédios não precisa de filtro na tela.
const filterThreshold = 6;

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  final _search = TextEditingController();
  int? _profileId;
  String? _category;
  TreatmentSituation? _situation;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtering =>
      _search.text.trim().isNotEmpty ||
      _profileId != null ||
      _category != null ||
      _situation != null;

  void _clear() => setState(() {
    _search.clear();
    _profileId = null;
    _category = null;
    _situation = null;
  });

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final data = store.data;
    final active = treatmentEntries(data, store.now, ended: false);
    final endedCount = treatmentEntries(data, store.now, ended: true).length;
    final visible = [
      for (final e in active)
        if (matchesQuery(e, _search.text) &&
            (_profileId == null || e.medicine.profileId == _profileId) &&
            (_category == null || e.medicine.category == _category) &&
            (_situation == null || e.situation == _situation))
          e,
    ];
    final categories = {
      for (final e in active)
        if (e.medicine.category.isNotEmpty) e.medicine.category,
    }.toList()..sort();
    final showFilters = data.medicines.length >= filterThreshold;

    return Scaffold(
      appBar: AppBar(title: const Text('Remédios')),
      floatingActionButton: data.medicines.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: 'novo-remedio',
              onPressed: () => openMedicineForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Novo remédio'),
            ),
      body: PageList(
        bottom: 104,
        children: [
          if (data.medicines.isEmpty)
            EmptyState(
              title: 'Nenhum remédio cadastrado',
              message: 'Cadastre o nome, a dose e os horários de cada remédio.',
              action: 'Novo remédio',
              onAction: () => openMedicineForm(context),
            ),
          if (showFilters && active.isNotEmpty) ...[
            _Filters(
              search: _search,
              onChanged: () => setState(() {}),
              profiles: data.profiles,
              profileId: _profileId,
              onProfile: (id) => setState(() => _profileId = id),
              category: _category,
              categories: categories,
              onCategory: (c) => setState(() => _category = c),
              situation: _situation,
              onSituation: (s) => setState(() => _situation = s),
              filtering: _filtering,
              onClear: _clear,
              count: visible.length,
            ),
            const SizedBox(height: 8),
          ],
          if (active.isNotEmpty && visible.isEmpty)
            const EmptyState(
              title: 'Nenhum remédio com esses filtros',
              message: 'Tente outro nome, outra pessoa ou outra situação.',
            ),
          for (final p in data.profiles)
            if (visible.any((e) => e.medicine.profileId == p.id)) ...[
              const SizedBox(height: 8),
              Semantics(header: true, child: PersonLabel(p)),
              const SizedBox(height: 8),
              Sheet(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (i, e) in visible.where((e) => e.medicine.profileId == p.id).indexed) ...[
                      if (i > 0) const Divider(indent: 76),
                      _ActiveRow(entry: e, store: store),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          if (active.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'O app ajuda a lembrar, mas não substitui o médico'
              '${store.data.profiles.hasPets ? ' nem o veterinário' : ''}. Não pare nem troque um '
              'remédio sem falar com quem receitou.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          Sheet(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Encerrados'),
              subtitle: Text(
                endedCount == 0
                    ? 'Tratamentos que já terminaram ficam aqui'
                    : plural(endedCount, 'tratamento que já terminou', 'tratamentos que já terminaram'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EndedScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.search,
    required this.onChanged,
    required this.profiles,
    required this.profileId,
    required this.onProfile,
    required this.category,
    required this.categories,
    required this.onCategory,
    required this.situation,
    required this.onSituation,
    required this.filtering,
    required this.onClear,
    required this.count,
  });

  final TextEditingController search;
  final VoidCallback onChanged;
  final List<Profile> profiles;
  final int? profileId;
  final ValueChanged<int?> onProfile;
  final String? category;
  final List<String> categories;
  final ValueChanged<String?> onCategory;
  final TreatmentSituation? situation;
  final ValueChanged<TreatmentSituation?> onSituation;
  final bool filtering;
  final VoidCallback onClear;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: search,
          onChanged: (_) => onChanged(),
          decoration: const InputDecoration(
            labelText: 'Buscar por nome, médico ou para que serve',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (profiles.length > 1)
              for (final p in profiles)
                ChoiceChip(
                  label: Text(p.name),
                  selected: profileId == p.id,
                  onSelected: (on) => onProfile(on ? p.id : null),
                ),
            FilterChipButton(
              label: category ?? 'Categoria',
              active: category != null,
              onTap: () async {
                final picked = await chooseOption<String?>(
                  context,
                  title: 'Categoria',
                  current: category,
                  options: [(null, 'Todas'), for (final c in categories) (c, c)],
                );
                if (picked != category) onCategory(picked);
              },
            ),
            FilterChipButton(
              label: situation == null ? 'Situação' : situationLabel(situation!),
              active: situation != null,
              onTap: () async {
                final picked = await chooseOption<TreatmentSituation?>(
                  context,
                  title: 'Situação',
                  current: situation,
                  options: [
                    (null, 'Todas'),
                    for (final s in TreatmentSituation.values) (s, situationLabel(s)),
                  ],
                );
                if (picked != situation) onSituation(picked);
              },
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  plural(count, 'remédio', 'remédios'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (filtering) TextButton(onPressed: onClear, child: const Text('Limpar filtros')),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActiveRow extends StatelessWidget {
  const _ActiveRow({required this.entry, required this.store});
  final TreatmentEntry entry;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final m = entry.medicine;
    final theme = Theme.of(context);
    final version = entry.version;
    final current = versionAt(store.data.versions[m.id] ?? const [], store.now);
    final paused = entry.situation == TreatmentSituation.paused;
    final next = store.data.versions[m.id]?.lastOrNull;
    final lines = [
      if (current != null)
        '${formatDose(current.dose, m.unit)}. ${describeSchedule(current)}',
      // Só aparece quando preenchido, como no protótipo.
      if (m.purpose.isNotEmpty) 'Finalidade: ${m.purpose}',
      if (m.doctor.isNotEmpty) 'Receitado por ${m.doctor}',
      if (paused) 'Alarmes pausados',
      if (!paused && next != null && next.effectiveFrom.isAfter(store.now))
        'A partir de ${formatDayMonth(next.effectiveFrom)}: '
            '${formatDose(next.dose, m.unit)}. ${describeSchedule(next)}',
      if (version.endDate != null && !paused && entry.situation == TreatmentSituation.endingSoon)
        'Termina em ${formatDate(version.endDate!)}',
    ];
    return TreatmentRow(
      entry: entry,
      lines: lines,
      hasReceipt: store.data.receipts.containsKey(m.id),
      onTap: () => openMedicineForm(context, medicine: m),
      menu: PopupMenuButton<String>(
        tooltip: 'Opções de ${m.fullName}',
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'edit', child: Text('Editar')),
          PopupMenuItem(
            value: 'pause',
            child: Text(paused ? 'Retomar alarmes' : 'Pausar alarmes'),
          ),
          const PopupMenuItem(value: 'end', child: Text('Encerrar tratamento')),
          PopupMenuItem(
            value: 'delete',
            child: Text('Excluir', style: TextStyle(color: theme.colorScheme.error)),
          ),
        ],
        onSelected: (value) => _onMenu(context, value, paused),
      ),
    );
  }

  Future<void> _onMenu(BuildContext context, String value, bool paused) async {
    final m = entry.medicine;
    switch (value) {
      case 'edit':
        await openMedicineForm(context, medicine: m);
      case 'pause':
        final saved = await guard(context, () => store.setPaused(m, !paused));
        if (saved && context.mounted) {
          showMessage(
            context,
            paused ? 'Alarmes de ${m.name} retomados' : 'Alarmes de ${m.name} pausados',
          );
        }
      case 'end':
        final ok = await confirm(
          context,
          title: 'Encerrar ${m.fullName}?',
          message:
              'Ele sai de Remédios e para de tocar. Fica em Encerrados, com as doses '
              'registradas e a receita. Dá para usar de novo depois.',
          action: 'Encerrar tratamento',
        );
        if (ok && context.mounted) {
          final saved = await guard(context, () => store.setArchived(m, archived: true));
          if (saved && context.mounted) showMessage(context, '${m.name} foi para Encerrados');
        }
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Excluir ${m.fullName}?',
          message:
              'Os alarmes, as doses registradas, o estoque e a receita deste remédio serão '
              'apagados. Para só parar os alarmes, use Pausar alarmes. Para guardar, use Encerrar.',
          action: 'Excluir',
          destructive: true,
        );
        if (ok && context.mounted) {
          await guard(context, () => store.deleteMedicine(m.id));
        }
    }
  }
}
