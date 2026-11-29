import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../browser/open_browser.dart';
import 'cookies_provider.dart';

/// Settings > Advanced > Logins: the sites that have login cookies, the switch that uses them for
/// downloads, and the ways to add (browser, cookies.txt) or clear them.
class LoginsScreen extends ConsumerStatefulWidget {
  const LoginsScreen({super.key});

  @override
  ConsumerState<LoginsScreen> createState() => _LoginsScreenState();
}

class _LoginsScreenState extends ConsumerState<LoginsScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    // The browser may have added sites since this phone last asked.
    Future.microtask(() => ref.read(cookiesProvider.notifier).refreshSites());
  }

  Future<void> _importCookies() async {
    final ok = await showNxConfirm(
      context,
      title: 'Import cookies.txt?',
      message: 'Another way to sign in: pick a cookies.txt exported from your own account in your '
          'browser.\n\n'
          '• Use only your own account. No sharing, no DRM bypass.\n'
          '• The file stays on this phone, is sent only to the site you download from, and you can '
          'remove it anytime.\n'
          '• Many downloads from one account may get it limited by the site.',
      confirmLabel: 'Choose file',
    );
    if (!ok || !mounted) return;
    final error = await ref.read(cookiesProvider.notifier).importFile();
    if (error == null) return; // cancelled
    showToast(error.isEmpty ? 'Cookies imported. They are used for new downloads' : error);
  }

  Future<void> _signOut(String domain) async {
    final ok = await showNxConfirm(
      context,
      title: 'Sign out of $domain?',
      message: 'The login cookies for $domain are deleted from the browser on this phone.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(cookiesProvider.notifier).signOut(domain);
    showToast('Signed out of $domain');
  }

  Future<void> _removeImported() async {
    final ok = await showNxConfirm(
      context,
      title: 'Remove cookies.txt?',
      message: 'The cookies.txt saved in Nexbyte is deleted from this phone.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(cookiesProvider.notifier).remove();
    showToast('cookies.txt removed');
  }

  Future<void> _clearAll() async {
    final ok = await showNxConfirm(
      context,
      title: 'Clear all logins?',
      message: 'Signs out of every site in the browser and deletes the imported cookies.txt.',
      confirmLabel: 'Clear all',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(cookiesProvider.notifier).clearAll();
    showToast('All logins cleared');
  }

  @override
  Widget build(BuildContext context) {
    final cookies = ref.watch(cookiesProvider);
    final q = _query.trim().toLowerCase();
    final sites = [
      for (final s in cookies.sites)
        if (q.isEmpty || s.domain.contains(q)) s,
    ];
    final n = cookies.siteCount;
    final subtitle = n == 0
        ? 'Optional. For age-restricted or login-only links'
        : '${cookies.enabled ? 'On' : 'Off'} · ${n == 1 ? '1 site' : '$n sites'}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 4),
                  Text('Logins', style: AppText.appName),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  NxCard(
                    child: _Row(
                      icon: Icons.vpn_key_rounded,
                      title: 'Use login cookies',
                      subtitle: subtitle,
                      trailing: NxToggle(
                        label: 'Use login cookies',
                        value: cookies.enabled,
                        onChanged: (v) => ref.read(cookiesProvider.notifier).setEnabled(v),
                      ),
                      divider: false,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Semantics(
                            label: 'Search sites',
                            textField: true,
                            child: TextField(
                              onChanged: (v) => setState(() => _query = v),
                              style: AppText.body,
                              decoration: InputDecoration(
                                hintText: 'Search sites',
                                hintStyle: AppText.meta,
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                    child: Text('SITES · ${sites.length}', style: AppText.sectionLabel),
                  ),
                  NxCard(
                    child: sites.isEmpty && !cookies.info.imported
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              q.isEmpty
                                  ? 'No sites yet. Open the browser and sign in to a site; it shows up here.'
                                  : 'No site matches your search.',
                              style: AppText.meta,
                            ),
                          )
                        : Column(
                            children: [
                              for (final s in sites)
                                _SiteRow(
                                  domain: s.domain,
                                  lastUsed: formatAgo(s.lastUsed),
                                  onSignOut: () => _signOut(s.domain),
                                ),
                              if (cookies.info.imported && q.isEmpty)
                                _Row(
                                  icon: Icons.description_outlined,
                                  title: 'cookies.txt',
                                  subtitle: '${cookies.info.count} cookies · ${cookies.info.domainCount} '
                                      '${cookies.info.domainCount == 1 ? 'site' : 'sites'}',
                                  divider: false,
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 16),
                  NxButton(
                    label: 'Open browser to sign in',
                    onPressed: () => openBrowserAndFetch(context, ref, openLogins: false),
                  ),
                  const SizedBox(height: 16),
                  NxCard(
                    child: Column(
                      children: [
                        _Row(
                          icon: Icons.upload_file_rounded,
                          title: cookies.info.imported ? 'Replace cookies.txt' : 'Import cookies.txt',
                          subtitle: 'Another way: from your own account. Kept only on this phone',
                          onTap: cookies.busy ? null : _importCookies,
                        ),
                        if (cookies.info.imported)
                          _Row(
                            icon: Icons.delete_outline_rounded,
                            title: 'Remove cookies.txt',
                            subtitle: 'Deletes the saved cookies.txt',
                            danger: true,
                            onTap: _removeImported,
                          ),
                        _Row(
                          icon: Icons.delete_sweep_rounded,
                          title: 'Clear all logins',
                          subtitle: 'Signs out of every site',
                          danger: true,
                          divider: false,
                          onTap: n == 0 ? null : _clearAll,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One site: a letter, the address, when it was last used, and Sign out.
class _SiteRow extends StatelessWidget {
  const _SiteRow({required this.domain, required this.lastUsed, required this.onSignOut});

  final String domain;
  final String lastUsed;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.limeSoft),
            child: Text(
              domain.isEmpty ? '?' : domain[0].toUpperCase(),
              style: AppText.bodyStrong.copyWith(color: AppColors.lime),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(domain, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('Last used · $lastUsed', style: AppText.metaSmall),
              ],
            ),
          ),
          TextButton(
            onPressed: onSignOut,
            style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(44, 44)),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

/// A settings-style row (same look as the rows in Settings).
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? AppColors.error : AppColors.lime;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: danger ? AppColors.error.withAlpha(0x1F) : AppColors.limeSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: danger ? AppText.body.copyWith(color: AppColors.error) : AppText.body),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.metaSmall),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: AppColors.radioOff, size: 20),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}
