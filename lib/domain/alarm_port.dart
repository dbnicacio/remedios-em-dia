import 'dart:convert';

import 'models.dart';
import 'wording.dart';

/// Abertura de um alarme pela notificação: a dose, uma prévia ou um aviso.
class AlarmIntent {
  const AlarmIntent._({
    required this.kind,
    this.profileId = 0,
    this.slot,
    this.medicineIds = const [],
  });

  /// `dose`, `test`, `buy` ou `reopen`.
  final String kind;
  final int profileId;
  final DateTime? slot;
  final List<int> medicineIds;

  /// Lê o conteúdo de uma notificação. Conteúdo inválido devolve nulo.
  static AlarmIntent? parse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      return switch (data['k']) {
        'dose' => AlarmIntent._(
          kind: 'dose',
          profileId: data['p'] as int,
          slot: DateTime.parse(data['t'] as String),
          medicineIds: (data['m'] as List).cast<int>(),
        ),
        'buy' => AlarmIntent._(kind: 'buy', medicineIds: [data['m'] as int]),
        'test' => const AlarmIntent._(kind: 'test'),
        'reopen' => const AlarmIntent._(kind: 'reopen'),
        _ => null,
      };
    } on Object {
      return null;
    }
  }
}

/// Resposta a uma dose pelos botões da notificação. Os mesmos botões aparecem
/// no relógio pareado, porque o Android copia a notificação com as ações.
enum DoseAnswer { taken, snooze, skipped }

class DoseAction {
  const DoseAction(this.id, this.label, this.answer);
  final String id;
  final String label;
  final DoseAnswer answer;
}

const doseActions = [
  DoseAction('taken', 'Tomei', DoseAnswer.taken),
  DoseAction('snooze', 'Adiar 10 min', DoseAnswer.snooze),
  DoseAction('skipped', 'Pular', DoseAnswer.skipped),
];

/// Os mesmos botões, com o texto do tipo de perfil. Os ids não mudam.
List<DoseAction> doseActionsFor(ProfileKind kind) => kind.isPet
    ? [
        for (final a in doseActions)
          a.answer == DoseAnswer.taken ? DoseAction(a.id, kind.done, a.answer) : a,
      ]
    : doseActions;

DoseAnswer? doseAnswerFor(String? actionId) {
  for (final a in doseActions) {
    if (a.id == actionId) return a.answer;
  }
  return null;
}

/// O que o celular permite hoje para os alarmes.
class AlarmPermissions {
  const AlarmPermissions({
    required this.notifications,
    required this.exact,
    required this.fullScreen,
  });
  final bool notifications;
  final bool exact;
  final bool fullScreen;

  /// Sem essas duas, o alarme não toca no horário.
  bool get canRing => notifications && exact;
}

/// Porta dos alarmes do celular. O app fala com esta interface; a implementação
/// usa as notificações agendadas do Android.
abstract interface class AlarmScheduler {
  /// Abertura de um alarme pela notificação, com o app aberto.
  Stream<AlarmIntent> get opened;

  /// Avisa que uma ação feita na notificação mudou os dados.
  Stream<void> get changed;

  /// Prepara o agendador. Devolve o alarme que abriu o app, se houver.
  Future<AlarmIntent?> init();

  Future<AlarmPermissions> permissions();
  Future<void> requestNotifications();
  Future<void> requestExact();
  Future<void> requestFullScreen();

  /// Fecha a tela do alarme. Devolve true se o celular estava bloqueado.
  Future<bool> finishAlarmScreen();

  /// Iguala os alarmes do celular ao plano atual dos dados.
  Future<void> sync();

  /// Para o som de uma dose e cancela as repetições. Quem chama faz [sync] depois.
  Future<void> silence(int profileId, DateTime slot);
  Future<void> clearBuyReminder(int medicineId);
  Future<void> clearAll();

  Future<void> scheduleTest();
  Future<void> cancelTest();
  Future<void> previewSound(AppSettings settings);
  Future<void> stopPreview();
}
