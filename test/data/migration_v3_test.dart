// TDD: quem já tem o app (banco versão 3) não perde nada ao atualizar para a versão 4.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Esquema da versão 3, como o app instalado hoje o criou.
const _v3 = [
  '''CREATE TABLE profiles(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      color INTEGER NOT NULL)''',
  '''CREATE TABLE medicines(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      strength TEXT NOT NULL,
      unit TEXT NOT NULL,
      notes TEXT NOT NULL,
      doctor TEXT NOT NULL DEFAULT '',
      purpose TEXT NOT NULL DEFAULT '',
      track_stock INTEGER NOT NULL,
      pack_size INTEGER NOT NULL,
      lead_days INTEGER NOT NULL)''',
  '''CREATE TABLE schedules(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id INTEGER NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
      effective_from TEXT NOT NULL,
      times TEXT NOT NULL,
      kind TEXT NOT NULL,
      weekdays TEXT NOT NULL,
      every_days INTEGER NOT NULL,
      start_date TEXT NOT NULL,
      end_date TEXT,
      dose INTEGER NOT NULL CHECK(dose > 0),
      paused INTEGER NOT NULL,
      UNIQUE(medicine_id, effective_from))''',
  '''CREATE TABLE records(
      medicine_id INTEGER NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
      scheduled_at TEXT NOT NULL,
      status TEXT NOT NULL,
      dose INTEGER NOT NULL,
      recorded_at INTEGER NOT NULL,
      PRIMARY KEY(medicine_id, scheduled_at))''',
  '''CREATE TABLE stock_moves(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id INTEGER NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
      amount INTEGER NOT NULL,
      kind TEXT NOT NULL,
      created_at INTEGER NOT NULL)''',
  '''CREATE TABLE snoozes(
      profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      slot TEXT NOT NULL,
      until INTEGER NOT NULL,
      PRIMARY KEY(profile_id, slot))''',
  '''CREATE TABLE alarm_ids(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      key TEXT NOT NULL UNIQUE)''',
  '''CREATE TABLE settings(
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL)''',
];

void main() {
  sqfliteFfiInit();
  final day = DateTime(2026, 12, 2);

  test('banco da versão 3 abre na versão 4 com os dados intactos', () async {
    final dir = await Directory.systemTemp.createTemp('migra-v3');
    final path = '${dir.path}/remedios.db';
    addTearDown(() async => dir.delete(recursive: true));
    final factory = databaseFactoryFfiNoIsolate;

    // Cria o banco como o app da versão 3 criava, com um remédio já cadastrado.
    final old = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          for (final sql in _v3) {
            await db.execute(sql);
          }
        },
      ),
    );
    await old.insert('profiles', {'name': 'Ana', 'color': 0});
    await old.insert('medicines', {
      'profile_id': 1,
      'name': 'Remédio antigo',
      'strength': '10 mg',
      'unit': 'tablet',
      'notes': '',
      'doctor': 'Dra. Lia',
      'purpose': 'Pressão',
      'track_stock': 1,
      'pack_size': 3000,
      'lead_days': 5,
    });
    await old.insert('schedules', {
      'medicine_id': 1,
      'effective_from': '2026-11-01T00:00',
      'times': '480',
      'kind': 'daily',
      'weekdays': '',
      'every_days': 1,
      'start_date': '2026-11-01T00:00',
      'end_date': null,
      'dose': 100,
      'paused': 0,
    });
    await old.close();

    final repo = await Repository.open(factory: factory, path: path);
    addTearDown(repo.close);

    final s = await repo.load(now: day);
    final m = s.medicine(1)!;
    expect(m.name, 'Remédio antigo');
    expect(m.doctor, 'Dra. Lia');
    expect(m.category, '');
    expect(m.archived, isFalse);
    expect(s.versions[1]!.single.dose, 100);

    // As tabelas novas funcionam sem apagar nada do que já existia.
    await repo.addCategory('Colírio');
    await repo.setArchived(1, true);
    final after = await repo.load(now: day);
    expect(after.categories, ['Colírio']);
    expect(after.medicine(1)!.archived, isTrue);
    expect(after.profiles.single.name, 'Ana');
  });
}
