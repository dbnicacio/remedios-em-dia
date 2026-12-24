import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/wording.dart';
import '../state/app_store.dart';
import 'medicine_form.dart';
import 'history_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  /// 0 = hoje, -1 = ontem. É relativo para acompanhar a virada do dia.
  int _offset = 0;
  int? _profileId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = store.now;
    final day = addDays(dateOnly(now), _offset);
    final filter = store.data.profile(_profileId ?? -1)?.id;
    final groups = groupsForDay(
      store.data,
      day,
    ).where((g) => filter == null || g.profile.id == filter).toList();
    final permissions = store.permissions;

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_offset) {
          0 => 'Hoje',
          -1 => 'Ontem',
          1 => 'Amanhã',
          _ => formatDayMonth(day),
        }),
        actions: [
          IconButton(
            tooltip: 'Histórico',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
          if (_offset != 0)
            TextButton(
              onPressed: () => setState(() => _offset = 0),
              child: const Text('Hoje'),
            ),
          IconButton(
            tooltip: 'Dia anterior',
            onPressed: _offset > -historyDays
                ? () => setState(() => _offset--)
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Próximo dia',
            onPressed: _offset < 7 ? () => setState(() => _offset++) : null,
            icon: const Icon(Icons.chevron_right),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageList(
        children: [
          if (store.alarmsFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Notice(
                title: 'Os alarmes podem não tocar',
                message:
                    'O celular não confirmou o agendamento. Seus dados estão '
                    'salvos.',
                action: 'Agendar de novo',
                onAction: store.refresh,
              ),
            )
          else if (permissions != null &&
              !permissions.canRing &&
              store.data.medicines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Notice(
                title: 'O alarme não vai tocar',
                message: permissions.notifications
                    ? 'Permita alarmes no horário exato.'
                    : 'Permita as notificações para receber os lembretes.',
                action: 'Permitir',
                onAction: () async {
                  await guard(
                    context,
                    permissions.notifications
                        ? store.alarms.requestExact
                        : store.alarms.requestNotifications,
                  );
                  await store.refresh();
                },
              ),
            ),
          if (store.data.profiles.length > 1) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: filter == null,
                  onSelected: (_) => setState(() => _profileId = null),
                ),
                for (final p in store.data.profiles)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: filter == p.id,
                    onSelected: (_) => setState(() => _profileId = p.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (store.data.medicines.isEmpty)
            EmptyState(
              title: 'Cadastre o primeiro remédio',
              message:
                  'Informe os horários e quantas unidades vêm na caixa. O app '
                  'toca na hora e avisa quando for preciso comprar mais.',
              action: 'Novo remédio',
              onAction: () => openMedicineForm(context),
            )
          else if (groups.isEmpty)
            EmptyState(
              title: 'Nenhuma dose neste dia',
              message: _offset < 0
                  ? 'Não havia doses previstas para ${formatDayMonth(day)}.'
                  : 'Veja outro dia ou confira os horários em Remédios.',
            )
          else ...[
            _DayStrip(day: day, groups: groups),
            for (final g in groups) ...[
              const SizedBox(height: 24),
              _GroupView(group: g, now: now),
            ],
            if (groups.any((g) => g.pending.isNotEmpty && g.at.isBefore(now)))
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                  groups.any((g) => g.profile.kind.isPet)
                      ? 'Se uma dose atrasou, siga a bula ou fale com o médico, o '
                            'veterinário ou o farmacêutico. Não dobre a dose por conta própria.'
                      : 'Se uma dose atrasou, siga a bula ou fale com o médico ou '
                            'farmacêutico. Não tome em dobro por conta própria.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A cartela do dia: um alvéolo por dose, na ordem dos horários.
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.day, required this.groups});
  final DateTime day;
  final List<DoseGroup> groups;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = [
      for (final g in groups)
        for (final e in g.entries) (g.profile, e),
    ];
    final taken = entries
        .where((e) => e.$2.record?.status == DoseStatus.taken)
        .length;
    final skipped = entries
        .where((e) => e.$2.record?.status == DoseStatus.skipped)
        .length;
    final done = doneParticiple(entries.map((e) => e.$1.kind));
    return Sheet(
      color: theme.colorScheme.surfaceContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${weekdayNames[day.weekday - 1][0].toUpperCase()}'
            '${weekdayNames[day.weekday - 1].substring(1)}, '
            '${formatDayMonth(day)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            taken == entries.length
                ? 'Todas as doses ${done}s'
                : '$taken de ${plural(entries.length, 'dose $done', 'doses ${done}s')}'
                      '${skipped > 0 ? ', ${plural(skipped, 'pulada', 'puladas')}' : ''}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (profile, e) in entries)
                Pocket(
                  key: ValueKey((e.medicine.id, slotKey(e.at))),
                  unit: e.medicine.unit,
                  color: personColor(context, profile.color),
                  state: pocketState(e),
                  size: 36,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

PocketState pocketState(DoseEntry e) => switch (e.record?.status) {
  null => PocketState.full,
  DoseStatus.taken => PocketState.taken,
  DoseStatus.skipped => PocketState.skipped,
};

class _GroupView extends StatelessWidget {
  const _GroupView({required this.group, required this.now});
  final DoseGroup group;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final pending = group.pending;
    final late = now.difference(group.at);
    final (text, icon, color) = pending.isEmpty
        ? ('Registrado', Icons.check_circle_outline, c.secondary)
        : dateOnly(group.at).isBefore(dateOnly(now))
        ? ('Sem registro', Icons.error_outline, c.error)
        : late.inMinutes >= 1
        ? ('Atrasado ${formatDuration(late)}', Icons.error_outline, c.error)
        : !group.at.isAfter(now)
        ? ('Agora', Icons.alarm, c.primary)
        : (null, null, null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  formatTime(group.at),
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              PersonLabel(group.profile),
              if (text != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        text,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Sheet(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in group.entries.indexed) ...[
                if (i > 0) const Divider(indent: 76),
                _DoseRow(group: group, entry: e),
              ],
              if (pending.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: OutlinedButton(
                    onPressed: () =>
                        recordDoses(context, group, pending, DoseStatus.taken),
                    child: Text(group.profile.kind.doneAll(pending.length)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.group, required this.entry});
  final DoseGroup group;
  final DoseEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final m = entry.medicine;
    final record = entry.record;
    final store = StoreScope.read(context);
    final future = dateOnly(entry.at).isAfter(dateOnly(store.now));
    final recorded = record == null
        ? null
        : '${record.status == DoseStatus.taken ? group.profile.kind.recorded : 'Pulado'}'
              ', registrado '
              '${dateOnly(record.recordedAt) == dateOnly(entry.at) ? '' : 'em ${formatDayMonth(record.recordedAt)} '}'
              'às ${formatTime(record.recordedAt)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        children: [
          Pocket(
            unit: m.unit,
            color: personColor(context, group.profile.color),
            state: pocketState(entry),
          ),
          const SizedBox(width: 12),
          Expanded(
            // Com fonte grande, o botão passa para a linha de baixo.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.fullName, style: theme.textTheme.titleMedium),
                    Text(
                      formatDose(entry.dose, m.unit),
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (recorded != null)
                      Text(
                        recorded,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: record!.status == DoseStatus.taken
                              ? c.secondary
                              : c.onSurfaceVariant,
                        ),
                      ),
                    if (m.notes.isNotEmpty && record == null)
                      Text(
                        m.notes,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                if (record == null && !future)
                  Semantics(
                    label: '${group.profile.kind.done} ${m.fullName}, ${formatTime(entry.at)}',
                    button: true,
                    excludeSemantics: true,
                    onTap: () =>
                        recordDoses(context, group, [entry], DoseStatus.taken),
                    child: FilledButton(
                      onPressed: () => recordDoses(context, group, [
                        entry,
                      ], DoseStatus.taken),
                      child: Text(group.profile.kind.done),
                    ),
                  ),
              ],
            ),
          ),
          if (record != null || !future)
            PopupMenuButton<String>(
              tooltip: 'Mais opções para ${m.fullName}',
              itemBuilder: (_) => [
                if (record == null)
                  const PopupMenuItem(value: 'skip', child: Text('Pular dose'))
                else
                  const PopupMenuItem(
                    value: 'undo',
                    child: Text('Desfazer registro'),
                  ),
              ],
              onSelected: (value) => value == 'undo'
                  ? guard(context, () => store.undo(m.id, entry.at))
                  : recordDoses(context, group, [entry], DoseStatus.skipped),
            ),
        ],
      ),
    );
  }
}

/// Registra doses e oferece desfazer. Se ainda faltar mais de uma hora, pede
/// confirmação para evitar um toque por engano.
Future<bool> recordDoses(
  BuildContext context,
  DoseGroup group,
  List<DoseEntry> entries,
  DoseStatus status, {
  bool feedback = true,
}) async {
  final store = StoreScope.read(context);
  final early = group.at.difference(store.now);
  if (status == DoseStatus.taken && early > const Duration(hours: 1)) {
    final ok = await confirm(
      context,
      title: 'Registrar antes da hora?',
      message:
          'Esta dose é às ${formatTime(group.at)}. Ainda faltam '
          '${formatDuration(early)}.',
      action: 'Registrar como ${group.profile.kind.recordedDose}',
    );
    if (!ok || !context.mounted) return false;
  }
  final saved = await guard(
    context,
    () => store.record(group.profile.id, group.at, [
      for (final e in entries) e.medicine.id,
    ], status),
  );
  if (saved && feedback && context.mounted) {
    final verb = status == DoseStatus.taken ? group.profile.kind.recordedDose : 'pulada';
    showMessage(
      context,
      entries.length == 1
          ? '${entries.single.medicine.name}: dose $verb'
          : '${entries.length} doses ${verb}s',
      action: 'Desfazer',
      onAction: () async {
        for (final e in entries) {
          await store.undo(e.medicine.id, e.at);
        }
      },
    );
  }
  return saved;
}
