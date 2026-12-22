import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import '../screens/settings_screen.dart';
import '../theme/app_theme.dart';

class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({super.key, this.onClosed});

  final Future<void> Function()? onClosed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SettingsScreen()),
        );
        await onClosed?.call();
      },
      child: Container(
        width: 32,
        height: 32,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: context.appScheme.primary.withValues(alpha: 0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(
          CupertinoIcons.person_fill,
          color: context.appScheme.primary,
          size: 20,
        ),
      ),
    );
  }
}
