// TDD: "apagar tudo" remove pessoas, remédios, doses, estoque, alarmes e configurações.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final day = DateTime(2026, 12, 1);
  late Repository repo;

  setUp(() async {
    repo = await Repository.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    final profile = await repo.addProfile('Ana', 0);
    final medicine = await repo.addMedicine(
      Medicine(profileId: profile, name: 'Remédio A', packSize: 3000),
      ScheduleVersion(effectiveFrom: day, times: const [480], startDate: day, dose: 50),
      initialStock: 3000,
    );
    await repo.record(profile, DateTime(2026, 12, 1, 8), [medicine], DoseStatus.taken);
    await repo.snooze(profile, DateTime(2026, 12, 1, 9), DateTime(2026, 12, 1, 9, 10));
    await repo.saveSettings(
      const AppSettings(format: AlarmFormat.simple, sound: AlarmSound.beep, theme: AppTheme.dark),
    );
    await repo.alarmIds(['dose:1']);
  });
  tearDown(() => repo.close());

  test('apagar tudo deixa o app como novo, com configurações padrão', () async {
    await repo.resetAll();

    final s = await repo.load(now: day);
    expect(s.profiles, isEmpty);
    expect(s.medicines, isEmpty);
    expect(s.records, isEmpty);
    expect(s.stock, isEmpty);
    expect(s.snoozes, isEmpty);
    expect(s.settings.format, const AppSettings().format);
    expect(s.settings.sound, const AppSettings().sound);
    expect(s.settings.theme, const AppSettings().theme);
  });

  test('depois de apagar, o banco continua aceitando cadastros novos', () async {
    await repo.resetAll();
    final profile = await repo.addProfile('Bruno', 1);
    final s = await repo.load(now: day);
    expect(s.profiles.single.id, profile);
    expect(s.profiles.single.name, 'Bruno');
  });
}
