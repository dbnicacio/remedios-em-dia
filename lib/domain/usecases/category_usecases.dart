import '../categories.dart';
import '../ports.dart';

/// Categoria recusada. A mensagem vai direto para a tela.
class CategoryRejected implements Exception {
  const CategoryRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Cria, renomeia e apaga categorias criadas pela pessoa. As comuns não mudam.
class ManageCategories {
  const ManageCategories({required this.repository});

  final AppRepository repository;

  Future<void> add(String name, Iterable<String> mine) async {
    final problem = categoryProblem(name, mine);
    if (problem != null) throw CategoryRejected(categoryMessage(problem));
    await repository.addCategory(cleanCategory(name));
  }

  Future<void> rename(String from, String to, Iterable<String> mine) async {
    final others = mine.where((c) => c != from);
    final problem = categoryProblem(to, others);
    if (problem != null) throw CategoryRejected(categoryMessage(problem));
    await repository.renameCategory(from, cleanCategory(to));
  }

  Future<void> delete(String name) => repository.deleteCategory(name);
}
