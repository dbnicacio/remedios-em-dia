import 'package:flutter/material.dart';

import '../state/app_store.dart';
import 'transfer_flow.dart';
import 'widgets.dart';

/// Troca de celular e exclusão de tudo.
class DataScreen extends StatelessWidget {
  const DataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Seus dados')),
      body: PageList(
        children: [
          Text(
            'Os dados ficam só neste celular. O backup automático do Android está '
            'desligado, então não vão para a nuvem. Se o app for desinstalado, eles '
            'serão perdidos.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text('Trocar de celular', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          Text(
            'Leve pessoas, pets, remédios, histórico e configurações para o celular novo. '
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
            'Apaga pessoas, pets, remédios, histórico, estoque e configurações deste celular. '
            'Não tem como desfazer.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
            onPressed: () => _confirmReset(context, store),
            child: const Text('Apagar todos os dados'),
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
        'Pessoas, pets, remédios, histórico, estoque e configurações serão apagados deste '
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
