import 'package:flutter/material.dart';

/// Bloco da receita dentro do cadastro. Só descreve e dispara ações; quem decide
/// o que guardar é o formulário, ao salvar.
class ReceiptSection extends StatelessWidget {
  const ReceiptSection({
    super.key,
    required this.hasReceipt,
    required this.saved,
    required this.onView,
    required this.onPick,
    required this.onRemove,
  });

  /// Há uma receita, guardada ou ainda não salva.
  final bool hasReceipt;

  /// A receita já está guardada (não é só uma escolha pendente).
  final bool saved;
  final VoidCallback onView;
  final void Function({required bool camera}) onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Receita (opcional)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (!hasReceipt) ...[
          Text(
            'Foto ou PDF. Fica guardada cifrada neste celular e não entra na galeria.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => onPick(camera: true),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Tirar foto'),
              ),
              OutlinedButton.icon(
                onPressed: () => onPick(camera: false),
                icon: const Icon(Icons.attach_file),
                label: const Text('Escolher arquivo'),
              ),
            ],
          ),
        ] else ...[
          Row(
            children: [
              Icon(Icons.attach_file, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  saved ? 'Receita anexada' : 'Receita será guardada ao salvar',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(onPressed: onView, child: const Text('Ver')),
              TextButton(
                onPressed: () => onPick(camera: true),
                child: const Text('Tirar nova foto'),
              ),
              TextButton(
                onPressed: () => onPick(camera: false),
                child: const Text('Trocar arquivo'),
              ),
              TextButton(
                onPressed: onRemove,
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                child: const Text('Remover'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
