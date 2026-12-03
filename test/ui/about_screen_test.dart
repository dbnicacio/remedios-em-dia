// TDD: a tela Sobre mostra a versão do app e as garantias sobre os dados.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:remedios_em_dia/ui/about_screen.dart';

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Remédios em Dia',
      packageName: 'br.eng.nicacio.app.remediosemdia',
      version: '1.0.0',
      buildNumber: '7',
      buildSignature: '',
      installerStore: null,
    );
  });

  testWidgets('mostra a versão e o aviso de que nenhum dado é enviado', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    // A lista é preguiçosa: cada item precisa ser rolado até aparecer.
    final list = find.byType(Scrollable);
    Future<void> reveal(String text) async {
      await tester.scrollUntilVisible(find.textContaining(text), 300, scrollable: list);
    }

    expect(find.text('Versão 1.0.0 (7)'), findsOneWidget);
    await reveal('Nenhum dado é enviado');
    expect(find.textContaining('Nenhum dado é enviado'), findsOneWidget);
    await reveal('Lei 13.709/2018');
    expect(find.textContaining('Lei 13.709/2018'), findsOneWidget);
    await reveal('Política de privacidade completa');
    expect(find.text('Política de privacidade completa'), findsOneWidget);
    await reveal('Licenças de terceiros');
    expect(find.text('Licenças de terceiros'), findsOneWidget);
  });
}
