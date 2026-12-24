/// Textos que mudam conforme o perfil é uma pessoa ou um pet. Ficam só aqui,
/// para as telas não repetirem a condição. Os de pessoa são os de sempre.
library;

import 'format.dart';
import 'models.dart';

extension DoseWords on ProfileKind {
  bool get isPet => this == ProfileKind.pet;
  String _pick(String person, String pet) => isPet ? pet : person;

  String get done => _pick('Tomei', 'Dei');
  String doneAll(int n) => '$done os $n';
  String get doneOnly => '$done só este';

  String get recorded => _pick('Tomado', 'Dado');
  String get recordedDose => _pick('tomada', 'dada');

  String get doseAmount => _pick('Quanto tomar', 'Quanto dar');
  String get doseEvery => _pick('Tomar a cada', 'Dar a cada');
  String get prescriber =>
      _pick('Médico que receitou', 'Veterinário que receitou');
  String get notesExample => _pick(
    'Aparecem no alarme. Exemplo: tomar depois do almoço',
    'Aparecem no alarme. Exemplo: dar depois da ração',
  );
  String get antibioticNote => _pick(
    'Tome até o fim do tratamento, nos horários certos, mesmo se melhorar antes. '
        'Qualquer problema, fale com o médico.',
    'Dê até o fim do tratamento, nos horários certos, mesmo se melhorar antes. '
        'Qualquer problema, fale com o veterinário.',
  );
  String get reuseWarning => _pick(
    'Só tome de novo com orientação médica. Uma receita antiga pode não servir para agora, '
        'e o médico pode ter mudado a dose ou o remédio.',
    'Só dê de novo com orientação do veterinário. Uma receita antiga pode não servir para '
        'agora, e a dose ou o remédio podem ter mudado.',
  );
}

/// Particípio para um resumo que pode juntar doses de pessoas e de pets.
String doneParticiple(Iterable<ProfileKind> kinds) {
  if (!kinds.any((k) => k.isPet)) return 'tomada';
  return kinds.every((k) => k.isPet) ? 'dada' : 'feita';
}

extension ProfileList on Iterable<Profile> {
  bool get hasPets => any((p) => p.kind.isPet);
}

/// "2 pessoas", "1 pessoa e 1 pet" ou "2 pets".
String describeProfiles(Iterable<Profile> profiles) {
  final pets = profiles.where((p) => p.kind.isPet).length;
  final people = profiles.length - pets;
  return [
    if (people > 0 || pets == 0) plural(people, 'pessoa', 'pessoas'),
    if (pets > 0) plural(pets, 'pet', 'pets'),
  ].join(' e ');
}
