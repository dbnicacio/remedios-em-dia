import '../alarm_port.dart';
import '../ports.dart';

/// Apaga tudo: dados, receitas e a chave que as protege.
///
/// Ordem: os alarmes são cancelados primeiro, porque depois de apagar os dados
/// o app não saberia mais quais avisos estavam agendados. Se o cancelamento
/// falhar, nada é apagado. As receitas vêm por último: se apagá-las falhar,
/// ficam sem nenhum registro que aponte para elas.
class ResetAppData {
  ResetAppData(this._repo, this._alarms, this._vault);

  final AppRepository _repo;
  final AlarmScheduler _alarms;
  final ReceiptVault _vault;

  Future<void> call() async {
    await _alarms.clearAll();
    await _repo.resetAll();
    await _vault.deleteAll();
  }
}
