import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_text.dart';
import '../../shared/widgets/widgets.dart';

/// True once the user tapped "I understand". Phase 6 stores this on disk.
final firstRunAccepted = ValueNotifier<bool>(false);

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const NxBrandMark(size: 64),
              const SizedBox(height: 24),
              const Text('Before you start', style: AppText.title),
              const SizedBox(height: 12),
              const Text(
                'Download only content you own or have permission to download. '
                'You are responsible for how you use Nexbyte.',
                style: AppText.body,
              ),
              const SizedBox(height: 12),
              const Text(
                'Nexbyte does not host any content and does not collect your data. '
                'Links are processed on your phone.',
                style: AppText.meta,
              ),
              const Spacer(),
              NxButton(label: 'I understand', onPressed: () => firstRunAccepted.value = true),
            ],
          ),
        ),
      ),
    );
  }
}
