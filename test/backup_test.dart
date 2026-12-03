// Troca de celular: o app lê os arquivos gerados pelo protótipo HTML.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/backup.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';

const _senha = 'Café da manhã 8';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

Map<String, dynamic> _json(String text) => jsonDecode(text) as Map<String, dynamic>;

void main() {
  test('lê um arquivo sem senha gerado pelo protótipo', () async {
    final r = await decodeBackup(_fixture('prototipo-sem-senha.json'));
    expect(r.snapshot.profiles.map((p) => p.name), containsAll(['Ana', 'João']));
    expect(r.snapshot.medicines, isNotEmpty);
    // O arquivo de exemplo foi salvo com "notificação com som contínuo".
    expect(r.snapshot.settings.format, AlarmFormat.loud);
    expect(r.snapshot.settings.sound, AlarmSound.melody);
    expect(r.skippedHistory, greaterThanOrEqualTo(0));
    expect(r.exportedAt, matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$')));
  });

  test('lê um arquivo com senha gerado pelo protótipo', () async {
    final r = await decodeBackup(_fixture('prototipo-com-senha.json'), password: _senha);
    expect(r.snapshot.profiles, isNotEmpty);
    expect(r.snapshot.medicines, isNotEmpty);
  });

  test('arquivo protegido sem senha pede a senha', () async {
    await expectLater(
      decodeBackup(_fixture('prototipo-com-senha.json')),
      throwsA(isA<PasswordRequired>()),
    );
  });

  test('senha errada não abre e não diz qual parte falhou', () async {
    await expectLater(
      decodeBackup(_fixture('prototipo-com-senha.json'), password: 'senha errada 1'),
      throwsA(isA<BackupFailure>().having((e) => e.message, 'mensagem', contains('Senha incorreta'))),
    );
  });

  test('um byte alterado no arquivo protegido é recusado', () async {
    final root = _json(_fixture('prototipo-com-senha.json'));
    final enc = root['encrypted'] as Map<String, dynamic>;
    final bytes = base64Decode(enc['data'] as String);
    bytes[bytes.length ~/ 2] ^= 1;
    enc['data'] = base64Encode(bytes);
    await expectLater(
      decodeBackup(jsonEncode(root), password: _senha),
      throwsA(isA<BackupFailure>()),
    );
  });

  test('ida e volta: exporta com senha e lê de novo, sem perder nada', () async {
    final original = await decodeBackup(_fixture('prototipo-sem-senha.json'));
    final now = DateTime(2026, 12, 1, 14, 0);
    final text = await encodeBackup(original.snapshot, now, password: 'senha-de-teste-1');
    expect(text, isNot(contains('Ana')), reason: 'o nome não pode aparecer em claro');
    expect(text, isNot(contains('Remédio')), reason: 'remédios não podem aparecer em claro');

    final back = await decodeBackup(text, password: 'senha-de-teste-1');
    expect(back.snapshot.profiles.map((p) => p.name).toList(),
        original.snapshot.profiles.map((p) => p.name).toList());
    expect(back.snapshot.medicines.map((m) => m.fullName).toList(),
        original.snapshot.medicines.map((m) => m.fullName).toList());
    expect(back.snapshot.stock, original.snapshot.stock);
    expect(back.snapshot.settings.format, original.snapshot.settings.format);
  });

  test('exportação sem senha é texto legível com o formato do protótipo', () async {
    final original = await decodeBackup(_fixture('prototipo-sem-senha.json'));
    final text = await encodeBackup(original.snapshot, DateTime(2026, 12, 1, 14, 0));
    final root = _json(text);
    expect(root['app'], 'remedios-em-dia');
    expect(root['version'], 1);
    expect(root.containsKey('encrypted'), isFalse);
    final data = root['data'] as Map<String, dynamic>;
    expect(data.keys, containsAll(['people', 'meds', 'records', 'snoozed', 'history', 'settings', 'date', 'now', 'next']));
  });

  test('senha curta é recusada na exportação', () async {
    final original = await decodeBackup(_fixture('prototipo-sem-senha.json'));
    await expectLater(
      encodeBackup(original.snapshot, DateTime(2026, 12, 1), password: '1234567'),
      throwsA(isA<BackupFailure>()),
    );
  });

  group('remédio sem controle de estoque', () {
    // Uma dose tomada deixa o saldo negativo em quem não controla estoque.
    Snapshot semEstoque(Snapshot s) => Snapshot(
      profiles: s.profiles,
      medicines: [for (final m in s.medicines) m.copyWith(trackStock: false, packSize: 0)],
      versions: s.versions,
      records: s.records,
      stock: {for (final m in s.medicines) m.id: -100},
      settings: s.settings,
      categories: s.categories,
    );

    test('o arquivo exportado abre e continua sem controle de estoque', () async {
      final original = await decodeBackup(_fixture('prototipo-sem-senha.json'));
      final text = await encodeBackup(semEstoque(original.snapshot), DateTime(2026, 12, 1, 14, 0));
      final back = await decodeBackup(text);
      expect(back.snapshot.medicines.map((m) => m.trackStock), everyElement(isFalse));
      expect(back.snapshot.stock.values, everyElement(0));
    });

    test('abre arquivo já exportado pelas versões 1.0.x, com estoque negativo', () async {
      final root = _json(_fixture('prototipo-sem-senha.json'));
      for (final m in (root['data'] as Map<String, dynamic>)['meds'] as List) {
        (m as Map<String, dynamic>)
          ..['stock'] = -100
          ..['pack'] = 0
          ..remove('tracked');
      }
      final back = await decodeBackup(jsonEncode(root));
      expect(back.snapshot.medicines.map((m) => m.trackStock), everyElement(isFalse));
      expect(back.snapshot.stock.values, everyElement(0));
    });
  });

  group('arquivos recusados, sem alterar nada', () {
    final cases = <String, String>{
      'texto que não é JSON': 'oi',
      'de outro app': '{"app":"outro","version":1}',
      'versão mais nova': '{"app":"remedios-em-dia","version":2,"data":{}}',
      'sem dados': '{"app":"remedios-em-dia","version":1,"exportedAt":"2026-12-01T14:00"}',
    };
    for (final e in cases.entries) {
      test(e.key, () async {
        await expectLater(decodeBackup(e.value), throwsA(isA<BackupFailure>()));
      });
    }

    test('data inexistente (31 de fevereiro)', () async {
      final root = _json(_fixture('prototipo-sem-senha.json'));
      (root['data'] as Map<String, dynamic>)['date'] = '2026-02-31';
      await expectLater(decodeBackup(jsonEncode(root)), throwsA(isA<BackupFailure>()));
    });

    test('horário inválido', () async {
      final root = _json(_fixture('prototipo-sem-senha.json'));
      final meds = (root['data'] as Map<String, dynamic>)['meds'] as List;
      (meds.first as Map<String, dynamic>)['times'] = ['25:00'];
      await expectLater(decodeBackup(jsonEncode(root)), throwsA(isA<BackupFailure>()));
    });

    test('remédio apontando para pessoa que não existe', () async {
      final root = _json(_fixture('prototipo-sem-senha.json'));
      final meds = (root['data'] as Map<String, dynamic>)['meds'] as List;
      (meds.first as Map<String, dynamic>)['person'] = 999;
      await expectLater(decodeBackup(jsonEncode(root)), throwsA(isA<BackupFailure>()));
    });

    test('unidade desconhecida', () async {
      final root = _json(_fixture('prototipo-sem-senha.json'));
      final meds = (root['data'] as Map<String, dynamic>)['meds'] as List;
      (meds.first as Map<String, dynamic>)['unit'] = '<script>';
      await expectLater(decodeBackup(jsonEncode(root)), throwsA(isA<BackupFailure>()));
    });
  });
}
