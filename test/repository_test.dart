import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final day = DateTime(2026, 12, 1);
  final slot = DateTime(2026, 12, 1, 8);
  late Repository repo;
  late int profile;
  late int medicine;

  Future<Snapshot> load() => repo.load(now: day);

  setUp(() async {
    repo = await Repository.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    profile = await repo.addProfile('Ana', 0);
    medicine = await repo.addMedicine(
      Medicine(profileId: profile, name: 'Remédio A', packSize: 3000),
      ScheduleVersion(
        effectiveFrom: day,
        times: const [480],
        startDate: day,
        dose: 50,
      ),
      initialStock: 3000,
    );
  });
  tearDown(() => repo.close());

  test('a mesma dose só é registrada e descontada uma vez', () async {
    Future<List<int>> take() =>
        repo.record(profile, slot, [medicine], DoseStatus.taken);
    expect(await take(), [medicine]);
    expect(await take(), isEmpty);
    expect((await load()).stock[medicine], 2950);
    await repo.undo(medicine, slot);
    expect((await load()).stock[medicine], 3000);
  });

  test('pular não desconta e horário inexistente é recusado', () async {
    expect(
      await repo.record(profile, slot.add(const Duration(minutes: 5)), [
        medicine,
      ], DoseStatus.taken),
      isEmpty,
    );
    expect(
      await repo.record(profile + 1, slot, [medicine], DoseStatus.taken),
      isEmpty,
    );
    await repo.record(profile, slot, [medicine], DoseStatus.skipped);
    expect((await load()).stock[medicine], 3000);
  });

  test(
    'compra soma, correção substitui, saldo negativo parte de zero',
    () async {
      await repo.addPurchase(medicine, 3000);
      expect((await load()).stock[medicine], 6000);
      await repo.setStock(medicine, 0);
      await repo.record(profile, slot, [medicine], DoseStatus.taken);
      expect((await load()).stock[medicine], -50);
      await repo.addPurchase(medicine, 3000);
      expect((await load()).stock[medicine], 3000);
    },
  );

  test('pausar e retomar preserva as doses anteriores', () async {
    await repo.setPaused(medicine, true, addDays(day, 1));
    await repo.setPaused(medicine, false, addDays(day, 3));
    final versions = (await load()).versions[medicine]!;
    final days = slotsFor(versions, day, addDays(day, 5)).map((s) => s.at.day);
    expect(days, [1, 4, 5]);
  });

  test('IDs de alarme são estáveis e os antigos são removidos', () async {
    final old = doseAlarmKey(12, DateTime(2026, 11, 1, 8), 0);
    final recent = doseAlarmKey(12, slot, 0);
    final first = await repo.alarmIds([old, recent, 'reopen']);
    await repo.pruneAlarmIds(day);
    final second = await repo.alarmIds([recent, 'reopen', old]);
    expect(second[recent], first[recent]);
    expect(second['reopen'], first['reopen']);
    expect(second[old], isNot(first[old]));
  });

  test('excluir a pessoa remove remédios e registros', () async {
    await repo.record(profile, slot, [medicine], DoseStatus.taken);
    await repo.deleteProfile(profile);
    final s = await load();
    expect(s.medicines, isEmpty);
    expect(s.records, isEmpty);
    expect(s.versions, isEmpty);
  });
}
