import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vibration/vibration.dart';
import '../providers/app_provider.dart';

class AccessibleActionButton extends StatelessWidget {
  final String label;
  final String hint;
  final IconData icon;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Color? color;
  const AccessibleActionButton(
      {super.key,
      required this.label,
      required this.hint,
      required this.icon,
      this.onPressed,
      this.onLongPress,
      this.color});

  Future<void> _feedback(BuildContext context) async {
    final app = context.read<AppProvider>();
    if (app.settings.vibration && (await Vibration.hasVibrator())) {
      await Vibration.vibrate(duration: 35);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        hint: hint,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
              backgroundColor: color,
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
          icon: Icon(icon, size: 32),
          label: Text(label, textAlign: TextAlign.center),
          onPressed: onPressed == null
              ? null
              : () async {
                  await _feedback(context);
                  onPressed!();
                },
          onLongPress: onLongPress == null
              ? null
              : () async {
                  await _feedback(context);
                  onLongPress!();
                },
        ),
      );
}
