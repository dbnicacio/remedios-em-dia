import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/wording.dart';
import 'theme.dart';

Duration motion(BuildContext context, [int ms = 220]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

enum PocketState { full, taken, skipped }

/// Alvéolo da cartela: cheio enquanto a dose está pendente, aberto depois de
/// tomada. O significado sempre aparece também em texto ao lado.
class Pocket extends StatelessWidget {
  const Pocket({
    super.key,
    required this.unit,
    required this.color,
    this.state = PocketState.full,
    this.size = 48,
  });

  final DoseUnit unit;
  final Color color;
  final PocketState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: state == PocketState.full ? 0 : 1),
        duration: motion(context),
        curve: Curves.easeOutCubic,
        builder: (context, popped, _) => CustomPaint(
          size: Size.square(size),
          painter: _PocketPainter(
            unit: unit,
            color: color,
            foil: c.surfaceContainerHigh,
            edge: c.outline,
            mark: state == PocketState.skipped
                ? c.onSurfaceVariant
                : c.secondary,
            skipped: state == PocketState.skipped,
            popped: popped,
          ),
        ),
      ),
    );
  }
}

class _PocketPainter extends CustomPainter {
  const _PocketPainter({
    required this.unit,
    required this.color,
    required this.foil,
    required this.edge,
    required this.mark,
    required this.skipped,
    required this.popped,
  });

  final DoseUnit unit;
  final Color color;
  final Color foil;
  final Color edge;
  final Color mark;
  final bool skipped;
  final double popped;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = size.center(Offset.zero);
    final line = (s / 24).clamp(1.0, 2.5);
    canvas.drawCircle(center, s / 2 - line / 2, Paint()..color = foil);
    canvas.drawCircle(
      center,
      s / 2 - line / 2,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = line / 2,
    );

    if (popped < 1) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(1 - popped);
      _pill(canvas, s, line);
      canvas.restore();
    }
    if (popped > 0) {
      final pen = Paint()
        ..color = mark.withValues(alpha: popped)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = line * 1.6;
      if (skipped) {
        canvas.drawLine(Offset(s * .34, s * .5), Offset(s * .66, s * .5), pen);
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(s * .3, s * .52)
            ..lineTo(s * .44, s * .66)
            ..lineTo(s * .71, s * .36),
          pen,
        );
      }
    }
  }

  void _pill(Canvas canvas, double s, double line) {
    final fill = Paint()..color = color;
    final cut = Paint()
      ..color = foil
      ..strokeWidth = line;
    switch (unit) {
      case DoseUnit.tablet:
        canvas.drawCircle(Offset.zero, s * .3, fill);
        canvas.drawLine(Offset(0, -s * .2), Offset(0, s * .2), cut);
      case DoseUnit.capsule:
        canvas.rotate(.785);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: s * .34,
              height: s * .7,
            ),
            Radius.circular(s * .17),
          ),
          fill,
        );
        canvas.drawLine(Offset(-s * .17, 0), Offset(s * .17, 0), cut);
      case DoseUnit.sachet:
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: s * .42, height: s * .5),
          fill,
        );
        canvas.drawLine(
          Offset(-s * .21, -s * .14),
          Offset(s * .21, -s * .14),
          cut,
        );
      case DoseUnit.ml:
      case DoseUnit.drop:
      case DoseUnit.puff:
      case DoseUnit.application:
        canvas.drawPath(
          Path()
            ..moveTo(0, -s * .34)
            ..cubicTo(s * .1, -s * .16, s * .24, -s * .04, s * .24, s * .1)
            ..arcToPoint(
              Offset(-s * .24, s * .1),
              radius: Radius.circular(s * .24),
            )
            ..cubicTo(-s * .24, -s * .04, -s * .1, -s * .16, 0, -s * .34),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(_PocketPainter old) =>
      old.popped != popped ||
      old.color != color ||
      old.unit != unit ||
      old.foil != foil ||
      old.mark != mark ||
      old.skipped != skipped;
}

/// Área da cartela. Uma única superfície, sem sombra.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.child, this.padding, this.color});
  final Widget child;
  final EdgeInsets? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Theme.of(context).colorScheme.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child),
  );
}

/// Fonte do celular bem ampliada: as telas trocam o que fica lado a lado.
bool hasLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(16) > 16 * 1.3;

IconData profileIcon(ProfileKind kind) => kind.isPet ? Icons.pets : Icons.person;

class PersonLabel extends StatelessWidget {
  const PersonLabel(this.profile, {super.key});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final color = personColor(context, profile.color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(profileIcon(profile.kind), size: 20, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            profile.name,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Aviso com ícone, texto e uma ação opcional.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = theme.colorScheme.onErrorContainer;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Sheet(
        color: theme.colorScheme.errorContainer,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.alarm_off, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(color: fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.error,
                        foregroundColor: theme.colorScheme.onError,
                      ),
                      onPressed: onAction,
                      child: Text(action!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(message, style: theme.textTheme.bodyLarge),
          if (action != null) ...[
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// Lista com largura de leitura limitada em telas grandes.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.bottom = 24});
  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth > 672 ? (box.maxWidth - 640) / 2 : 16.0;
      // Um padding explícito anula a margem automática dos botões do sistema.
      final system = MediaQuery.paddingOf(context).bottom;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 8, side, bottom + system),
        children: children,
      );
    },
  );
}

/// Margem inferior do conteúdo de uma folha: sobe com o teclado ou, sem ele,
/// fica acima dos botões do sistema. O `useSafeArea` da folha não cobre isso.
double sheetBottomPadding(BuildContext context) =>
    24 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancel = 'Cancelar',
  bool destructive = false,
}) async {
  final c = Theme.of(context).colorScheme;
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: c.error,
                  foregroundColor: c.onError,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return answer ?? false;
}

void showMessage(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false,
        duration: const Duration(seconds: 6),
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}

/// Executa uma gravação e, se falhar, informa que nada foi salvo.
Future<bool> guard(BuildContext context, Future<void> Function() job) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await job();
    return true;
  } on Object catch (error) {
    debugPrint('Falha ao salvar: ${error.runtimeType}');
    messenger.showSnackBar(
      const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')),
    );
    return false;
  }
}
