import 'package:flutter/material.dart';

import '../domain/categories.dart';
import '../state/app_store.dart';

/// Escolhe uma opção numa folha. Devolve nulo se a pessoa fechar sem escolher.
Future<T?> chooseOption<T>(
  BuildContext context, {
  required String title,
  required List<(T value, String label)> options,
  T? current,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(title, style: Theme.of(sheet).textTheme.titleLarge),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (value, label) in options)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(label),
                  trailing: value == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(sheet, value),
                ),
            ],
          ),
        ),
        SizedBox(height: 8 + MediaQuery.paddingOf(sheet).bottom),
      ],
    ),
  ),
);

/// Categorias para escolher: primeiro as criadas pela pessoa, depois as comuns.
List<String> availableCategories(AppStore store) => [
  ...store.data.categories,
  for (final c in commonCategories)
    if (!store.data.categories.contains(c)) c,
];
