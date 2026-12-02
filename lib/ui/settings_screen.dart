import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/treatment.dart';
import '../domain/models.dart';
import '../state/app_store.dart';
import 'theme.dart';
import 'about_screen.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final permissions = store.permissions;

    Future<void> ask(Future<void> Function() request) async {
      await guard(context, request);
      await store.refresh();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Família')),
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
              ],
            ),
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text(
              'Alarmes neste celular',
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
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
          Text(
            'O alarme usa o volume de alarme do celular. Toca no horário e '
            'repete depois de 10 e 20 minutos se a dose não for registrada.',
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
          Text(
            'Os dados ficam só neste celular. O backup automático do Android está '
            'desligado, então não vão para a nuvem. Se o app for desinstalado, eles '
            'serão perdidos.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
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
      leading: Icon(Icons.person, color: personColor(context, profile.color)),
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
                ? 'Esta pessoa sai da lista.'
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

Future<void> _editPerson(BuildContext context, {Profile? profile}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PersonSheet(profile: profile),
    );

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({this.profile});
  final Profile? profile;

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
          ? 'Digite o nome da pessoa.'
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
          ? store.addProfile(name, _color)
          : store.updateProfile(Profile(id: old.id, name: name, color: _color)),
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
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.profile == null ? 'Adicionar pessoa' : 'Editar pessoa',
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
            child: const Text('Salvar pessoa'),
          ),
        ],
      ),
    );
  }
}
