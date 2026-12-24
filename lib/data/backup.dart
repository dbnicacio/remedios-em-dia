import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../domain/backup_result.dart';
import '../domain/categories.dart';
import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/receipt_rules.dart';
import '../domain/schedule.dart';
import '../domain/text.dart';

/// Formato do arquivo de troca de celular. É o mesmo do protótipo HTML: um
/// arquivo gerado por um serve no outro.
const backupApp = 'remedios-em-dia';
///
/// A versão 2 só é gravada quando o arquivo tem algo que um app antigo leria
/// errado. Nos outros casos, continua na 1, que os apps antigos abrem.
const backupVersion = 2;
const _iterations = 600000;
const _minPassword = 8;

const _damaged = 'O arquivo está incompleto ou danificado. Exporte de novo no celular antigo.';
/// A versão entra na criptografia: cada arquivo é lido com a que foi gravada.
List<int> _aad(int version) => utf8.encode('$backupApp|$version');

int _versionFor(Snapshot s) {
  final petOnly = {
    for (final c in petCategories)
      if (!s.categories.any((mine) => foldText(mine) == foldText(c))) foldText(c),
  };
  final needsNew =
      s.profiles.any((p) => p.kind != ProfileKind.person) ||
      s.medicines.any((m) => petOnly.contains(foldText(m.category))) ||
      s.versions.values.any(
        (list) => list.isNotEmpty && (list.last.kind != RepeatKind.daily || list.last.paused),
      );
  return needsNew ? backupVersion : 1;
}

String _hhmm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
String _two(int n) => n.toString().padLeft(2, '0');

/// Gera o arquivo. Com [password], o conteúdo é criptografado.
/// Com [receipts], a senha é obrigatória: receita é dado de saúde e nunca sai sem cifra.
Future<String> encodeBackup(
  Snapshot s,
  DateTime now, {
  String? password,
  List<ReceiptPayload> receipts = const [],
}) async {
  if (receipts.isNotEmpty && password == null) {
    throw const BackupFailure('Para levar as receitas, defina uma senha. Sem senha, elas não saem do celular.');
  }
  final today = dateOnly(now);
  final medicines = {for (final m in s.medicines) m.id: m};

  final meds = <Map<String, Object?>>[];
  for (final m in s.medicines) {
    final versions = s.versions[m.id] ?? const <ScheduleVersion>[];
    final v = versionAt(versions, now) ?? versions.last;
    meds.add({
      'id': m.id,
      'person': m.profileId,
      'name': m.name,
      'strength': m.strength,
      'unit': m.unit.singular,
      'dose': v.dose,
      'times': [for (final t in v.times) formatMinutes(t)],
      'pack': m.packSize,
      // Saldo negativo é contagem defasada (ou remédio sem controle): vai como zero.
      'stock': m.trackStock ? max(0, s.stock[m.id] ?? 0) : 0,
      'tracked': m.trackStock,
      'lead': m.leadDays,
      'short': 0,
      'doctor': m.doctor,
      'purpose': m.purpose,
      'start': isoDay(v.startDate),
      'end': v.endDate == null ? '' : isoDay(v.endDate!),
      'category': m.category,
      'archived': m.archived,
      // Sem estes campos, o remédio chegaria diário e ativo no celular novo.
      'kind': v.kind.name,
      'weekdays': v.weekdays.toList()..sort(),
      'every': v.everyDays,
      'paused': v.paused,
    });
  }

  // Registros de hoje vão para "records"; os de dias anteriores, para "history".
  final records = <String, Object?>{};
  final history = <Map<String, Object?>>[];
  for (final r in s.records) {
    final m = medicines[r.medicineId];
    if (m == null) continue;
    final day = dateOnly(r.scheduledAt);
    final status = r.status.name;
    if (day == today) {
      records['${m.id}|${_hhmm(r.scheduledAt)}'] = {
        'status': status,
        'at': _hhmm(r.recordedAt),
        'used': r.status == DoseStatus.taken ? r.dose : 0,
      };
    } else {
      history.add({
        'date': isoDay(day),
        'person': m.profileId,
        'name': m.fullName,
        'dose': r.dose,
        'unit': m.unit.singular,
        'time': _hhmm(r.scheduledAt),
        'status': status,
        'at': _hhmm(r.recordedAt),
      });
    }
  }

  final snoozed = <String, Object?>{};
  for (final z in s.snoozes) {
    if (dateOnly(z.slot) != today) continue;
    snoozed['${_hhmm(z.slot)}|${z.profileId}'] = _hhmm(z.until);
  }

  final nextId = s.medicines.fold<int>(0, (a, m) => m.id > a ? m.id : a) + 1;
  final data = <String, Object?>{
    'people': [
      for (final p in s.profiles)
        {
          'id': p.id,
          'name': p.name,
          'color': p.color,
          if (p.kind != ProfileKind.person) 'kind': p.kind.name,
        },
    ],
    'categories': s.categories,
    'meds': meds,
    'records': records,
    'snoozed': snoozed,
    'history': history,
    'settings': {
      'format': s.settings.format.name,
      'sound': s.settings.sound.name,
      'theme': s.settings.theme.name,
    },
    'date': isoDay(today),
    'now': _hhmm(now),
    'next': nextId,
  };
  if (receipts.isNotEmpty) {
    data['receipts'] = [
      for (final r in receipts)
        {'medicine': r.medicineId, 'kind': r.kind.name, 'data': base64Encode(r.bytes)},
    ];
  }
  final exportedAt = '${isoDay(today)}T${_hhmm(now)}';
  final version = _versionFor(s);

  if (password == null) {
    return const JsonEncoder.withIndent(' ').convert({
      'app': backupApp,
      'version': version,
      'exportedAt': exportedAt,
      'data': data,
    });
  }
  if (password.length < _minPassword) {
    throw const BackupFailure('A senha precisa ter pelo menos 8 caracteres.');
  }
  final plain = jsonEncode({
    'app': backupApp,
    'version': version,
    'exportedAt': exportedAt,
    'data': data,
  });
  return _seal(plain, password, version);
}

