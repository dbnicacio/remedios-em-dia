// TDD: ligar o aviso de compra depois do cadastro preserva o resto do remédio.
import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/models.dart';

void main() {
  const m = Medicine(
    id: 7,
    profileId: 2,
    name: 'Remédio D',
    strength: '10 mg',
    unit: DoseUnit.capsule,
    notes: 'Depois do almoço',
    doctor: 'Dra. Lia',
    purpose: 'Pressão',
  );

  test('liga o aviso com o tamanho da caixa e a antecedência', () {
    final on = m.withStockAlert(packSize: 3000, leadDays: 4);
    expect(on.trackStock, isTrue);
    expect(on.packSize, 3000);
    expect(on.leadDays, 4);
  });

  test('não muda nenhum outro dado do remédio', () {
    final on = m.withStockAlert(packSize: 3000, leadDays: 4);
    expect(
      [on.id, on.profileId, on.name, on.strength, on.unit, on.notes, on.doctor, on.purpose],
      [m.id, m.profileId, m.name, m.strength, m.unit, m.notes, m.doctor, m.purpose],
    );
  });
}
