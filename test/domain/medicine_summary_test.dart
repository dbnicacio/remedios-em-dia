// TDD: resumos das seções fechadas do cadastro ("Mais opções").
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/medicine_summary.dart';
import 'package:remedios_em_dia/domain/models.dart';

void main() {
  final hoje = DateTime(2026, 12, 2);

  group('dias e duração', () {
    test('padrão de um cadastro novo', () {
      expect(
        scheduleSummary(kind: RepeatKind.daily, start: hoje, today: hoje),
        'Todos os dias · começa hoje · uso contínuo',
      );
    });

    test('dias da semana, iniciado antes, com término', () {
      expect(
        scheduleSummary(
          kind: RepeatKind.weekdays,
          weekdays: {1, 3, 5},
          start: DateTime(2026, 3, 10),
          end: DateTime(2026, 12, 20),
          today: hoje,
        ),
        'Seg, qua e sex · desde 10/03/2026 · até 20/12/2026',
      );
    });

    test('a semana inteira marcada é "todos os dias"', () {
      expect(
        scheduleSummary(kind: RepeatKind.weekdays, weekdays: {1, 2, 3, 4, 5, 6, 7}, start: hoje, today: hoje),
        startsWith('Todos os dias'),
      );
    });

    test('intervalo de 2 dias e início futuro', () {
      expect(
        scheduleSummary(kind: RepeatKind.interval, everyDays: 2, start: DateTime(2026, 12, 5), today: hoje),
        'Dia sim, dia não · começa em 05/12/2026 · uso contínuo',
      );
      expect(
        scheduleSummary(kind: RepeatKind.interval, everyDays: 3, start: hoje, today: hoje),
        startsWith('A cada 3 dias'),
      );
    });

    test('nenhum dia da semana escolhido', () {
      expect(
        scheduleSummary(kind: RepeatKind.weekdays, weekdays: {}, start: hoje, today: hoje),
        startsWith('Nenhum dia escolhido'),
      );
    });
  });

  group('estoque e compra', () {
    test('desligado convida a ligar', () {
      expect(
        stockSummary(on: false, unit: DoseUnit.tablet),
        'Desligado · toque para ser avisado antes de acabar',
      );
    });

    test('ligado em cadastro novo: tamanho da caixa e antecedência', () {
      expect(
        stockSummary(on: true, unit: DoseUnit.tablet, packSize: 3000, leadDays: 5),
        '30 na caixa · aviso 5 dias antes',
      );
    });

    test('ligado sem o tamanho da caixa', () {
      expect(stockSummary(on: true, unit: DoseUnit.tablet, leadDays: 5), 'Falta dizer quantos vêm na caixa');
    });

    test('editando: mostra o que resta', () {
      expect(
        stockSummary(on: true, unit: DoseUnit.tablet, packSize: 3000, leadDays: 1, balance: 1800),
        'Restam 18 comprimidos · aviso 1 dia antes',
      );
    });
  });

  group('detalhes', () {
    test('vazio lista o que dá para preencher', () {
      expect(detailsSummary(), 'Categoria, concentração, para que serve, médico, receita');
    });

    test('preenchido mostra os valores, e instruções só como indicação', () {
      expect(
        detailsSummary(strength: '50 mg', purpose: 'Pressão alta', doctor: 'Dra. Lia', notes: 'Depois do almoço'),
        '50 mg · Pressão alta · Dra. Lia · com instruções',
      );
      expect(detailsSummary(purpose: '  '), 'Categoria, concentração, para que serve, médico, receita');
    });
  });
}
