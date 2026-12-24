import 'package:flutter/material.dart';

import '../domain/alarm_port.dart';
import '../domain/wording.dart';
import '../domain/models.dart';
import '../state/app_store.dart';
import 'about_screen.dart';
import 'alarm_settings_screen.dart';
import 'choices.dart';
import 'data_screen.dart';
import 'family_screen.dart';
import 'widgets.dart';

const _themeNames = {
  AppTheme.system: 'Igual ao celular',
  AppTheme.light: 'Claro',
  AppTheme.dark: 'Escuro',
};

/// Falta alguma permissão que o alarme usa. Nulo (ainda verificando) não avisa.
bool alarmNeedsAttention(AlarmPermissions? p) =>
    p != null && !(p.canRing && p.fullScreen);

/// Menu de ajustes: cada assunto abre a própria tela.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final settings = store.data.settings;
    final warn = alarmNeedsAttention(store.permissions);

    void open(Widget screen) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );

    Future<void> chooseTheme() async {
      final theme = await chooseOption<AppTheme>(
        context,
        title: 'Tema',
        options: [for (final e in _themeNames.entries) (e.key, e.value)],
        current: settings.theme,
      );
      if (theme == null || !context.mounted) return;
      await guard(
        context,
        () => store.setSettings(store.data.settings.copyWith(theme: theme)),
      );
    }

    Widget group(List<Widget> rows) => Sheet(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(indent: 56),
            row,
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: PageList(
        children: [
          group([
            _MenuRow(
              icon: Icons.people_outline,
              title: store.data.profiles.hasPets ? 'Família e pets' : 'Família',
              subtitle: describeProfiles(store.data.profiles),
              onTap: () => open(const FamilyScreen()),
            ),
            _MenuRow(
              icon: warn ? Icons.error_outline : Icons.alarm,
              color: warn ? colors.error : null,
              title: 'Alarmes',
              subtitle: warn ? 'Falta uma permissão' : 'Formato, som e teste',
              onTap: () => open(const AlarmSettingsScreen()),
            ),
            _MenuRow(
              icon: Icons.brightness_6_outlined,
              title: 'Tema',
              subtitle: _themeNames[settings.theme]!,
              onTap: chooseTheme,
            ),
          ]),
          const SizedBox(height: 16),
          group([
            _MenuRow(
              icon: Icons.phonelink_setup,
              title: 'Seus dados',
              subtitle: 'Trocar de celular ou apagar tudo',
              onTap: () => open(const DataScreen()),
            ),
            _MenuRow(
              icon: Icons.info_outline,
              title: 'Sobre o app',
              subtitle: 'Versão, privacidade, LGPD e licença',
              onTap: () => open(const AboutScreen()),
            ),
          ]),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 64,
    leading: Icon(icon, color: color),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