/// Lê o arquivo. Um arquivo protegido sem [password] lança [PasswordRequired].
Future<BackupContent> decodeBackup(String text, {String? password}) async {
  final root = _object(_parse(text));
  if (root['app'] != backupApp) {
    throw const BackupFailure('Este arquivo não é uma cópia do Remédios em Dia. Escolha o arquivo exportado no celular antigo.');
  }
  final version = root['version'];
  if (version is int && version > backupVersion) {
    throw const BackupFailure('Este arquivo veio de uma versão mais nova. Atualize o app e tente de novo.');
  }

  if (version != 1 && version != backupVersion) throw const BackupFailure(_damaged);

  Map<String, dynamic> content;
  if (root.containsKey('encrypted')) {
    if (password == null) throw PasswordRequired();
    final plain = await _open(_object(root['encrypted']), password, version as int);
    content = _object(_parse(plain));
  } else {
    content = root;
  }
  if (content['version'] != version) throw const BackupFailure(_damaged);
  return _build(content, encrypted: root.containsKey('encrypted'));
}

BackupContent _build(Map<String, dynamic> file, {required bool encrypted}) {
  final exportedAt = _str(file['exportedAt'], 40);
  final data = _object(file['data']);
  final date = _day(data['date']);
  _hhmm_(data['now']);

  final people = [
    for (final p in _list(data['people'], 100)) Profile(
      id: _int(_object(p)['id'], 0),
      name: _str(p['name'], 40, min: 1),
      // Arquivos antigos e do protótipo não têm cor.
      color: p['color'] == null ? 0 : _int(p['color'], 0),
      kind: _profileKind(p['kind']),
    ),
  ];
  final personIds = {for (final p in people) p.id};
  if (people.isEmpty || personIds.length != people.length) throw const BackupFailure(_damaged);

  // Categorias criadas pela pessoa. Remédio com categoria desconhecida é arquivo danificado.
  final custom = <String>[];
  final customList = data['categories'] ?? const <Object>[];
  if (customList is! List || customList.length > 200) throw const BackupFailure(_damaged);
  for (final item in customList) {
    final name = cleanCategory(_str(item, maxCategoryLength, min: 1));
    if (categoryProblem(name, custom) != null) throw const BackupFailure(_damaged);
    custom.add(name);
  }
  final knownCategories = {
    for (final c in [...commonCategories, ...petCategories, ...custom]) foldText(c),
  };

  final medicines = <Medicine>[];
  final versions = <int, List<ScheduleVersion>>{};
  final stock = <int, Centi>{};
  for (final raw in _list(data['meds'], 1000)) {
    final m = _object(raw);
    final id = _int(m['id'], 1);
    final owner = _int(m['person'], 0);
    if (!personIds.contains(owner)) throw const BackupFailure(_damaged);
    final start = _day(m['start']);
    final endText = _str(m['end'], 10);
    final end = endText.isEmpty ? null : _day(endText);
    if (end != null && end.isBefore(start)) throw const BackupFailure(_damaged);
    final times = _timesOf(m['times']);
    if (times.isEmpty) throw const BackupFailure(_damaged);
    final unit = _unit(m['unit']);
    // Arquivos antigos e do protótipo não têm repetição: são diários.
    final kind = _repeatKind(m['kind']);
    medicines.add(Medicine(
      id: id,
      profileId: owner,
      name: _str(m['name'], 60, min: 1),
      strength: _str(m['strength'], 30),
      unit: unit,
      doctor: _str(m['doctor'], 60),
      purpose: _str(m['purpose'], 80),
      // Arquivos antigos não têm 'tracked': sem tamanho de caixa, não há controle.
      trackStock: m['tracked'] == null ? _int(m['pack'], 0) > 0 : _flag(m['tracked']),
      packSize: _int(m['pack'], 0),
      leadDays: _int(m['lead'], 1, 60),
      category: _category(m['category'], knownCategories),
      archived: _flag(m['archived']),
    ));
    versions[id] = [
      ScheduleVersion(
        medicineId: id,
        effectiveFrom: start,
        times: times,
        startDate: start,
        endDate: end,
        dose: _int(m['dose'], 1),
        kind: kind,
        weekdays: kind == RepeatKind.weekdays ? _weekdaysOf(m['weekdays']) : const {},
        everyDays: kind == RepeatKind.interval ? _int(m['every'], 1, 365) : 1,
        paused: _flag(m['paused']),
      ),
    ];
    // As versões 1.0.x exportavam saldo negativo; aceitar e zerar.
    stock[id] = max(0, _int(m['stock'], -1000000000000));
  }
  if (medicines.map((m) => m.id).toSet().length != medicines.length) throw const BackupFailure(_damaged);
  final medById = {for (final m in medicines) m.id: m};

  final payloads = _receipts(data['receipts'], medById, encrypted: encrypted);

  final records = <DoseRecord>[];
  var skipped = 0;
  // Registros de hoje: "medId|HH:MM".
  final todayRecords = _object(data['records']);
  for (final entry in todayRecords.entries) {
    final parts = entry.key.split('|');
    if (parts.length != 2) throw const BackupFailure(_damaged);
    final id = int.tryParse(parts[0]);
    final m = medById[id];
    if (m == null) throw const BackupFailure(_damaged);
    final r = _object(entry.value);
    final status = _status(r['status']);
    if (status == null) continue;
    final at = _minutes(parts[1]);
    final scheduled = DateTime(date.year, date.month, date.day, at ~/ 60, at % 60);
    records.add(DoseRecord(
      medicineId: m.id,
      scheduledAt: scheduled,
      status: status,
      dose: versions[m.id]!.first.dose,
      recordedAt: _stamp(date, _hhmm_(r['at'])),
    ));
  }
  // Histórico: liga cada registro ao remédio pelo nome e pela pessoa.
  for (final raw in _list(data['history'], 20000)) {
    final h = _object(raw);
    final day = _day(h['date']);
    final status = _status(h['status']);
    final match = medicines.where((m) => m.profileId == _int(h['person'], 0) && m.fullName == _str(h['name'], 100)).toList();
    if (status == null || match.length != 1) {
      skipped++;
      continue;
    }
    final m = match.single;
    final at = _minutes(_hhmm_(h['time']));
    records.add(DoseRecord(
      medicineId: m.id,
      scheduledAt: DateTime(day.year, day.month, day.day, at ~/ 60, at % 60),
      status: status,
      dose: _int(h['dose'], 1),
      recordedAt: _stamp(day, _hhmm_(h['at'])),
    ));
  }

  final snoozes = <Snooze>[];
  for (final e in _object(data['snoozed']).entries) {
    final parts = e.key.split('|');
    if (parts.length != 2) throw const BackupFailure(_damaged);
    final pid = int.tryParse(parts[1]);
    if (pid == null || !personIds.contains(pid)) throw const BackupFailure(_damaged);
    final slot = _minutes(parts[0]);
    final until = _minutes(_hhmm_(e.value));
    snoozes.add(Snooze(
      pid,
      DateTime(date.year, date.month, date.day, slot ~/ 60, slot % 60),
      DateTime(date.year, date.month, date.day, until ~/ 60, until % 60),
    ));
  }

  final st = _object(data['settings']);
  final settings = AppSettings(
    format: _enum(AlarmFormat.values, st['format'], AlarmFormat.full),
    sound: _enum(AlarmSound.values, st['sound'], AlarmSound.bell),
    theme: _enum(AppTheme.values, st['theme'], AppTheme.system),
  );

  return BackupContent(
    snapshot: Snapshot(
      profiles: people,
      medicines: medicines,
      versions: versions,
      records: records,
      stock: stock,
      snoozes: snoozes,
      settings: settings,
      categories: custom,
    ),
    exportedAt: exportedAt,
    skippedHistory: skipped,
    date: date,
    receipts: payloads,
  );
}

