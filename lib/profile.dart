import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'brand_theme.dart';
import 'app_update.dart';
import 'figure_picker.dart';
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

class ProfileButton extends StatelessWidget {
  const ProfileButton(this.open, {super.key});
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: '个人中心',
      onPressed: open,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: const EdgeInsets.all(6),
      icon: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dark ? raisedPanel : const Color(0xfffffcf6),
          border: Border.all(
            color: gold.withValues(alpha: dark ? .55 : .85),
            width: .85,
          ),
        ),
        child: CustomPaint(
          size: const Size.square(36),
          painter: _Portrait(dark ? bodyWhite : panel),
        ),
      ),
    );
  }
}

class _Portrait extends CustomPainter {
  const _Portrait(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    canvas.save();
    canvas.scale(size.width / 36, size.height / 36);
    canvas.drawCircle(const Offset(18, 12.5), 5.25, ink);
    final shoulders = Path()
      ..moveTo(7.5, 25)
      ..cubicTo(9, 17.5, 27, 17.5, 28.5, 25)
      ..cubicTo(29, 30.5, 7, 30.5, 7.5, 25)
      ..close();
    canvas.drawPath(shoulders, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Portrait old) => color != old.color;
}
