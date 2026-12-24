// Pets não podem quebrar quem já usa o app: o banco é atualizado sem mexer nos
// dados, e o arquivo de troca só muda de versão quando o app antigo leria errado.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/backup.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _agora = DateTime(2026, 12, 1, 14, 0);
const _senha = 'senha-de-teste-1';

Snapshot _snap({
  ProfileKind tipo = ProfileKind.person,
  RepeatKind repeticao = RepeatKind.daily,
  bool pausado = false,
  String categoria = '',
  List<String> minhas = const [],
}) => Snapshot(
  profiles: [Profile(id: 1, name: 'Rex', color: 2, kind: tipo)],
  medicines: [
    Medicine(id: 1, profileId: 1, name: 'Remédio', category: categoria),
  ],
  categories: minhas,
  versions: {
    1: [
      ScheduleVersion(
        medicineId: 1,
        effectiveFrom: DateTime(2026, 11, 1),
        startDate: DateTime(2026, 11, 1),
        times: const [480],
        dose: 100,
        kind: repeticao,
        everyDays: repeticao == RepeatKind.interval ? 30 : 1,
        paused: pausado,
      ),
    ],
  },
);

Future<Map<String, dynamic>> _arquivo(Snapshot s, {String? senha}) async =>
    jsonDecode(await encodeBackup(s, _agora, password: senha))
        as Map<String, dynamic>;

void main() {
  group('versão do arquivo', () {
    test('sem nada de novo continua na versão 1', () async {
      final root = await _arquivo(_snap());
      expect(root['version'], 1);
      final pessoa = ((root['data'] as Map)['people'] as List).single as Map;
      expect(pessoa.containsKey('kind'), isFalse);
    });

    test('o que o app antigo leria errado vai na versão 2', () async {
      final casos = {
        'pet': _snap(tipo: ProfileKind.pet),
        'intervalo': _snap(repeticao: RepeatKind.interval),
        'pausado': _snap(pausado: true),
        'categoria de pet': _snap(categoria: 'Vermífugo'),
      };
      for (final c in casos.entries) {
        expect((await _arquivo(c.value))['version'], 2, reason: c.key);
      }
    });

    test('categoria criada pela pessoa com nome de pet continua valendo', () async {
      final s = _snap(categoria: 'Vermífugo', minhas: const ['Vermífugo']);
      expect((await _arquivo(s))['version'], 1);
      final r = await decodeBackup(await encodeBackup(s, _agora));
      expect(r.snapshot.categories, ['Vermífugo']);
      expect(r.snapshot.medicines.single.category, 'Vermífugo');
    });

    test('pet vai e volta, com e sem senha', () async {
      for (final senha in [null, _senha]) {
        final texto = await encodeBackup(
          _snap(tipo: ProfileKind.pet, categoria: 'Vermífugo'),
          _agora,
          password: senha,
        );
        final r = await decodeBackup(texto, password: senha);
        expect(r.snapshot.profiles.single.kind, ProfileKind.pet);
        expect(r.snapshot.medicines.single.category, 'Vermífugo');
      }
    });

    test('tipo desconhecido é recusado', () async {
      final root = await _arquivo(_snap(tipo: ProfileKind.pet));
      (((root['data'] as Map)['people'] as List).single as Map)['kind'] = 'x';
      await expectLater(
        decodeBackup(jsonEncode(root)),
        throwsA(isA<BackupFailure>()),
      );
    });
  });

  test('banco da versão 4 vira 5 com todos os perfis como pessoa', () async {
    sqfliteFfiInit();
    final factory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('migra-v4');
    final path = '${dir.path}/remedios.db';
    addTearDown(() => dir.delete(recursive: true));

    // Volta um banco novo ao formato da versão 4: sem a coluna do tipo.
    final novo = await Repository.open(factory: factory, path: path);
    await novo.addProfile('Ana', 3);
    await novo.close();
    final db = await factory.openDatabase(path);
    await db.execute('ALTER TABLE profiles DROP COLUMN kind');
    await db.setVersion(4);
    await db.close();

    final repo = await Repository.open(factory: factory, path: path);
    addTearDown(repo.close);
    final ana = (await repo.load(now: _agora)).profiles.single;
    expect((ana.name, ana.color, ana.kind), ('Ana', 3, ProfileKind.person));

    final id = await repo.addProfile('Rex', 1, kind: ProfileKind.pet);
    // Editar nome e cor não transforma o pet em pessoa.
    await repo.updateProfile(Profile(id: id, name: 'Rex II', color: 2));
    final rex = (await repo.load(now: _agora)).profile(id)!;
    expect((rex.name, rex.kind), ('Rex II', ProfileKind.pet));
  });
}
