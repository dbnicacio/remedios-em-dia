import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/treatment.dart';
import '../domain/wording.dart';
import '../state/app_store.dart';
import 'theme.dart';
import 'widgets.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(store.data.profiles.hasPets ? 'Família e pets' : 'Família'),
      ),
      body: PageList(
        children: [
          Sheet(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final p in store.data.profiles) ...[
                  _PersonRow(profile: p),
                  const Divider(indent: 56),
                ],
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.person_add_alt),
                  title: const Text('Adicionar pessoa'),
                  onTap: () => _editPerson(context),
                ),
                const Divider(indent: 56),
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.pets),
                  title: const Text('Adicionar pet'),
                  onTap: () => _editPerson(context, kind: ProfileKind.pet),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mine = store.data.medicines.where((m) => m.profileId == profile.id).length;
    // Só os em uso aparecem no resumo; os encerrados ficam na tela Remédios.
    final active = treatmentEntries(store.data, store.now, ended: false)
        .where((e) => e.profile.id == profile.id)
        .length;
    return ListTile(
      minTileHeight: 64,
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: Icon(profileIcon(profile.kind), color: personColor(context, profile.color)),
      title: Text(profile.name),
      subtitle: Text(
        active == 0 ? 'Nenhum remédio em uso' : plural(active, 'remédio em uso', 'remédios em uso'),
      ),
      onTap: () => _editPerson(context, profile: profile),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opções de ${profile.name}',
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Editar')),
          PopupMenuItem(value: 'delete', child: Text('Excluir')),
        ],
        onSelected: (value) async {
          if (value == 'edit') return _editPerson(context, profile: profile);
          final ok = await confirm(
            context,
            title: 'Excluir ${profile.name}?',
            message: mine == 0
                ? '${profile.kind.isPet ? 'Este pet' : 'Esta pessoa'} sai da lista.'
                : 'Também serão apagados ${plural(mine, 'remédio', 'remédios')}'
                      ', com alarmes, doses registradas e estoque.',
            action: 'Excluir',
            destructive: true,
          );
          if (ok && context.mounted) {
            await guard(context, () => store.deleteProfile(profile.id));
          }
        },
      ),
    );
  }
}

/// [kind] só vale no cadastro; na edição, o tipo é o que o perfil já tem.
Future<void> _editPerson(
  BuildContext context, {
  Profile? profile,
  ProfileKind kind = ProfileKind.person,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PersonSheet(profile: profile, kind: profile?.kind ?? kind),
    );

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({this.profile, required this.kind});
  final Profile? profile;
  final ProfileKind kind;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  late final _name = TextEditingController(text: widget.profile?.name);
  late int _color;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _color =
        widget.profile?.color ??
        StoreScope.read(context).data.profiles.length % personColorNames.length;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final store = StoreScope.read(context);
    final repeated = store.data.profiles.any(
      (p) =>
          p.id != widget.profile?.id &&
          p.name.toLowerCase() == name.toLowerCase(),
    );
    setState(() {
      // Nomes iguais deixariam os alarmes ambíguos.
      _error = name.isEmpty
          ? 'Digite o nome ${widget.kind.isPet ? 'do pet' : 'da pessoa'}.'
          : repeated
          ? 'Já existe alguém com este nome. Inclua um sobrenome ou apelido.'
          : null;
    });
    if (_error != null) return;
    final navigator = Navigator.of(context);
    final old = widget.profile;
    setState(() => _saving = true);
    final saved = await guard(
      context,
      () => old == null
          ? store.addProfile(name, _color, kind: widget.kind)
          : store.updateProfile(
              Profile(id: old.id, name: name, color: _color, kind: old.kind),
            ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        sheetBottomPadding(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.profile == null ? 'Adicionar' : 'Editar'} ${widget.kind.isPet ? 'pet' : 'pessoa'}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Nome',
              errorText: _error,
              counterText: '',
            ),
          ),
          const SizedBox(height: 16),
          Text('Cor', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (i, name) in personColorNames.indexed)
                ChoiceChip(
                  avatar: Icon(Icons.circle, color: personColor(context, i)),
                  showCheckmark: false,
                  label: Text(name),
                  selected: _color == i,
                  onSelected: (_) => setState(() => _color = i),
                ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(widget.kind.isPet ? 'Salvar pet' : 'Salvar pessoa'),
          ),
        ],
      ),
    );
  }
}
