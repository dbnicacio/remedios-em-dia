// TDD: restaurar um arquivo do protótipo no banco deve reproduzir os dados.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/backup_codec.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _now = DateTime(2026, 12, 1, 14, 0);

Future<BackupContent> _fixture() async {
  final text = File('test/fixtures/prototipo-sem-senha.json').readAsStringSync();
  return const BackupCodecImpl().decode(text);
}

void main() {
  sqfliteFfiInit();
  late Repository repo;

  setUp(() async {
    repo = await Repository.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => repo.close());

  test('restaura pessoas, remédios, estoque e configurações do arquivo', () async {
    final content = await _fixture();
    await repo.restore(content);

    final s = await repo.load(now: _now);
    expect(s.profiles.map((p) => p.name).toList(),
        content.snapshot.profiles.map((p) => p.name).toList());
    // O banco ordena por nome; a comparação não depende da ordem do arquivo.
    expect(s.medicines.map((m) => m.fullName).toList()..sort(),
        content.snapshot.medicines.map((m) => m.fullName).toList()..sort());
    for (final m in content.snapshot.medicines) {
      expect(s.stock[m.id], content.snapshot.stock[m.id], reason: m.fullName);
    }
    expect(s.settings.format, content.snapshot.settings.format);
    expect(s.settings.sound, content.snapshot.settings.sound);
  });

  test('médico e finalidade são restaurados', () async {
    final content = await _fixture();
    await repo.restore(content);
    final s = await repo.load(now: _now);
    final withDoctor = content.snapshot.medicines.where((m) => m.doctor.isNotEmpty);
    expect(withDoctor, isNotEmpty);
    for (final m in withDoctor) {
      final saved = s.medicine(m.id)!;
      expect(saved.doctor, m.doctor);
      expect(saved.purpose, m.purpose);
    }
  });

  test('restaurar de novo substitui os dados anteriores, sem duplicar', () async {
    final content = await _fixture();
    await repo.restore(content);
    await repo.restore(content);
    final s = await repo.load(now: _now);
    expect(s.profiles.length, content.snapshot.profiles.length);
    expect(s.medicines.length, content.snapshot.medicines.length);
  });

  test('o estoque restaurado continua coerente depois de uma dose nova', () async {
    final content = await _fixture();
    await repo.restore(content);
    final before = (await repo.load(now: _now)).stock;
    final m = content.snapshot.medicines.first;
    // Uma dose que ainda não existe no arquivo: o histórico já traz as de 1/12.
    // Horário fora da agenda não gera registro, então usa um horário da agenda.
    final minutes = content.snapshot.versions[m.id]!.first.times.last;
    final slot = DateTime(2026, 12, 2, minutes ~/ 60, minutes % 60);
    await repo.record(m.profileId, slot, [m.id], DoseStatus.taken, now: _now);
    final after = (await repo.load(now: _now)).stock;
    expect(after[m.id], (before[m.id] ?? 0) - content.snapshot.versions[m.id]!.first.dose);
  });
}
