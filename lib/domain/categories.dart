import 'text.dart';

/// Categorias que já vêm no app. São só uma referência para a pessoa escolher;
/// o tipo do remédio continua sendo decisão de quem prescreveu.
const commonCategories = <String>[
  'Analgésico',
  'Antitérmico',
  'Anti-inflamatório',
  'Antibiótico',
  'Antiviral',
  'Antifúngico',
  'Antialérgico',
  'Anti-hipertensivo',
  'Antidepressivo',
  'Ansiolítico',
  'Anticonvulsivante',
  'Anticoagulante',
  'Antidiabético',
  'Para colesterol',
  'Para tireoide',
  'Protetor gástrico',
  'Corticoide',
  'Broncodilatador',
  'Hormônio',
  'Vitamina ou suplemento',
];

/// Sugeridas só para pets. Ficam fora de [commonCategories] para não recusar
/// uma categoria que alguém já tenha criado com o mesmo nome.
const petCategories = <String>['Vermífugo', 'Antipulgas e carrapatos'];

const maxCategoryLength = 30;

enum CategoryProblem { empty, tooLong, duplicate }

/// Nome com espaços normalizados. Não valida nada: use [categoryProblem].
String cleanCategory(String input) => input.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Motivo pelo qual [input] não pode virar categoria, ou nulo se pode.
/// [mine] são as categorias criadas pela pessoa (além das comuns).
CategoryProblem? categoryProblem(String input, Iterable<String> mine) {
  final name = cleanCategory(input);
  if (name.isEmpty) return CategoryProblem.empty;
  if (name.length > maxCategoryLength) return CategoryProblem.tooLong;
  final key = foldText(name);
  final taken = {
    for (final c in commonCategories) foldText(c),
    for (final c in mine) foldText(c),
  };
  return taken.contains(key) ? CategoryProblem.duplicate : null;
}

/// Mensagem para a pessoa, sem jargão.
String categoryMessage(CategoryProblem p) => switch (p) {
  CategoryProblem.empty => 'Digite um nome para a categoria.',
  CategoryProblem.tooLong => 'Use até $maxCategoryLength letras.',
  CategoryProblem.duplicate => 'Já existe uma categoria com esse nome.',
};
