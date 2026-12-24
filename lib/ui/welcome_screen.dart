import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/wording.dart';
import '../state/app_store.dart';
import 'transfer_flow.dart';
import 'widgets.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _name = TextEditingController();
  String? _error;
  bool _saving = false;
  ProfileKind _kind = ProfileKind.person;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Digite o nome de quem vai tomar os remédios.');
      return;
    }
    setState(() => _saving = true);
    await guard(context, () => StoreScope.read(context).addProfile(name, 0, kind: _kind));
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: PageList(
          children: [
            const SizedBox(height: 32),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final unit in [
                  DoseUnit.tablet,
                  DoseUnit.capsule,
                  DoseUnit.drop,
                  DoseUnit.tablet,
                ])
                  Pocket(unit: unit, color: c.primary, size: 64),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              'Quem vai tomar os remédios?',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              _kind.isPet
                  ? 'Comece por um pet. Depois você pode incluir outros pets e pessoas.'
                  : 'Comece por uma pessoa. Depois você pode incluir o resto da '
                        'família e os pets.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final (kind, label) in const [
                  (ProfileKind.person, 'Pessoa'),
                  (ProfileKind.pet, 'Pet'),
                ])
                  ChoiceChip(
                    avatar: Icon(profileIcon(kind)),
                    showCheckmark: false,
                    label: Text(label),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'Nome',
                errorText: _error,
                counterText: '',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _start(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _start,
              child: const Text('Continuar'),
            ),
            const SizedBox(height: 32),
            Text(
              'Já usava o app em outro celular?',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () => importFlow(context, StoreScope.read(context)),
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Importar dados'),
            ),
            const SizedBox(height: 24),
            Text(
              'Os dados ficam só neste celular.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: c.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Este app ajuda a lembrar. Ele não indica remédios nem doses: siga sempre a '
              'orientação do ${_kind.isPet ? 'veterinário' : 'médico'} e faça consultas regulares.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
