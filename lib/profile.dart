import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'app_update.dart';
import 'figure_picker.dart';
import 'training_effects.dart';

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
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '个人中心',
    onPressed: open,
    icon: CircleAvatar(
      radius: 17,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      child: const Icon(Icons.person_outline_rounded, size: 22),
    ),
  );
}
