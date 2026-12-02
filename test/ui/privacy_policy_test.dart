// TDD: a política dentro do app é a mesma do site. Este teste impede que os textos divirjam.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/legal/privacy_policy.dart';
import 'package:remedios_em_dia/ui/privacy_policy_screen.dart';

void main() {
  test('as seções do app são as mesmas do documento docs/politica-de-privacidade.md', () {
    final md = File('docs/politica-de-privacidade.md').readAsLinesSync();
    final headings = [
      for (final line in md)
        if (RegExp(r'^## \d+\. ').hasMatch(line)) line.replaceFirst(RegExp(r'^## \d+\. '), ''),
    ];
    expect(privacyPolicySections.map((s) => s.title).toList(), headings);
  });

  test('a data e o contato são os do documento', () {
    final md = File('docs/politica-de-privacidade.md').readAsStringSync();
    expect(md, contains(privacyPolicyDate));
    expect(md, contains(privacyPolicyContact));
  });

  testWidgets('mostra a política com o título, o contato e as seções', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyScreen()));
    expect(find.text('Política de privacidade'), findsWidgets);
    expect(find.text('Última atualização: $privacyPolicyDate'), findsOneWidget);

    final list = find.byType(Scrollable);
    await tester.scrollUntilVisible(find.textContaining(privacyPolicyContact), 300, scrollable: list);
    expect(find.textContaining(privacyPolicyContact), findsOneWidget);

    await tester.scrollUntilVisible(find.textContaining('Limitações'), 300, scrollable: list);
    expect(find.textContaining('Limitações'), findsOneWidget);
  });
}
