// TDD: categorias, encerrados e receitas no banco. Nenhum conteúdo de receita fica no banco, só o nome do arquivo.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/repository.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final day = DateTime(2026, 12, 2);
  late Repository repo;
  late int ana;

  setUp(() async {
    repo = await Repository.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    ana = await repo.addProfile('Ana', 0);
  });
  tearDown(() => repo.close());

  Future<int> medicine({String name = 'Remédio A', String category = '', bool archived = false}) =>
      repo.addMedicine(
        Medicine(profileId: ana, name: name, category: category, archived: archived),
        ScheduleVersion(effectiveFrom: day, times: const [480], startDate: day, dose: 100),
      );

  Receipt receipt(int id, String file) => Receipt(
    medicineId: id,
    file: file,
    kind: ReceiptKind.jpeg,
    bytes: 1200,
  );

  group('categoria', () {
    test('o remédio guarda a categoria e volta com ela', () async {
      final id = await medicine(category: 'Antibiótico');
      final m = (await repo.load(now: day)).medicine(id)!;
      expect(m.category, 'Antibiótico');
      expect(m.archived, isFalse);
    });

    test('categorias criadas por você são listadas em ordem', () async {
      await repo.addCategory('Colírio');
      await repo.addCategory('Para enxaqueca');
      expect((await repo.load(now: day)).categories, ['Colírio', 'Para enxaqueca']);
    });

    test('renomear atualiza a categoria e os remédios que a usam', () async {
      await repo.addCategory('Colírio');
      final id = await medicine(category: 'Colírio');
      await repo.renameCategory('Colírio', 'Colírio oftálmico');
      final s = await repo.load(now: day);
      expect(s.categories, ['Colírio oftálmico']);
      expect(s.medicine(id)!.category, 'Colírio oftálmico');
    });

    test('apagar a categoria deixa os remédios sem categoria, sem apagar nada', () async {
      await repo.addCategory('Colírio');
      final id = await medicine(category: 'Colírio');
      await repo.deleteCategory('Colírio');
      final s = await repo.load(now: day);
      expect(s.categories, isEmpty);
      expect(s.medicine(id), isNotNull);
      expect(s.medicine(id)!.category, '');
    });
  });

  group('encerrado', () {
    test('encerrar à mão tira o remédio dos ativos, sem apagar o histórico', () async {
      final id = await medicine();
      await repo.record(ana, DateTime(2026, 12, 2, 8), [id], DoseStatus.taken, now: day);
      await repo.setArchived(id, true);
      final s = await repo.load(now: day);
      expect(s.medicine(id)!.archived, isTrue);
      expect(s.records.where((r) => r.medicineId == id), hasLength(1));
    });

    test('voltar para ativos reabre o remédio', () async {
      final id = await medicine(archived: true);
      await repo.setArchived(id, false);
      expect((await repo.load(now: day)).medicine(id)!.archived, isFalse);
    });
  });

  group('receita', () {
    test('guarda o registro e, ao trocar, devolve o arquivo antigo para apagar', () async {
      final id = await medicine();
      expect(await repo.setReceipt(id, receipt(id, 'a.bin')), isNull);
      expect((await repo.load(now: day)).receipts[id]?.file, 'a.bin');

      final old = await repo.setReceipt(id, receipt(id, 'b.bin'));
      expect(old, 'a.bin');
      expect((await repo.load(now: day)).receipts[id]?.file, 'b.bin');
    });

    test('remover devolve o arquivo que deve ser apagado do disco', () async {
      final id = await medicine();
      await repo.setReceipt(id, receipt(id, 'a.bin'));
      expect(await repo.removeReceipt(id), 'a.bin');
      expect((await repo.load(now: day)).receipts, isEmpty);
    });

    test('apagar o remédio apaga a receita junto', () async {
      final id = await medicine();
      await repo.setReceipt(id, receipt(id, 'a.bin'));
      await repo.deleteMedicine(id);
      expect((await repo.load(now: day)).receipts, isEmpty);
    });
  });

  test('apagar tudo também limpa categorias e receitas', () async {
    await repo.addCategory('Colírio');
    final id = await medicine();
    await repo.setReceipt(id, receipt(id, 'a.bin'));
    await repo.resetAll();
    final s = await repo.load(now: day);
    expect(s.profiles, isEmpty);
    expect(s.categories, isEmpty);
    expect(s.receipts, isEmpty);
  });
}
