import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_config.dart';
import '../../core/app_log.dart';
import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../shared/widgets/nx_choice_sheet.dart';
import '../../shared/widgets/nx_confirm_dialog.dart';
import '../../shared/widgets/nx_pressable.dart';

/// Shows the on-phone error log. The person can copy it (to paste into a GitHub issue or a chat),
/// open the issues page, or clear it. Nothing is ever sent by the app itself.
Future<void> showErrorLogDialog(
  BuildContext context, {
  required String appVersion,
  required String engineVersion,
  required Future<void> Function(String url) openUrl,
}) {
  return showNxPopup<void>(
    context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final text = AppLog.export(appVersion: appVersion, engineVersion: engineVersion);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Error log', style: AppText.itemTitle),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
                    child: SingleChildScrollView(
                      child: SelectableText(text, style: AppText.metaSmall),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: AppLog.isEmpty
                            ? null
                            : () async {
                                // Deleting the log cannot be undone, so ask first.
                                final ok = await showNxConfirm(
                                  ctx,
                                  title: 'Clear the error log?',
                                  message: 'This deletes every entry on this phone. It cannot be undone.',
                                  confirmLabel: 'Clear',
                                  destructive: true,
                                );
                                if (!ok) return;
                                await AppLog.clear();
                                if (ctx.mounted) setState(() {});
                              },
                        child: Text('Clear', style: TextStyle(color: AppLog.isEmpty ? AppColors.muted : AppColors.error)),
                      ),
                      TextButton(
                        onPressed: () async {
                          // The log is too long for a link, so it goes to the clipboard and the person pastes it.
                          await Clipboard.setData(ClipboardData(text: text));
                          nxHaptic(NxHaptic.light);
                          showToast('Log copied. Paste it into the issue');
                          final url = Uri.parse('${AppConfig.repoUrl}/issues/new').replace(queryParameters: {
                            'title': 'Problem with Nexbyte $appVersion',
                            'body': 'The error log is copied to the clipboard \u2014 paste it here.',
                          });
                          try {
                            await openUrl(url.toString());
                          } catch (_) {
                            showToast('Could not open the link');
                          }
                        },
                        child: Text('Copy and report on GitHub', style: TextStyle(color: AppColors.muted)),
                      ),
                      TextButton(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: text));
                          nxHaptic(NxHaptic.light);
                          showToast(
                            'Copied. Paste it where you want to send it',
                            actionLabel: 'Open GitHub',
                            onAction: () async {
                              try {
                                await openUrl('${AppConfig.repoUrl}/issues/new');
                              } catch (_) {
                                showToast('Could not open the link');
                              }
                            },
                          );
                        },
                        child: Text('Copy only', style: TextStyle(color: AppColors.lime)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
