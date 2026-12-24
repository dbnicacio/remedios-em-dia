import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/wording.dart';
import '../state/app_store.dart';
import 'theme.dart';
import 'today_screen.dart';
import 'widgets.dart';
import '../domain/alarm_port.dart';

/// Tela do alarme. Pode aparecer sobre o bloqueio, por isso não leva a nenhuma
/// outra parte do app.
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key, required this.intent});
  final AlarmIntent intent;

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  bool _busy = false;
  bool _silenced = false;

  bool get _isTest => widget.intent.kind == 'test';

  DoseGroup? _group(AppStore store) {
    final slot = widget.intent.slot;
    if (slot == null) return null;
    for (final g in groupsBetween(
      store.data,
      slot,
      slot.add(const Duration(minutes: 1)),
    )) {
      if (g.profile.id == widget.intent.profileId) return g;
    }
    return null;
  }

  Future<void> _close() async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final alarms = StoreScope.read(context).alarms;
    try {
      if (_isTest) await alarms.cancelTest();
      // Volta para o bloqueio antes de mostrar a tela anterior.
      await alarms.finishAlarmScreen();
    } on Object catch (error) {
      debugPrint('Falha ao fechar o alarme: ${error.runtimeType}');
    }
    if (route != null && route.isActive) navigator.removeRoute(route);
  }

  Future<void> _run(Future<bool> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    final done = await job();
    if (!mounted) return;
    if (done) {
      await _close();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final group = _group(store);
    final pending = group?.pending ?? const <DoseEntry>[];
    final time = widget.intent.slot ?? store.now;
    // Com fonte grande, só o botão principal fica fixo: os outros entram na
    // rolagem, para a dose continuar à vista.
    final large = hasLargeText(context);
    final actions = _isTest || pending.isEmpty
        ? const <Widget>[]
        : _actions(store, group!, pending);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        children: [
                          Text(
                            formatTime(time),
                            style: theme.textTheme.displayMedium?.copyWith(
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isTest
                                ? 'O alarme está funcionando'
                                : pending.isEmpty
                                ? 'Nada pendente neste horário'
                                : '${group!.profile.name}, hora do remédio',
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 24),
                          if (_isTest)
                            Text(
                              'Na hora de uma dose, os remédios aparecem aqui. '
                              'Se o som estiver baixo, aumente o volume do '
                              'alarme do celular.',
                              style: theme.textTheme.bodyLarge,
                            )
                          else if (pending.isEmpty)
                            Text(
                              'As doses já foram registradas ou o horário '
                              'mudou.',
                              style: theme.textTheme.bodyLarge,
                            )
                          else
                            for (final e in pending)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: Row(
                                  children: [
                                    if (!large) ...[
                                      Pocket(
                                        unit: e.medicine.unit,
                                        color: personColor(
                                          context,
                                          group!.profile.color,
                                        ),
                                        size: 72,
                                      ),
                                      const SizedBox(width: 16),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            e.medicine.fullName,
                                            style: theme.textTheme.titleLarge,
                                          ),
                                          Text(
                                            formatDose(e.dose, e.medicine.unit),
                                            style: theme.textTheme.bodyLarge,
                                          ),
                                          if (e.medicine.notes.isNotEmpty)
                                            Text(
                                              e.medicine.notes,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: c.onSurfaceVariant,
                                                  ),
                                            ),
                                          if (pending.length > 1)
                                            Wrap(
                                              spacing: 8,
                                              children: [
                                                TextButton(
                                                  onPressed: _busy
                                                      ? null
                                                      : () => _single(
                                                          group!,
                                                          e,
                                                          DoseStatus.taken,
                                                        ),
                                                  child: Text(
                                                    group!.profile.kind.doneOnly,
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed: _busy
                                                      ? null
                                                      : () => _single(
                                                          group,
                                                          e,
                                                          DoseStatus.skipped,
                                                        ),
                                                  child: const Text('Pular'),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          if (large) ...actions.skip(1),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_isTest || pending.isEmpty)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(64),
                        ),
                        onPressed: _close,
                        child: Text(_isTest ? 'Parar teste' : 'Fechar'),
                      )
                    else if (large)
                      actions.first
                    else
                      ...actions,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _single(DoseGroup g, DoseEntry e, DoseStatus status) async {
    setState(() => _busy = true);
    await recordDoses(context, g, [e], status, feedback: false);
    if (mounted) setState(() => _busy = false);
  }

  List<Widget> _actions(
    AppStore store,
    DoseGroup group,
    List<DoseEntry> pending,
  ) {
    const gap = SizedBox(height: 12);
    return [
      FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(72),
          textStyle: Theme.of(context).textTheme.titleLarge,
        ),
        onPressed: _busy
            ? null
            : () => _run(
                () => recordDoses(
                  context,
                  group,
                  pending,
                  DoseStatus.taken,
                  feedback: false,
                ),
              ),
        child: Text(
          pending.length == 1
              ? group.profile.kind.done
              : group.profile.kind.doneAll(pending.length),
        ),
      ),
      gap,
      OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: _busy
            ? null
            : () => _run(
                () => guard(
                  context,
                  () => store.snooze(group.profile.id, group.at),
                ),
              ),
        child: const Text('Adiar 10 min'),
      ),
      gap,
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton.icon(
            onPressed: _busy || _silenced
                ? null
                : () async {
                    await store.silence(group.profile.id, group.at);
                    if (mounted) setState(() => _silenced = true);
                  },
            icon: const Icon(Icons.volume_off_outlined),
            label: Text(_silenced ? 'Som desligado' : 'Desligar som'),
          ),
          if (pending.length == 1)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => recordDoses(
                        context,
                        group,
                        pending,
                        DoseStatus.skipped,
                        feedback: false,
                      ),
                    ),
              child: const Text('Pular dose'),
            ),
        ],
      ),
    ];
  }
}
