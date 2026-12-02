// TDD: a tela Sobre afirma que nenhum dado sai do celular. Este teste impede que um
// pacote de rede ou de análise seja adicionado sem que isso apareça aqui.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _forbidden = [
  'package:http/',
  'package:dio/',
  'package:firebase',
  'package:sentry',
  'package:crashlytics',
  'package:mixpanel',
  'package:amplitude',
  'HttpClient(',
  'WebSocket.connect',
  'Socket(',
];

void main() {
  test('nenhum arquivo do app usa rede, análise ou relatório de falhas', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync();
      for (final token in _forbidden) {
        if (text.contains(token)) offenders.add('${file.path}: $token');
      }
    }
    expect(offenders, isEmpty);
  });

  test('o pubspec não declara pacotes de rede ou análise', () {
    final text = File('pubspec.yaml').readAsStringSync();
    for (final name in ['http:', 'dio:', 'firebase', 'sentry', 'analytics']) {
      expect(text.contains(name), isFalse, reason: 'pacote proibido: $name');
    }
  });

  test('o manifesto principal não pede permissão de internet', () {
    final text = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(text.contains('android.permission.INTERNET'), isFalse);
  });
}
