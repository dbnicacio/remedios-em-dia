import 'package:flutter/material.dart';

import '../legal/privacy_policy.dart';
import 'widgets.dart';

/// Política de privacidade dentro do app, para quem não tem acesso à internet.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium;
    final muted = theme.textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: const Text('Política de privacidade')),
      body: PageList(
        children: [
          Text('Última atualização: $privacyPolicyDate', style: muted),
          const SizedBox(height: 12),
          Text(
            'Esta política explica quais dados o app trata, onde ficam guardados e quais são os seus '
            'direitos. Ela foi escrita para cumprir a Lei Geral de Proteção de Dados (Lei 13.709/2018).',
            style: body,
          ),
          for (final (i, section) in privacyPolicySections.indexed) ...[
            Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 8),
              child: Semantics(
                header: true,
                child: Text('${i + 1}. ${section.title}', style: theme.textTheme.titleLarge),
              ),
            ),
            for (final block in section.blocks) _render(block, body),
          ],
          const SizedBox(height: 24),
          Text(
            'Dúvidas: $privacyPolicyContact',
            style: body?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _render(PolicyBlock block, TextStyle? style) => switch (block) {
    PolicyText(:final text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text, style: style),
    ),
    PolicyBullets(:final items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8, right: 10),
                  child: CircleAvatar(radius: 3),
                ),
                Expanded(child: Text(item, style: style)),
              ],
            ),
          ),
      ],
    ),
    PolicyTable(:final rows) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (permission, use) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text.rich(
                TextSpan(
                  style: style,
                  children: [
                    TextSpan(text: '$permission: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(text: use),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  };
}
