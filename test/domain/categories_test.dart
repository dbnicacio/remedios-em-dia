// TDD: categoria é opcional, tem nome limpo e não se repete (sem diferença de maiúsculas ou acento).
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/categories.dart';

void main() {
  group('nome da categoria', () {
    test('remove espaços sobrando e junta espaços internos', () {
      expect(cleanCategory('  Para   enxaqueca '), 'Para enxaqueca');
    });

    test('vazio ou só espaços é recusado', () {
      expect(categoryProblem('   ', const []), CategoryProblem.empty);
    });

    test('mais de 30 caracteres é recusado', () {
      expect(categoryProblem('a' * 31, const []), CategoryProblem.tooLong);
      expect(categoryProblem('a' * 30, const []), isNull);
    });

    test('repetir uma comum, ignorando maiúsculas e acento, é recusado', () {
      expect(categoryProblem('ANTIBIOTICO', const []), CategoryProblem.duplicate);
      expect(categoryProblem('antitérmico', const []), CategoryProblem.duplicate);
    });

    test('repetir uma categoria criada por você também é recusado', () {
      expect(categoryProblem('Colírio', const ['colirio']), CategoryProblem.duplicate);
    });

    test('nome novo é aceito', () {
      expect(categoryProblem('Para enxaqueca', const ['Colírio']), isNull);
    });
  });

  test('a lista comum tem os grupos pedidos, incluindo antidepressivo', () {
    expect(commonCategories, contains('Antidepressivo'));
    expect(commonCategories, contains('Antibiótico'));
    expect(commonCategories.toSet().length, commonCategories.length);
  });
}
