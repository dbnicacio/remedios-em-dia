import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_store.dart';
import 'widgets.dart';

/// Permissões, teste, formato e som do alarme. Cada escolha vale na hora.
class AlarmSettingsScreen extends StatelessWidget {
  const AlarmSettingsScreen({super.key});

  static const _formats = [
    (AlarmFormat.full, 'Tela cheia', 'Ocupa a tela e toca até alguém responder.'),
    (AlarmFormat.loud, 'Notificação com som contínuo',
        'Aparece no alto da tela e toca até alguém responder.'),
    (AlarmFormat.simple, 'Notificação simples', 'Aparece no alto da tela e toca uma vez.'),
  ];

  static const _sounds = [
    (AlarmSound.bell, 'Sino', null),
    (AlarmSound.beep, 'Bipe', null),
    (AlarmSound.melody, 'Melodia', null),
    (AlarmSound.vibrate, 'Só vibrar', 'Sem som. Deixe o celular perto de você.'),
  ];

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.data.settings;
    final theme = Theme.of(context);
    final permissions = store.permissions;
    final weak = s.format == AlarmFormat.simple || s.sound == AlarmSound.vibrate;

    Future<void> change(AppSettings next) => guard(context, () => store.setSettings(next));

    Future<void> ask(Future<void> Function() request) async {
      await guard(context, request);
      await store.refresh();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Alarmes')),
      body: PageList(
        children: [
          Text(
            'As mudanças do alarme valem na hora, para toda a família.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Sheet(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _PermissionRow(
                  title: 'Notificações',
                  off: 'Sem elas, nenhum lembrete aparece.',
                  granted: permissions?.notifications,
                  onFix: () => ask(store.alarms.requestNotifications),
                ),
                const Divider(indent: 56),
                _PermissionRow(
                  title: 'Horário exato',
                  off: 'Sem isso, o alarme pode atrasar.',
                  granted: permissions?.exact,
                  onFix: () => ask(store.alarms.requestExact),
                ),
                const Divider(indent: 56),
                _PermissionRow(
                  title: 'Alarme em tela cheia',
                  off: 'Sem isso, o alarme toca só como notificação.',
                  granted: permissions?.fullScreen,
                  onFix: () => ask(store.alarms.requestFullScreen),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: permissions?.canRing ?? false
                ? () async {
                    final ok = await guard(context, store.alarms.scheduleTest);
                    if (ok && context.mounted) {
                      showMessage(
                        context,
                        'O alarme toca em 10 segundos. Bloqueie o celular '
                        'para testar a tela cheia.',
                      );
                    }
                  }
                : null,
            icon: const Icon(Icons.alarm),
            label: const Text('Testar alarme'),
          ),
          const SizedBox(height: 24),
          _Group(
            title: 'Formato do alarme',
            children: [
              for (final (value, label, hint) in _formats)
                _Option<AlarmFormat>(
                  value: value,
                  selected: s.format,
                  label: label,
                  hint: hint,
                  onSelected: (v) => change(s.copyWith(format: v)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          _Group(
            title: 'Som do alarme',
            children: [
              for (final (value, label, hint) in _sounds)
                _Option<AlarmSound>(
                  value: value,
                  selected: s.sound,
                  label: label,
                  hint: hint,
                  onSelected: (v) => change(s.copyWith(sound: v)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => guard(context, () => store.alarms.previewSound(s)),
            icon: Icon(s.sound == AlarmSound.vibrate ? Icons.vibration : Icons.volume_up),
            label: Text(s.sound == AlarmSound.vibrate ? 'Testar vibração' : 'Ouvir som'),
          ),
          if (weak) ...[
            const SizedBox(height: 16),
            Notice(
              title: s.sound == AlarmSound.vibrate ? 'Só vibrar é fácil de não perceber' : 'Toca uma vez só',
              message: 'Com este ajuste, é fácil não perceber o alarme e perder uma dose.',
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'O alarme usa o volume de alarme do celular. Sem resposta, toca de novo depois de '
            '10 e 20 minutos. O lembrete de compra chega às 9h, todo dia, até a compra ser registrada.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Text(
            'Em celulares Xiaomi, Samsung, Motorola e outros, a economia de '
            'bateria pode bloquear alarmes. Se isso acontecer, deixe este app '
            'sem restrições de bateria nas configurações do Android.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text('No relógio', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          Text(
            'Se o celular está pareado com um relógio (Galaxy Watch, Wear OS), o Android costuma '
            'mostrar o alarme nele também, com os botões Tomei (Dei, no caso dos pets), Adiar e Pular. Essa cópia é feita '
            'pelo sistema, entre os seus aparelhos: o app não envia nada pela internet.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Text(
            'No Galaxy Watch, abra o app Galaxy Wearable, toque em Notificações e deixe o '
            'Remédios em Dia ligado. Depois use Testar alarme, acima: o aviso chega ao relógio '
            'em 10 segundos. O nome do remédio aparece no relógio.',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.title,
    required this.off,
    required this.granted,
    required this.onFix,
  });
  final String title;
  final String off;
  final bool? granted;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final denied = granted == false;
    return ListTile(
      minTileHeight: 64,
      leading: Icon(switch (granted) {
        null => Icons.hourglass_empty,
        true => Icons.check_circle_outline,
        false => Icons.error_outline,
      }, color: denied ? c.error : c.secondary),
      title: Text(title),
      subtitle: Text(
        granted == null
            ? 'Verificando…'
            : denied
            ? off
            : 'Permitido',
      ),
      trailing: denied
          ? TextButton(onPressed: onFix, child: const Text('Permitir'))
          : null,
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      const SizedBox(height: 8),
      Sheet(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(indent: 56),
              child,
            ],
          ],
        ),
      ),
    ],
  );
}

/// Uma opção de escolha única. O toque inteiro da linha seleciona a opção.
class _Option<T> extends StatelessWidget {
  const _Option({
    required this.value,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.hint,
  });
  final T value;
  final T selected;
  final String label;
  final String? hint;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final isOn = value == selected;
    return InkWell(
      onTap: isOn ? null : () => onSelected(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              isOn ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isOn ? Theme.of(context).colorScheme.primary : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleMedium),
                  if (hint != null) Text(hint!, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
