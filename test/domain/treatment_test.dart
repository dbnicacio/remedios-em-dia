// TDD: encerrados, busca e filtros dos remédios. As regras ficam fora da tela.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/treatment.dart';

const _ana = Profile(id: 1, name: 'Ana', color: 0);
const _joao = Profile(id: 2, name: 'João', color: 1);
final _hoje = DateTime(2026, 12, 2, 10);

Medicine _med({
  int id = 1,
  int profileId = 1,
  String name = 'Remédio A',
  String strength = '',
  String doctor = '',
  String purpose = '',
  String category = '',
  bool archived = false,
}) => Medicine(
  id: id,
  profileId: profileId,
  name: name,
  strength: strength,
  doctor: doctor,
  purpose: purpose,
  category: category,
  archived: archived,
);

ScheduleVersion _ver({DateTime? start, DateTime? end, bool paused = false}) => ScheduleVersion(
  effectiveFrom: start ?? DateTime(2026, 11, 1),
  times: const [480],
  startDate: start ?? DateTime(2026, 11, 1),
  endDate: end,
  dose: 100,
  paused: paused,
);

TreatmentEntry _entry(Medicine m, {ScheduleVersion? version, bool buySoon = false}) =>
    TreatmentEntry(
      medicine: m,
      profile: m.profileId == 1 ? _ana : _joao,
      version: version ?? _ver(),
      buySoon: buySoon,
      today: _hoje,
    );

void main() {
  group('encerrado', () {
    test('tratamento sem data final continua ativo', () {
      expect(isEnded(_med(), [_ver()], _hoje), isFalse);
    });

    test('encerrado manualmente é encerrado mesmo sem data', () {
      expect(isEnded(_med(archived: true), [_ver()], _hoje), isTrue);
    });

    test('data final de ontem: encerrado', () {
      expect(isEnded(_med(), [_ver(end: DateTime(2026, 12, 1))], _hoje), isTrue);
    });

    test('data final de hoje ainda conta como em uso', () {
      expect(isEnded(_med(), [_ver(end: DateTime(2026, 12, 2))], _hoje), isFalse);
    });
  });

  group('busca', () {
    test('ignora maiúsculas e acento', () {
      final e = _entry(_med(name: 'Remédio A', category: 'Antibiótico'));
      expect(matchesQuery(e, 'antibiotico'), isTrue);
      expect(matchesQuery(e, 'REMEDIO'), isTrue);
    });

    test('procura também no médico e na finalidade', () {
      final e = _entry(_med(doctor: 'Dra. Lia', purpose: 'Pressão alta'));
      expect(matchesQuery(e, 'lia'), isTrue);
      expect(matchesQuery(e, 'pressao'), isTrue);
      expect(matchesQuery(e, 'dor'), isFalse);
    });

    test('busca vazia mostra tudo', () {
      expect(matchesQuery(_entry(_med()), '   '), isTrue);
    });
  });

  group('situação dos ativos', () {
    test('pausado, terminando em breve e comprar logo', () {
      final paused = _entry(_med(), version: _ver(paused: true));
      expect(paused.situation, TreatmentSituation.paused);

      final ending = _entry(_med(), version: _ver(end: DateTime(2026, 12, 5)));
      expect(ending.situation, TreatmentSituation.endingSoon);

      final buy = _entry(_med(), buySoon: true);
      expect(buy.situation, TreatmentSituation.buySoon);

      expect(_entry(_med()).situation, TreatmentSituation.inUse);
    });
  });

  group('período dos encerrados', () {
    test('tratamento que terminou dentro da janela aparece', () {
      final e = _entry(
        _med(archived: true),
        version: _ver(start: DateTime(2026, 9, 2), end: DateTime(2026, 9, 9)),
      );
      expect(inPeriod(e, TreatmentPeriod.last3Months, _hoje), isTrue);
      expect(inPeriod(e, TreatmentPeriod.thisYear, _hoje), isTrue);
    });

    test('tratamento de ano passado fica fora de "Este ano"', () {
      final e = _entry(
        _med(archived: true),
        version: _ver(start: DateTime(2025, 6, 10), end: DateTime(2025, 6, 14)),
      );
      expect(inPeriod(e, TreatmentPeriod.thisYear, _hoje), isFalse);
      expect(inPeriod(e, TreatmentPeriod.last12Months, _hoje), isFalse);
      expect(inPeriod(e, TreatmentPeriod.any, _hoje), isTrue);
    });
  });

  test('profile do remédio entra no resumo para filtrar por pessoa', () {
    expect(_entry(_med(profileId: 2)).profile.name, 'João');
  });

  group('montagem das listas', () {
    final s = Snapshot(
      profiles: const [_ana, _joao],
      medicines: [
        _med(id: 1),
        _med(id: 2, archived: true),
        _med(id: 3, name: 'Remédio C'),
      ],
      versions: {
        1: [_ver()],
        2: [_ver(start: DateTime(2026, 9, 2), end: DateTime(2026, 9, 9))],
        3: [_ver(end: DateTime(2026, 12, 1))],
      },
    );

    test('ativos: só os que não acabaram', () {
      expect(treatmentEntries(s, _hoje, ended: false).map((e) => e.medicine.id), [1]);
    });

    test('encerrados: os arquivados e os que a data final já passou', () {
      expect(treatmentEntries(s, _hoje, ended: true).map((e) => e.medicine.id), [2, 3]);
    });

    test('comprar: encerrado não conta, mesmo com estoque zerado', () {
      final comEstoque = Snapshot(
        profiles: const [_ana],
        medicines: [
          _med(id: 1).copyWith(trackStock: true, packSize: 3000),
          _med(id: 2, archived: true).copyWith(trackStock: true, packSize: 3000),
        ],
        versions: {
          1: [_ver()],
          2: [_ver()],
        },
        stock: const {1: 0, 2: 0},
      );
      expect(medicinesNeedingPurchase(comEstoque, _hoje).map((m) => m.id), [1]);
    });

    test('remédio sem horário não aparece em nenhuma lista', () {
      final semHorario = Snapshot(profiles: const [_ana], medicines: [_med(id: 9)]);
      expect(treatmentEntries(semHorario, _hoje, ended: false), isEmpty);
      expect(treatmentEntries(semHorario, _hoje, ended: true), isEmpty);
    });
  });
}
