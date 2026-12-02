// TDD: a categoria é validada antes de chegar ao banco; renomear não aceita nome já usado.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/ports.dart';
import 'package:remedios_em_dia/domain/usecases/category_usecases.dart';

class _Repo implements AppRepository {
  final calls = <String>[];

  @override
  Future<void> addCategory(String name) async => calls.add('add:$name');

  @override
  Future<void> renameCategory(String from, String to) async => calls.add('rename:$from>$to');

  @override
  Future<void> deleteCategory(String name) async => calls.add('delete:$name');

  @override
  Object noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  test('criar guarda o nome limpo', () async {
    final repo = _Repo();
    await ManageCategories(repository: repo).add('  Para   enxaqueca ', const ['Colírio']);
    expect(repo.calls, ['add:Para enxaqueca']);
  });

  test('criar repetindo uma comum é recusado sem chegar ao banco', () async {
    final repo = _Repo();
    await expectLater(
      ManageCategories(repository: repo).add('antibiotico', const []),
      throwsA(isA<CategoryRejected>()),
    );
    expect(repo.calls, isEmpty);
  });

  test('renomear para o próprio nome antigo não é repetição', () async {
    final repo = _Repo();
    await ManageCategories(repository: repo).rename('Colírio', 'Colírio', const ['Colírio']);
    expect(repo.calls, ['rename:Colírio>Colírio']);
  });

  test('renomear para outra criada por você é recusado', () async {
    final repo = _Repo();
    await expectLater(
      ManageCategories(repository: repo).rename('Colírio', 'para enxaqueca', const ['Colírio', 'Para enxaqueca']),
      throwsA(isA<CategoryRejected>()),
    );
    expect(repo.calls, isEmpty);
  });
}