/// Categoria vazia ou conhecida. Qualquer outro nome indica arquivo danificado.
String _category(Object? v, Set<String> known) {
  if (v == null) return '';
  final name = cleanCategory(_str(v, maxCategoryLength));
  if (name.isEmpty) return '';
  if (!known.contains(foldText(name))) throw const BackupFailure(_damaged);
  return name;
}

bool _flag(Object? v) {
  if (v == null) return false;
  if (v is bool) return v;
  throw const BackupFailure(_damaged);
}

/// Receitas só existem em arquivo cifrado. Cada uma é conferida pelo conteúdo:
/// o tipo declarado precisa bater com os bytes e o tamanho tem teto.
List<ReceiptPayload> _receipts(Object? v, Map<int, Medicine> medById, {required bool encrypted}) {
  if (v == null) return const [];
  if (!encrypted) throw const BackupFailure(_damaged);
  final seen = <int>{};
  final result = <ReceiptPayload>[];
  for (final raw in _list(v, 1000)) {
    final id = _int(raw['medicine'], 1);
    if (!medById.containsKey(id) || !seen.add(id)) throw const BackupFailure(_damaged);
    final kind = _kind(raw['kind']);
    final bytes = Uint8List.fromList(_bytes(raw['data'], 1));
    if (bytes.length > maxReceiptStoredBytes) throw const BackupFailure(_damaged);
    if (detectReceiptKind(bytes) != kind) throw const BackupFailure(_damaged);
    result.add(ReceiptPayload(medicineId: id, kind: kind, bytes: bytes));
  }
  return result;
}

