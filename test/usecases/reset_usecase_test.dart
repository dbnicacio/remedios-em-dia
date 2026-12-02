// TDD: os alarmes são cancelados antes de apagar os dados, e uma falha não apaga nada.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';
import 'package:remedios_em_dia/domain/ports.dart';
import 'package:remedios_em_dia/domain/usecases/reset_usecases.dart';

class _Log {
  final calls = <String>[];
}

class _FakeRepo implements AppRepository {
  _FakeRepo(this.log);
  final _Log log;

  @override
  Future<void> resetAll() async => log.calls.add('resetAll');

  @override
  Object noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeAlarms implements AlarmScheduler {
  _FakeAlarms(this.log, {this.fail = false});
  final _Log log;
  final bool fail;

  @override
  Future<void> clearAll() async {
    log.calls.add('clearAll');
    if (fail) throw StateError('plugin indisponível');
  }

  @override
  Object noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeVault implements ReceiptVault {
  _FakeVault(this.log);
  final _Log log;

  @override
  Future<void> deleteAll() async => log.calls.add('deleteAll');

  @override
  Future<String> save(Uint8List bytes) => throw UnimplementedError();
  @override
  Future<Uint8List> read(String file) => throw UnimplementedError();
  @override
  Future<void> delete(String file) => throw UnimplementedError();
}

void main() {
  test('cancela alarmes, apaga os dados e por último as receitas', () async {
    final log = _Log();
    await ResetAppData(_FakeRepo(log), _FakeAlarms(log), _FakeVault(log)).call();
    expect(log.calls, ['clearAll', 'resetAll', 'deleteAll']);
  });

  test('se cancelar os alarmes falhar, nada é apagado', () async {
    final log = _Log();
    await expectLater(
      ResetAppData(_FakeRepo(log), _FakeAlarms(log, fail: true), _FakeVault(log)).call(),
      throwsA(isA<StateError>()),
    );
    expect(log.calls, ['clearAll']);
  });
}
