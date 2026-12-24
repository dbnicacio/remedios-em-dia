import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_info.dart';
import 'privacy_policy_screen.dart';
import 'widgets.dart';

/// Sobre o app: o que ele faz, o que acontece com os dados, a base legal da
/// LGPD, como foi feito, a licença e os créditos.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sobre o app')),
      body: PageList(
        children: [
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) {
              final info = snap.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Remédios em Dia', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    info == null
                        ? 'Versão'
                        : 'Versão ${info.version} (${info.buildNumber})',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          _Section(
            title: 'O que é',
            children: [
              const _Text(
                'Lembra os horários dos remédios de cada pessoa da família e dos pets e registra as '
                'doses tomadas. Não indica remédio nem dose: siga a receita e a orientação '
                'do médico ou do veterinário.',
              ),
            ],
          ),
          _Section(
            title: 'Seus dados',
            children: [
              const _Bullet('Tudo fica neste celular. Não há conta, login nem servidor do app.'),
              const _Bullet('Nenhum dado é enviado. O app não pede acesso à internet.'),
              const _Bullet(
                'Um arquivo só sai do celular se você tocar em Exportar, para trocar de aparelho.',
              ),
              const _Bullet(
                'As receitas anexadas ficam cifradas (AES-256). A chave fica no armazenamento '
                'seguro deste celular.',
              ),
              const _Bullet(
                'O backup automático do Android está desligado. Os dados não vão para a nuvem.',
              ),
              const _Bullet(
                'Apagar tudo remove pessoas, pets, remédios, histórico, receitas e configurações.',
              ),
            ],
          ),
          _Section(
            title: 'LGPD',
            children: [
              const _Text(
                'Dados de saúde são dados sensíveis pela Lei Geral de Proteção de Dados '
                '(Lei 13.709/2018, art. 5º, II). Por isso o app foi feito assim:',
              ),
              const SizedBox(height: 8),
              const _Bullet(
                'Os dados ficam só no seu aparelho, sem envio a terceiros e sem compartilhamento.',
              ),
              const _Bullet(
                'Pedimos só o necessário: nome, dose e horários. Os demais campos são opcionais.',
              ),
              const _Bullet(
                'Você pode ver, corrigir, exportar e apagar os dados quando quiser.',
              ),
              const _Bullet(
                'Os dados não são usados para publicidade, perfil nem análise de uso.',
              ),
              const SizedBox(height: 8),
              const _Text(
                'Quem cadastra dados de outra pessoa, como um familiar, deve ter a ciência dela. '
                'Esta tela descreve o funcionamento do app. Não é parecer jurídico.',
              ),
            ],
          ),
          _Section(
            title: 'Como foi feito',
            children: [
              const _Text(
                'Flutter (Dart) para Android, com banco de dados SQLite local e alarmes do '
                'próprio sistema. A fonte é a Atkinson Hyperlegible Next, desenhada para '
                'facilitar a leitura.',
              ),
            ],
          ),
          _Section(
            title: 'Código aberto',
            children: [
              const _Text(
                'Este app é distribuído sob a licença $appLicense. O texto completo está no '
                'arquivo LICENSE do projeto.',
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                ),
                child: const Text('Política de privacidade completa'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Remédios em Dia',
                ),
                child: const Text('Licenças de terceiros'),
              ),
            ],
          ),
          _Section(
            title: 'Créditos',
            children: [const _Text('Criado por $appAuthor.')],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

class _Text extends StatelessWidget {
  const _Text(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: Theme.of(context).textTheme.bodyMedium);
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6, right: 10),
          child: CircleAvatar(radius: 3),
        ),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ],
    ),
  );
}
