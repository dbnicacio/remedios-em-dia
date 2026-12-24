// Alarme de pet usa "Dei". O de pessoa continua idêntico ao de antes, para a
// atualização não mexer em alarme já agendado.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/schedule.dart';
import 'package:remedios_em_dia/domain/wording.dart';

final _agora = DateTime(2026, 12, 1, 6, 0);

PlannedAlarm _alarme(ProfileKind kind) => planAlarms(
  Snapshot(
    profiles: [Profile(id: 1, name: 'Rex', color: 0, kind: kind)],
    medicines: const [
      Medicine(id: 1, profileId: 1, name: 'Remédio', trackStock: false),
    ],
    versions: {
      1: [
        ScheduleVersion(
          medicineId: 1,
          effectiveFrom: DateTime(2026, 12, 1),
          startDate: DateTime(2026, 12, 1),
          times: const [480],
          dose: 100,
        ),
      ],
    },
  ),
  _agora,
).first;

void main() {
  test('pet: o botão é "Dei" e os identificadores não mudam', () {
    final a = _alarme(ProfileKind.pet);
    expect(a.profileKind, ProfileKind.pet);
    final botoes = doseActionsFor(a.profileKind);
    expect(botoes.map((b) => b.label), ['Dei', 'Adiar 10 min', 'Pular']);
    expect(botoes.map((b) => b.id), doseActions.map((b) => b.id));
    expect(a.payload, contains('"pet":true'));
  });

  test('pessoa: botão e conteúdo do alarme iguais aos de antes', () {
    final a = _alarme(ProfileKind.person);
    expect(doseActionsFor(a.profileKind), doseActions);
    expect(a.payload, isNot(contains('pet')));
  });

  test('contagem de perfis separa pessoas e pets', () {
    Profile p(int id, ProfileKind k) =>
        Profile(id: id, name: '$id', color: 0, kind: k);
    const pessoa = ProfileKind.person, pet = ProfileKind.pet;
    expect(describeProfiles([p(1, pessoa), p(2, pessoa)]), '2 pessoas');
    expect(describeProfiles([p(1, pessoa), p(2, pet)]), '1 pessoa e 1 pet');
    expect(describeProfiles([p(1, pet), p(2, pet)]), '2 pets');
  });
}
