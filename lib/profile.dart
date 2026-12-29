import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'app_update.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'floor_header_type.dart';
import 'training_effects.dart';
import 'rest_motion_picker.dart';

class GymActionCard extends StatelessWidget {
  const GymActionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TrainingCard(
    featured: true,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, color: Theme.of(context).colorScheme.onSurface),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    ),
  );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.figure,
    required this.onSaveFigure,
    required this.gymControls,
  });
  final List<Widget> gymControls;
  final DemoFigure figure;
  final Future<void> Function(DemoFigure) onSaveFigure;
  void _editFigure(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pickerContext) => FigurePicker(
          initial: figure,
          onSave: (figure) async {
            await onSaveFigure(figure);
            if (pickerContext.mounted &&
                ModalRoute.of(pickerContext)?.isCurrent == true) {
              Navigator.of(pickerContext).pop();
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '我的健身房',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                GymActionCard(
                  icon: Icons.accessibility_new,
                  title: '我的形象',
                  subtitle: figure.label,
                  onTap: () => _editFigure(context),
                ),
                const SizedBox(height: 8),
                if (Platform.isAndroid || Platform.isIOS) ...[
                  GymActionCard(
                    icon: Icons.play_arrow_rounded,
                    title: '休息动效',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RestMotionPicker(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                ...gymControls,
                const AppearancePicker(),
                if (UpdateCard.supported) ...[
                  const SizedBox(height: 8),
                  UpdateCard(appUpdate),
                ],
                const SizedBox(height: 16),
                Text(
                  '资料只保存在这台设备上。',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class ProfileButton extends StatefulWidget {
  const ProfileButton(this.open, {super.key});
  final VoidCallback open;

  @override
  State<ProfileButton> createState() => _ProfileButtonState();
}

class _ProfileButtonState extends State<ProfileButton> {
  static const target = Size.square(46);
  final states = WidgetStatesController();

  @override
  void dispose() {
    states.dispose();
    super.dispose();
  }

  void showAppearance() {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: AppearancePicker(onSelected: () => Navigator.pop(sheet)),
        ),
      ),
    );
  }

  Widget face(BuildContext context, Set<WidgetState> active, Widget? icon) {
    final colors = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final side = MediaQuery.sizeOf(context).width < 374 ? 31.0 : 34.0;
    final pressed = active.contains(WidgetState.pressed);
    final focus = active.contains(WidgetState.focused);
    final hover = active.contains(WidgetState.hovered);
    return AnimatedContainer(
      width: side,
      height: side,
      duration: reduce || pressed ? Duration.zero : GymDesign.response,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: pressed ? colors.selectedFill : colors.surfaceContainer,
        border: Border.all(
          color: pressed || focus
              ? colors.tertiary
              : hover
              ? colors.outline
              : colors.outlineVariant,
          width: focus ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: AnimatedRotation(
        duration: reduce ? Duration.zero : GymDesign.response,
        turns: pressed && !reduce ? 1 / 16 : 0,
        curve: Curves.easeOutCubic,
        child: IconTheme.merge(
          data: IconThemeData(
            color: pressed ? colors.tertiary : colors.onSurface,
          ),
          child: icon!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAppearance =
        context.getInheritedWidgetOfExactType<Appearance>() != null;
    return Tooltip(
      message: '个人中心',
      triggerMode: TooltipTriggerMode.manual,
      // The scroll view can defer tap recognition. Paint contact immediately,
      // but leave activation and gesture cancellation to the button.
      child: Listener(
        onPointerDown: (_) => states.update(WidgetState.pressed, true),
        onPointerMove: (event) {
          if (!target.contains(event.localPosition)) {
            states.update(WidgetState.pressed, false);
          }
        },
        onPointerCancel: (_) => states.update(WidgetState.pressed, false),
        onPointerUp: (_) => states.update(WidgetState.pressed, false),
        child: IconButton(
          statesController: states,
          onPressed: () {
            if (ModalRoute.of(context)?.isCurrent != false) widget.open();
          },
          onLongPress: hasAppearance ? showAppearance : null,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(target),
            fixedSize: const WidgetStatePropertyAll(target),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            foregroundBuilder: face,
          ),
          icon: Semantics(
            onLongPressHint: hasAppearance ? '切换外观' : null,
            child: const Icon(
              Icons.settings_rounded,
              size: 21,
              semanticLabel: '设置',
            ),
          ),
        ),
      ),
    );
  }
}