ReceiptKind _kind(Object? v) {
  for (final k in ReceiptKind.values) {
    if (k.name == v) return k;
  }
  throw const BackupFailure(_damaged);
}

/// Quantidade (em centésimos) do estoque, calculada a partir dos registros.
int takenFor(BackupContent r, int medicineId) => r.snapshot.records
    .where((x) => x.medicineId == medicineId && x.status == DoseStatus.taken)
    .fold(0, (a, x) => a + x.dose);

// Criptografia: PBKDF2-HMAC-SHA256 e AES-256-GCM, como no protótipo.

Future<String> _seal(String plain, String password, int version) async {
  final rnd = Random.secure();
  final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
  final nonce = List<int>.generate(12, (_) => rnd.nextInt(256));
  final key = await _key(password, salt);
  final box = await AesGcm.with256bits().encrypt(
    utf8.encode(plain),
    secretKey: key,
    nonce: nonce,
    aad: _aad(version),
  );
  return jsonEncode({
    'app': backupApp,
    'version': version,
    'encrypted': {
      'kdf': 'PBKDF2-SHA256',
      'cipher': 'AES-256-GCM',
      'iterations': _iterations,
      'salt': base64Encode(salt),
      'iv': base64Encode(nonce),
      'data': base64Encode([...box.cipherText, ...box.mac.bytes]),
    },
  });
}

