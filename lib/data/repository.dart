import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/backup_result.dart';
import '../domain/models.dart';
import '../domain/ports.dart';
import '../domain/receipt_rules.dart';
import '../domain/schedule.dart';

/// Único ponto de acesso ao banco. É usado pela tela e pelo processo que
/// responde às notificações, por isso toda gravação é atômica.
class Repository implements AppRepository {
  Repository(this._db);

  final Database _db;

  static Future<Repository> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? databaseFactory;
    final file = path ?? p.join(await f.getDatabasesPath(), 'remedios.db');
    final db = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final batch = db.batch();
          for (final sql in [..._schema, _settingsTable, _v5Profiles]) {
            batch.execute(sql);
          }
          await batch.commit(noResult: true);
        },
        onUpgrade: (db, oldVersion, _) async {
          // Versão 1 não tinha configurações: cria a tabela sem tocar nos dados.
          if (oldVersion < 2) await db.execute(_settingsTable);
          // Versão 3: médico e finalidade. Dados antigos ficam com texto vazio.
          if (oldVersion < 3) {
            await db.execute("ALTER TABLE medicines ADD COLUMN doctor TEXT NOT NULL DEFAULT ''");
            await db.execute("ALTER TABLE medicines ADD COLUMN purpose TEXT NOT NULL DEFAULT ''");
          }
          // Versão 4: categoria, encerrado à mão, categorias criadas e receitas.
          if (oldVersion < 4) {
            for (final sql in _v4Statements) {
              await db.execute(sql);
            }
          }
          // Versão 5: pets. Quem já existe continua sendo pessoa.
          if (oldVersion < 5) await db.execute(_v5Profiles);
        },
      ),
    );
    return Repository(db);
  }

  Future<void> close() => _db.close();

  static const _v5Profiles =
      "ALTER TABLE profiles ADD COLUMN kind TEXT NOT NULL DEFAULT 'person'";

  static const _settingsTable = '''CREATE TABLE IF NOT EXISTS settings(
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL)''';

  static const _schema = [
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
    // A chave única impede que a mesma dose seja registrada duas vezes.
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
    ..._v4Statements,
  ];

  /// Acrescentados na versão 4. Na instalação nova já vêm no esquema acima.
  static const _v4Statements = [
    "ALTER TABLE medicines ADD COLUMN category TEXT NOT NULL DEFAULT ''",
    'ALTER TABLE medicines ADD COLUMN archived INTEGER NOT NULL DEFAULT 0',
    '''CREATE TABLE categories(
      name TEXT PRIMARY KEY COLLATE NOCASE)''',
    // Só o registro da receita. O conteúdo fica cifrado no cofre, em arquivo próprio.
    '''CREATE TABLE receipts(
      medicine_id INTEGER PRIMARY KEY REFERENCES medicines(id) ON DELETE CASCADE,
      file TEXT NOT NULL,
      kind TEXT NOT NULL,
      bytes INTEGER NOT NULL)''',
  ];

  static DoseRecord _record(Map<String, Object?> r) => DoseRecord(
    medicineId: r['medicine_id'] as int,
    scheduledAt: DateTime.parse(r['scheduled_at'] as String),
    status: DoseStatus.values.byName(r['status'] as String),
    dose: r['dose'] as int,
    recordedAt: DateTime.fromMillisecondsSinceEpoch(r['recorded_at'] as int),
  );

  @override
  Future<List<DoseRecord>> recordsOn(DateTime day) async {
    final start = dateOnly(day);
    final rows = await _db.query(
      'records',
      where: 'scheduled_at >= ? AND scheduled_at < ?',
      whereArgs: [slotKey(start), slotKey(addDays(start, 1))],
    );
    return [for (final r in rows) _record(r)];
  }

  @override
  Future<Snapshot> load({DateTime? now}) async {
    final since = slotKey(
      addDays(dateOnly(now ?? DateTime.now()), -historyDays - 1),
    );
    final profiles = await _db.query('profiles', orderBy: 'id');
    final medicines = await _db.query(
      'medicines',
      orderBy: 'name COLLATE NOCASE, id',
    );
    final schedules = await _db.query('schedules', orderBy: 'effective_from');
    final records = await _db.query(
      'records',
      where: 'scheduled_at >= ?',
      whereArgs: [since],
    );
    final stock = await _db.rawQuery(_stockSql(''));
    final settingRows = await _db.query('settings');
    final saved = {for (final r in settingRows) r['key'] as String: r['value'] as String};
    final settings = AppSettings(
      format: _enumOr(AlarmFormat.values, saved['format'], AlarmFormat.full),
      sound: _enumOr(AlarmSound.values, saved['sound'], AlarmSound.bell),
      theme: _enumOr(AppTheme.values, saved['theme'], AppTheme.system),
    );
    final snoozes = await _db.query(
      'snoozes',
      where: 'slot >= ?',
      whereArgs: [since],
    );
    final categoryRows = await _db.query('categories', orderBy: 'name COLLATE NOCASE');
    final receiptRows = await _db.query('receipts');

    final versions = <int, List<ScheduleVersion>>{};
    for (final row in schedules) {
      final v = _version(row);
      versions.putIfAbsent(v.medicineId, () => []).add(v);
    }
    return Snapshot(
      profiles: [
        for (final r in profiles)
          Profile(
            id: r['id'] as int,
            name: r['name'] as String,
            color: r['color'] as int,
            kind: _enumOr(ProfileKind.values, r['kind'] as String?, ProfileKind.person),
          ),
      ],
      medicines: [
        for (final r in medicines)
          Medicine(
            id: r['id'] as int,
            profileId: r['profile_id'] as int,
            name: r['name'] as String,
            strength: r['strength'] as String,
            unit: DoseUnit.values.byName(r['unit'] as String),
            notes: r['notes'] as String,
            doctor: r['doctor'] as String,
            purpose: r['purpose'] as String,
            trackStock: r['track_stock'] == 1,
            packSize: r['pack_size'] as int,
            leadDays: r['lead_days'] as int,
            category: r['category'] as String,
            archived: r['archived'] == 1,
          ),
      ],
      categories: [for (final r in categoryRows) r['name'] as String],
      receipts: {
        for (final r in receiptRows)
          r['medicine_id'] as int: Receipt(
            medicineId: r['medicine_id'] as int,
            file: r['file'] as String,
            kind: ReceiptKind.values.byName(r['kind'] as String),
            bytes: r['bytes'] as int,
          ),
      },
      versions: versions,
      records: [for (final r in records) _record(r)],
      stock: {for (final r in stock) r['id'] as int: r['balance'] as int},
      snoozes: [
        for (final r in snoozes)
          Snooze(
            r['profile_id'] as int,
            DateTime.parse(r['slot'] as String),
            DateTime.fromMillisecondsSinceEpoch(r['until'] as int),
          ),
      ],
      settings: settings,
    );
  }

  /// Valor desconhecido (por exemplo, de um arquivo de outra versão) cai no padrão.
  static T _enumOr<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  @override
  Future<void> saveSettings(AppSettings s) => _db.transaction((t) => _writeSettings(t, s));

  /// Apaga todos os dados e volta às configurações padrão, em uma transação.
  @override
  Future<void> resetAll() => _db.transaction((t) => _clearTables(t));

  static Future<void> _clearTables(DatabaseExecutor t) async {
    for (final table in const [
      'alarm_ids',
      'receipts',
      'categories',
      'stock_moves',
      'snoozes',
      'records',
      'schedules',
      'medicines',
      'profiles',
      'settings',
    ]) {
      await t.delete(table);
    }
  }

  static Future<void> _writeSettings(DatabaseExecutor t, AppSettings s) async {
    for (final e in {
      'format': s.format.name,
      'sound': s.sound.name,
      'theme': s.theme.name,
    }.entries) {
      await t.insert(
        'settings',
        {'key': e.key, 'value': e.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  /// Troca todos os dados pelos do arquivo, em uma transação: ou tudo, ou nada.
  @override
  Future<void> restore(
    BackupContent content, {
    Map<int, Receipt> receipts = const {},
  }) => _db.transaction((t) async {
    await _clearTables(t);
    final s = content.snapshot;
    for (final p in s.profiles) {
      await t.insert('profiles', {
        'id': p.id,
        'name': p.name,
        'color': p.color,
        'kind': p.kind.name,
      });
    }
    for (final name in s.categories) {
      await t.insert('categories', {'name': name});
    }
    for (final r in receipts.values) {
      await t.insert('receipts', {
        'medicine_id': r.medicineId,
        'file': r.file,
        'kind': r.kind.name,
        'bytes': r.bytes,
      });
    }
    for (final m in s.medicines) {
      await t.insert('medicines', {'id': m.id, ..._medicineRow(m)});
    }
    for (final versions in s.versions.values) {
      for (final v in versions) {
        await t.insert('schedules', _versionRow(v.medicineId, v));
      }
    }
    for (final r in s.records) {
      await t.insert('records', {
        'medicine_id': r.medicineId,
        'scheduled_at': slotKey(r.scheduledAt),
        'status': r.status.name,
        'dose': r.dose,
        'recorded_at': r.recordedAt.millisecondsSinceEpoch,
      });
    }
    for (final z in s.snoozes) {
      await t.insert('snoozes', {
        'profile_id': z.profileId,
        'slot': slotKey(z.slot),
        'until': z.until.millisecondsSinceEpoch,
      });
    }
    // O saldo é o que sobra depois das doses tomadas. Para que o saldo final
    // bata com o arquivo, o movimento inicial soma de volta o que já foi tomado.
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final m in s.medicines) {
      final taken = s.records
          .where((r) => r.medicineId == m.id && r.status == DoseStatus.taken)
          .fold<int>(0, (sum, r) => sum + r.dose);
      await t.insert('stock_moves', {
        'medicine_id': m.id,
        'amount': (s.stock[m.id] ?? 0) + taken,
        'kind': 'restore',
        'created_at': now,
      });
    }
    await _writeSettings(t, s.settings);
  });

  // Perfis

  @override
  Future<int> addProfile(String name, int color, {ProfileKind kind = ProfileKind.person}) =>
      _db.insert('profiles', {'name': name, 'color': color, 'kind': kind.name});

  @override
  Future<void> updateProfile(Profile profile) => _db.update(
    'profiles',
    {'name': profile.name, 'color': profile.color},
    where: 'id = ?',
    whereArgs: [profile.id],
  );

  @override
  Future<void> deleteProfile(int id) =>
      _db.delete('profiles', where: 'id = ?', whereArgs: [id]);

  // Remédios

  @override
  Future<int> addMedicine(
    Medicine m,
    ScheduleVersion v, {
    Centi initialStock = 0,
  }) => _db.transaction((t) async {
    final id = await t.insert('medicines', _medicineRow(m));
    await t.insert('schedules', _versionRow(id, v));
    if (m.trackStock && initialStock > 0) {
      await _move(t, id, initialStock, 'purchase');
    }
    return id;
  });

  /// [newVersion] só é informado quando o horário mudou. [setStock] só quando
  /// o controle de estoque acaba de ser ligado.
  @override
  Future<void> updateMedicine(
    Medicine m, {
    ScheduleVersion? newVersion,
    Centi? setStock,
  }) => _db.transaction((t) async {
    await t.update(
      'medicines',
      _medicineRow(m),
      where: 'id = ?',
      whereArgs: [m.id],
    );
    if (newVersion != null) await _replaceFrom(t, m.id, newVersion);
    if (setStock != null) await _setStock(t, m.id, setStock);
  });

  @override
  Future<void> setPaused(int medicineId, bool paused, DateTime from) =>
      _db.transaction((t) async {
        final rows = await t.query(
          'schedules',
          where: 'medicine_id = ?',
          whereArgs: [medicineId],
          orderBy: 'effective_from',
        );
        if (rows.isEmpty) return;
        final latest = _version(rows.last);
        await _replaceFrom(
          t,
          medicineId,
          latest.copyWith(effectiveFrom: from, paused: paused),
        );
      });

  @override
  Future<void> deleteMedicine(int id) =>
      _db.delete('medicines', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> setArchived(int medicineId, bool archived) => _db.update(
    'medicines',
    {'archived': archived ? 1 : 0},
    where: 'id = ?',
    whereArgs: [medicineId],
  );

  // Categorias criadas pela pessoa

  @override
  Future<void> addCategory(String name) => _db.insert(
    'categories',
    {'name': name},
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );

  /// Renomear troca a categoria e os remédios que a usam, em uma transação.
  @override
  Future<void> renameCategory(String from, String to) =>
      _db.transaction((t) async {
        await t.update(
          'categories',
          {'name': to},
          where: 'name = ?',
          whereArgs: [from],
        );
        await t.update(
          'medicines',
          {'category': to},
          where: 'category = ?',
          whereArgs: [from],
        );
      });

  /// Apagar a categoria não apaga remédio: eles só ficam sem categoria.
  @override
  Future<void> deleteCategory(String name) => _db.transaction((t) async {
    await t.delete('categories', where: 'name = ?', whereArgs: [name]);
    await t.update(
      'medicines',
      {'category': ''},
      where: 'category = ?',
      whereArgs: [name],
    );
  });

  // Receitas: só o registro. O conteúdo é gerenciado pelo cofre.

  @override
  Future<String?> setReceipt(int medicineId, Receipt receipt) =>
      _db.transaction((t) async {
        final old = await t.query(
          'receipts',
          columns: ['file'],
          where: 'medicine_id = ?',
          whereArgs: [medicineId],
        );
        await t.insert(
          'receipts',
          {
            'medicine_id': medicineId,
            'file': receipt.file,
            'kind': receipt.kind.name,
            'bytes': receipt.bytes,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        return old.isEmpty ? null : old.first['file'] as String;
      });

  @override
  Future<String?> removeReceipt(int medicineId) => _db.transaction((t) async {
    final rows = await t.query(
      'receipts',
      columns: ['file'],
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
    );
    await t.delete('receipts', where: 'medicine_id = ?', whereArgs: [medicineId]);
    return rows.isEmpty ? null : rows.first['file'] as String;
  });

  Future<void> _replaceFrom(
    DatabaseExecutor t,
    int medicineId,
    ScheduleVersion v,
  ) async {
    await t.delete(
      'schedules',
      where: 'medicine_id = ? AND effective_from >= ?',
      whereArgs: [medicineId, slotKey(v.effectiveFrom)],
    );
    await t.insert('schedules', _versionRow(medicineId, v));
  }

  // Doses

  /// Registra só doses que existem no horário informado e ainda não têm
  /// registro. Devolve os remédios que foram registrados agora.
  @override
  Future<List<int>> record(
    int profileId,
    DateTime slot,
    List<int> medicineIds,
    DoseStatus status, {
    DateTime? now,
  }) => _db.transaction((t) async {
    final changed = <int>[];
    for (final id in medicineIds) {
      final owner = await t.query(
        'medicines',
        columns: ['id'],
        where: 'id = ? AND profile_id = ?',
        whereArgs: [id, profileId],
      );
      if (owner.isEmpty) continue;
      final rows = await t.query(
        'schedules',
        where: 'medicine_id = ?',
        whereArgs: [id],
        orderBy: 'effective_from',
      );
      final matches = slotsFor(
        rows.map(_version).toList(),
        slot,
        slot.add(const Duration(minutes: 1)),
      );
      if (matches.isEmpty) continue;
      final inserted = await t.rawInsert(
        'INSERT OR IGNORE INTO records'
        '(medicine_id, scheduled_at, status, dose, recorded_at) '
        'SELECT ?, ?, ?, ?, ? WHERE NOT EXISTS '
        '(SELECT 1 FROM records WHERE medicine_id = ? AND scheduled_at = ?)',
        [
          id,
          slotKey(slot),
          status.name,
          matches.first.dose,
          (now ?? DateTime.now()).millisecondsSinceEpoch,
          id,
          slotKey(slot),
        ],
      );
      if (inserted > 0) changed.add(id);
    }
    return changed;
  });

  @override
  Future<void> undo(int medicineId, DateTime slot) => _db.delete(
    'records',
    where: 'medicine_id = ? AND scheduled_at = ?',
    whereArgs: [medicineId, slotKey(slot)],
  );

  @override
  Future<void> snooze(int profileId, DateTime slot, DateTime until) =>
      _db.insert('snoozes', {
        'profile_id': profileId,
        'slot': slotKey(slot),
        'until': until.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  // Estoque: compras e correções menos as doses tomadas.

  static String _stockSql(String where) => '''SELECT m.id AS id,
      COALESCE((SELECT SUM(amount) FROM stock_moves
                WHERE medicine_id = m.id), 0)
      - COALESCE((SELECT SUM(dose) FROM records
                  WHERE medicine_id = m.id AND status = 'taken'), 0)
      AS balance FROM medicines m $where''';

  Future<Centi> _balance(DatabaseExecutor t, int id) async {
    final rows = await t.rawQuery(_stockSql('WHERE m.id = ?'), [id]);
    return rows.isEmpty ? 0 : rows.first['balance'] as int;
  }

  Future<void> _move(DatabaseExecutor t, int id, Centi amount, String kind) =>
      t.insert('stock_moves', {
        'medicine_id': id,
        'amount': amount,
        'kind': kind,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });

  Future<void> _setStock(DatabaseExecutor t, int id, Centi value) async {
    final delta = value - await _balance(t, id);
    if (delta != 0) await _move(t, id, delta, 'adjustment');
  }

  @override
  Future<void> addPurchase(int medicineId, Centi amount) =>
      _db.transaction((t) async {
        // Saldo negativo indica contagem defasada. A compra parte de zero
        // para que a caixa nova não comece incompleta.
        if (await _balance(t, medicineId) < 0) {
          await _setStock(t, medicineId, 0);
        }
        await _move(t, medicineId, amount, 'purchase');
      });

  @override
  Future<void> setStock(int medicineId, Centi value) =>
      _db.transaction((t) => _setStock(t, medicineId, value));

  // IDs de alarme: o Android exige inteiros. A tabela evita colisões.

  @override
  Future<Map<String, int>> alarmIds(Iterable<String> keys) =>
      _db.transaction((t) async {
        final known = {
          for (final r in await t.query('alarm_ids'))
            r['key'] as String: r['id'] as int,
        };
        final result = <String, int>{};
        for (final key in keys) {
          result[key] = known[key] ?? await t.insert('alarm_ids', {'key': key});
        }
        return result;
      });

  /// Remove chaves de doses antigas. As chaves começam com o ID do perfil,
  /// então a data é comparada depois do segundo separador.
  @override
  Future<void> pruneAlarmIds(DateTime now) => _db.rawDelete(
    "DELETE FROM alarm_ids WHERE key LIKE 'd|%' AND "
    "substr(key, instr(substr(key, 3), '|') + 3, 16) < ?",
    [slotKey(addDays(now, -7))],
  );

  static Map<String, Object?> _medicineRow(Medicine m) => {
    'profile_id': m.profileId,
    'name': m.name,
    'strength': m.strength,
    'unit': m.unit.name,
    'notes': m.notes,
    'doctor': m.doctor,
    'purpose': m.purpose,
    'track_stock': m.trackStock ? 1 : 0,
    'pack_size': m.packSize,
    'lead_days': m.leadDays,
    'category': m.category,
    'archived': m.archived ? 1 : 0,
  };

  static Map<String, Object?> _versionRow(int medicineId, ScheduleVersion v) =>
      {
        'medicine_id': medicineId,
        'effective_from': slotKey(v.effectiveFrom),
        'times': v.times.join(','),
        'kind': v.kind.name,
        'weekdays': v.weekdays.join(','),
        'every_days': v.everyDays,
        'start_date': slotKey(v.startDate),
        'end_date': v.endDate == null ? null : slotKey(v.endDate!),
        'dose': v.dose,
        'paused': v.paused ? 1 : 0,
      };

  static ScheduleVersion _version(Map<String, Object?> r) {
    List<int> ints(Object? text) => [
      for (final part in (text as String).split(','))
        if (part.isNotEmpty) int.parse(part),
    ];
    return ScheduleVersion(
      medicineId: r['medicine_id'] as int,
      effectiveFrom: DateTime.parse(r['effective_from'] as String),
      times: ints(r['times']),
      kind: RepeatKind.values.byName(r['kind'] as String),
      weekdays: ints(r['weekdays']).toSet(),
      everyDays: r['every_days'] as int,
      startDate: DateTime.parse(r['start_date'] as String),
      endDate: r['end_date'] == null
          ? null
          : DateTime.parse(r['end_date'] as String),
      dose: r['dose'] as int,
      paused: r['paused'] == 1,
    );
  }
}
