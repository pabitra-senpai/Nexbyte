import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../features/settings/update_provider.dart';
import 'nx_button.dart';

/// Full-screen blocker shown while a newer version exists.
/// The app cannot be used until the update is installed.
class UpdateGate extends StatelessWidget {
  const UpdateGate({
    super.key,
    required this.state,
    required this.current,
    required this.onUpdate,
    required this.onInstall,
  });

  final UpdateState state;
  final String current;
  final VoidCallback onUpdate;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final downloading = state.status == UpdateStatus.downloading;
    final percent = (state.progress * 100).round();
    final isError = state.status == UpdateStatus.error;

    final title = switch (state.status) {
      UpdateStatus.downloading => 'Downloading update',
      UpdateStatus.ready => 'Ready to install',
      UpdateStatus.error => 'Update problem',
      _ => 'Update required',
    };
    final sub = switch (state.status) {
      UpdateStatus.downloading => '$percent%',
      UpdateStatus.ready => state.message ?? 'Tap Install to continue.',
      UpdateStatus.error => state.message ?? 'Something went wrong.',
      _ => 'Nexbyte v${state.release?.version ?? ''} is available. You have v$current. '
          'Update to keep using the app.',
    };
    final buttonLabel = switch (state.status) {
      UpdateStatus.ready => 'Install',
      UpdateStatus.error => 'Try again',
      UpdateStatus.downloading => null,
      _ => 'Update now',
    };

    return Material(
      color: AppColors.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0x1FC6FF3D),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    isError ? Icons.error_outline_rounded : Icons.system_update_rounded,
                    color: isError ? AppColors.error : AppColors.lime,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(title, style: AppText.title, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              Text(sub, style: AppText.meta, textAlign: TextAlign.center),
              const SizedBox(height: 28),
              if (downloading)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: state.progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppColors.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.lime),
                  ),
                ),
              if (buttonLabel != null)
                NxButton(
                  label: buttonLabel,
                  onPressed: state.status == UpdateStatus.ready ? onInstall : onUpdate,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