Future<String> _open(Map<String, dynamic> e, String password, int version) async {
  if (e['kdf'] != 'PBKDF2-SHA256' || e['cipher'] != 'AES-256-GCM' || e['iterations'] != _iterations) {
    throw const BackupFailure(_damaged);
  }
  final salt = _bytes(e['salt'], 16);
  final nonce = _bytes(e['iv'], 12);
  final data = _bytes(e['data'], 17);
  final key = await _key(password, salt);
  final box = SecretBox(
    data.sublist(0, data.length - 16),
    nonce: nonce,
    mac: Mac(data.sublist(data.length - 16)),
  );
  try {
    final clear = await AesGcm.with256bits().decrypt(box, secretKey: key, aad: _aad(version));
    return utf8.decode(clear);
  } on SecretBoxAuthenticationError {
    throw const BackupFailure('Senha incorreta, ou o arquivo está danificado. Nada foi alterado.');
  }
}

/// PBKDF2 é lento de propósito. Roda em outra thread para a tela não travar.
Future<SecretKey> _key(String password, List<int> salt) async {
  final bytes = await Isolate.run(() async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
    return key.extractBytes();
  });
  return SecretKey(bytes);
}

// Validação: cada campo é conferido antes de tocar nos dados atuais.

dynamic _parse(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    throw const BackupFailure('Este arquivo não é uma cópia do Remédios em Dia.');
  }
}

Map<String, dynamic> _object(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.cast<String, dynamic>();
  throw const BackupFailure(_damaged);
}

/// Horários em minutos, sem repetir e em ordem.
List<int> _timesOf(Object? v) {
  if (v is! List || v.length > 1440) throw const BackupFailure(_damaged);
  final minutes = {for (final t in v) _minutes(t is String ? t : '')}.toList()..sort();
  return minutes;
}

RepeatKind _repeatKind(Object? v) {
  if (v == null) return RepeatKind.daily;
  for (final k in RepeatKind.values) {
    if (k.name == v) return k;
  }
  throw const BackupFailure(_damaged);
}

ProfileKind _profileKind(Object? v) {
  if (v == null) return ProfileKind.person;
  for (final k in ProfileKind.values) {
    if (k.name == v) return k;
  }
  throw const BackupFailure(_damaged);
}

Set<int> _weekdaysOf(Object? v) {
  if (v is! List || v.isEmpty || v.length > 7) throw const BackupFailure(_damaged);
  return {for (final d in v) _int(d, 1, 7)};
}

List<Map<String, dynamic>> _list(Object? v, int max) {
  if (v is! List || v.length > max) throw const BackupFailure(_damaged);
  return v.map(_object).toList();
}

int _int(Object? v, int min, [int max = 1000000000000]) {
  if (v is! int || v < min || v > max) throw const BackupFailure(_damaged);
  return v;
}

String _str(Object? v, int max, {int min = 0}) {
  if (v is! String || v.length > max || v.trim().length < min) throw const BackupFailure(_damaged);
  return v;
}

final _hhmmPattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
final _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

String _hhmm_(Object? v) {
  if (v is! String || !_hhmmPattern.hasMatch(v)) throw const BackupFailure(_damaged);
  return v;
}

int _minutes(String hhmm) {
  final s = _hhmm_(hhmm);
  return int.parse(s.substring(0, 2)) * 60 + int.parse(s.substring(3));
}

DateTime _day(Object? v) {
  if (v is! String || !_dayPattern.hasMatch(v)) throw const BackupFailure(_damaged);
  final d = DateTime.tryParse(v);
  // Datas como 2026-02-31 não existem; DateTime as corrige silenciosamente.
  if (d == null || isoDay(d) != v) throw const BackupFailure(_damaged);
  return DateTime(d.year, d.month, d.day);
}

DateTime _stamp(DateTime day, String hhmm) {
  final m = _minutes(hhmm);
  return DateTime(day.year, day.month, day.day, m ~/ 60, m % 60);
}

DoseStatus? _status(Object? v) {
  if (v == 'taken') return DoseStatus.taken;
  if (v == 'skipped') return DoseStatus.skipped;
  return null;
}

DoseUnit _unit(Object? v) {
  for (final u in DoseUnit.values) {
    if (u.singular == v) return u;
  }
  throw const BackupFailure(_damaged);
}

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

List<int> _bytes(Object? v, int length) {
  if (v is! String) throw const BackupFailure(_damaged);
  try {
    final bytes = base64Decode(v);
    if (bytes.length < length) throw const BackupFailure(_damaged);
    return bytes;
  } on FormatException {
    throw const BackupFailure(_damaged);
  }
}
