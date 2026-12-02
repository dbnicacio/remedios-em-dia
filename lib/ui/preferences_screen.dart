import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_store.dart';
import 'transfer_flow.dart';
import 'about_screen.dart';
import 'widgets.dart';

/// Configurações do alarme e do tema, igual ao protótipo. Cada escolha vale na hora.
class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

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

  static const _themes = [
    (AppTheme.system, 'Igual ao celular', 'Acompanha o tema do aparelho.'),
    (AppTheme.light, 'Claro', null),
    (AppTheme.dark, 'Escuro', null),
  ];

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.data.settings;
    final theme = Theme.of(context);
    final weak = s.format == AlarmFormat.simple || s.sound == AlarmSound.vibrate;

    Future<void> change(AppSettings next) => guard(context, () => store.setSettings(next));

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: PageList(
        children: [
          Text(
            'As mudanças do alarme valem na hora, para toda a família.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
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
          _Group(
            title: 'Tema',
            children: [
              for (final (value, label, hint) in _themes)
                _Option<AppTheme>(
                  value: value,
                  selected: s.theme,
                  label: label,
                  hint: hint,
                  onSelected: (v) => change(s.copyWith(theme: v)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Sem resposta, o alarme toca de novo depois de 10 e 20 minutos. O lembrete de '
            'compra chega às 9h, todo dia, até a compra ser registrada.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text('Trocar de celular', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          Text(
            'Leve pessoas, remédios, histórico e configurações para o celular novo. '
            'O arquivo contém dados de saúde: não compartilhe e apague as cópias depois.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => exportFlow(context, store),
            child: const Text('Exportar dados'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => importFlow(context, store),
            child: const Text('Importar dados'),
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text('Apagar tudo', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          Text(
            'Apaga pessoas, remédios, histórico, estoque e configurações deste celular. '
            'Não tem como desfazer.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
            onPressed: () => _confirmReset(context, store),
            child: const Text('Apagar todos os dados'),
          ),
          const SizedBox(height: 32),
          Sheet(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Sobre o app'),
              subtitle: const Text('Versão, seus dados, LGPD e licença'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pede confirmação explícita. Só depois do "Apagar tudo" os dados são removidos.
Future<void> _confirmReset(BuildContext context, AppStore store) async {
  final navigator = Navigator.of(context);
  final error = Theme.of(context).colorScheme.error;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Apagar todos os dados?'),
      content: const Text(
        'Pessoas, remédios, histórico, estoque e configurações serão apagados deste '
        'celular. Não tem como desfazer. Se quiser guardar uma cópia, exporte antes.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: error),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Apagar tudo'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final done = await guard(context, store.resetAll);
  if (done) navigator.popUntil((route) => route.isFirst);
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
