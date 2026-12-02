/// Comparação de texto em português: ignora maiúsculas, acentos e espaços
/// sobrando. Usada em busca e na checagem de nomes repetidos.
String foldText(String input) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const to = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buffer = StringBuffer();
  for (final rune in input.trim().split('')) {
    final i = from.indexOf(rune);
    buffer.write(i < 0 ? rune : to[i]);
  }
  return buffer.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
