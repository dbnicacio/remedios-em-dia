import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/schedule.dart';

void main() {
  test('alarme que já tocou não é cancelado pelo sync', () {
    final agora = DateTime(2026, 12, 1, 16, 55);
    final tocou = '{"at":${DateTime(2026, 12, 1, 16, 54).millisecondsSinceEpoch}}';
    final futuro = '{"at":${DateTime(2026, 12, 1, 17, 4).millisecondsSinceEpoch}}';
    expect(alarmAlreadyRang(tocou, agora), isTrue);
    expect(alarmAlreadyRang(futuro, agora), isFalse);
    expect(alarmAlreadyRang('', agora), isFalse);
    expect(alarmAlreadyRang('não é json', agora), isFalse);
  });
}
