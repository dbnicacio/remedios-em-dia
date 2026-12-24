import 'package:flutter/material.dart';
import 'package:remedios_em_dia/domain/alarm_port.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/state/app_store.dart';

/// Só o que as telas de configurações leem. Qualquer outra chamada falha o teste.
class FakeStore extends ChangeNotifier implements AppStore {
  FakeStore({this.permissions});

  @override
  Snapshot data = const Snapshot(profiles: [Profile(id: 1, name: 'Ana', color: 0)]);

  @override
  AlarmPermissions? permissions;

  @override
  bool alarmsFailed = false;

  @override
  DateTime get now => DateTime(2026, 12, 3, 9);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget withStore(AppStore store, Widget home) =>
    StoreScope(store: store, child: MaterialApp(home: home));
