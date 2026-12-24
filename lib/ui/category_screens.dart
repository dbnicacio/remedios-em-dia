import 'package:flutter/material.dart';

import '../domain/categories.dart';
import '../domain/text.dart';
import '../domain/usecases/category_usecases.dart';
import '../state/app_store.dart';
import 'widgets.dart';

/// Abre a escolha de categoria. Devolve o nome escolhido, '' para "Sem categoria",
/// ou nulo se a pessoa voltou sem escolher.
Future<String?> pickCategory(
  BuildContext context, {
  required String current,
  bool pet = false,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute(builder: (_) => CategoryPickerScreen(current: current, pet: pet)),
);

class CategoryPickerScreen extends StatefulWidget {
  const CategoryPickerScreen({super.key, required this.current, this.pet = false});
  final String current;
  final bool pet;

  @override
  State<CategoryPickerScreen> createState() => _CategoryPickerScreenState();
}

class _CategoryPickerScreenState extends State<CategoryPickerScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create(String name) async {
    final store = StoreScope.read(context);
    final navigator = Navigator.of(context);
    try {
      await store.addCategory(name);
    } on CategoryRejected catch (e) {
      if (mounted) showMessage(context, e.message);
      return;
    } on Object {
      if (mounted) showMessage(context, 'Não foi possível criar a categoria. Tente de novo.');
      return;
    }
    if (mounted) navigator.pop(cleanCategory(name));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final query = foldText(_search.text);
    bool match(String c) => query.isEmpty || foldText(c).contains(query);
    final mine = [for (final c in store.data.categories) if (match(c)) c];
    final common = [for (final c in commonCategories) if (match(c)) c];
    // Quem já criou uma categoria com o mesmo nome continua vendo só a sua.
    final ownKeys = {for (final c in store.data.categories) foldText(c)};
    final forPets = [
      if (widget.pet)
        for (final c in petCategories)
          if (match(c) && !ownKeys.contains(foldText(c))) c,
    ];
    final typed = cleanCategory(_search.text);
    final canCreate =
        typed.isNotEmpty &&
        categoryProblem(typed, [...store.data.categories, if (widget.pet) ...petCategories]) == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categoria'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CategoriesScreen()),
            ),
            child: const Text('Gerenciar'),
          ),
        ],
      ),
      body: PageList(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Buscar categoria',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 12),
          if (canCreate)
            OutlinedButton.icon(
              onPressed: () => _create(typed),
              icon: const Icon(Icons.add),
              label: Text('Criar "$typed"'),
            ),
          if (query.isEmpty || 'sem categoria'.contains(query))
            _Row(
              label: 'Sem categoria',
              selected: widget.current.isEmpty,
              onTap: () => Navigator.of(context).pop(''),
            ),
          if (mine.isNotEmpty) ...[
            _Section(title: 'Suas categorias', theme: theme),
            for (final c in mine)
              _Row(
                label: c,
                selected: c == widget.current,
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
          if (forPets.isNotEmpty) ...[
            _Section(title: 'Para pets', theme: theme),
            for (final c in forPets)
              _Row(
                label: c,
                selected: c == widget.current,
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
          if (common.isNotEmpty) ...[
            _Section(title: 'Comuns', theme: theme),
            for (final c in common)
              _Row(
                label: c,
                selected: c == widget.current,
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
          if (mine.isEmpty && forPets.isEmpty && common.isEmpty && !canCreate)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                'Nenhuma categoria com esse nome.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.theme});
  final String title;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(title, style: theme.textTheme.titleMedium),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(label),
    trailing: selected ? const Icon(Icons.check) : null,
    selected: selected,
    onTap: onTap,
  );
}

/// Renomear e apagar as categorias criadas por você. As comuns não mudam.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final mine = store.data.categories;
    return Scaffold(
      appBar: AppBar(title: const Text('Suas categorias')),
      body: PageList(
        children: [
          Text(
            'As categorias comuns já vêm no app. As suas podem ser renomeadas ou apagadas. '
            'Ao apagar, os remédios dela ficam sem categoria. Nada mais muda.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          if (mine.isEmpty)
            const EmptyState(
              title: 'Nenhuma categoria sua',
              message: 'Ao escolher uma categoria, toque em "Criar" para adicionar a sua.',
            ),
          for (final c in mine)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c),
              trailing: Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => _rename(context, store, c),
                    child: const Text('Renomear'),
                  ),
                  TextButton(
                    onPressed: () => _delete(context, store, c),
                    style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                    child: const Text('Apagar'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, AppStore store, String from) async {
    final to = await askCategoryName(context, title: 'Novo nome', initial: from);
    if (to == null || !context.mounted) return;
    try {
      await store.renameCategory(from, to);
    } on CategoryRejected catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  Future<void> _delete(BuildContext context, AppStore store, String name) async {
    final ok = await confirm(
      context,
      title: 'Apagar "$name"?',
      message: 'Os remédios dessa categoria ficam sem categoria. Eles não são apagados.',
      action: 'Apagar categoria',
      destructive: true,
    );
    if (ok && context.mounted) {
      await guard(context, () => store.deleteCategory(name));
    }
  }
}

/// Pede um nome para a categoria. Devolve nulo se cancelar.
Future<String?> askCategoryName(BuildContext context, {required String title, String initial = ''}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _CategoryNameDialog(title: title, initial: initial),
    );

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({required this.title, required this.initial});
  final String title;
  final String initial;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final store = StoreScope.read(context);
    final problem = categoryProblem(
      _controller.text,
      store.data.categories.where((c) => c != widget.initial),
    );
    if (problem != null) {
      setState(() => _error = categoryMessage(problem));
      return;
    }
    Navigator.pop(context, cleanCategory(_controller.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: maxCategoryLength,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: 'Nome da categoria', errorText: _error),
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _submit, child: const Text('Salvar')),
    ],
  );
}
