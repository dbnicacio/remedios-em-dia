// TDD: os botões da notificação (celular e relógio) respondem a dose.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';

void main() {
  test('cada botão da notificação vira uma resposta', () {
    expect(doseAnswerFor('taken'), DoseAnswer.taken);
    expect(doseAnswerFor('snooze'), DoseAnswer.snooze);
    expect(doseAnswerFor('skipped'), DoseAnswer.skipped);
  });

  test('toque no corpo da notificação ou botão desconhecido não responde a dose', () {
    expect(doseAnswerFor(null), isNull);
    expect(doseAnswerFor(''), isNull);
    expect(doseAnswerFor('apagar'), isNull);
  });

  test('os botões aparecem na ordem Tomei, Adiar, Pular', () {
    expect(doseActions.map((a) => a.id), ['taken', 'snooze', 'skipped']);
    expect(doseActions.map((a) => a.label), ['Tomei', 'Adiar 10 min', 'Pular']);
  });
}
