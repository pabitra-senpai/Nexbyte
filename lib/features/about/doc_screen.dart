import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../core/layout.dart';
import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/doc_markup.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/repositories/docs_repository.dart';
import '../../shared/widgets/widgets.dart';

/// One page under Settings > About.
class DocScreen extends ConsumerWidget {
  const DocScreen({super.key, required this.doc});

  final AppDoc doc;

  Future<void> _open(WidgetRef ref, String url) async {
    try {
      await ref.read(engineProvider).openUrl(url);
    } catch (_) {
      showToast('Could not open the link');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(docProvider(doc));
    final snapshot = async.valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: NxContentFrame(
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
                    Expanded(child: Text(doc.title, style: AppText.appName)),
                  ],
                ),
              ),
              Expanded(
                child: snapshot != null
                    ? _page(ref, snapshot)
                    : async.hasError
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: NxEmptyState(
                              icon: Icons.cloud_off_rounded,
                              title: 'Could not load this page',
                              subtitle: 'Check your connection and try again.',
                              actionLabel: 'Retry',
                              onAction: () => ref.invalidate(docProvider(doc)),
                            ),
                          )
                        : Center(child: CircularProgressIndicator(color: AppColors.lime)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(WidgetRef ref, DocSnapshot snapshot) {
    var blocks = parseDoc(snapshot.text, markdown: doc.markdown);
    if (doc == AppDoc.whatsNew) {
      // The changelog starts with notes for developers: begin at the newest version.
      final first = blocks.indexWhere((b) => b.type == DocBlockType.heading && b.level == 2);
      if (first > 0) blocks = blocks.sublist(first);
    } else if (blocks.isNotEmpty && blocks.first.type == DocBlockType.heading && blocks.first.level == 1) {
      blocks = blocks.sublist(1); // the page already shows its title at the top
    }
    final status = switch (snapshot.status) {
      DocStatus.checking => 'Checking for a newer version…',
      DocStatus.latest => 'Latest version from GitHub',
      DocStatus.saved => 'Showing saved copy',
    };
    // Built row by row: the license and the changelog are long.
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      itemCount: blocks.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(status, style: AppText.metaSmall),
          );
        }
        if (i == blocks.length + 1) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: NxButton(label: 'View on GitHub', onPressed: () => _open(ref, _githubUrl)),
          );
        }
        return _Block(block: blocks[i - 1], onLink: (url) => _open(ref, url));
      },
    );
  }

  String get _githubUrl => '${AppConfig.repoUrl}/blob/main/${doc.paths.first}';
}

class _Block extends StatefulWidget {
  const _Block({required this.block, required this.onLink});

  final DocBlock block;
  final void Function(String url) onLink;

  @override
  State<_Block> createState() => _BlockState();
}

class _BlockState extends State<_Block> {
  final List<TapGestureRecognizer> _taps = [];

  void _disposeTaps() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _disposeTaps();
    super.dispose();
  }

  Widget _rich(TextStyle style) {
    _disposeTaps();
    final spans = <InlineSpan>[];
    for (final s in parseInline(widget.block.text)) {
      final url = s.url;
      TapGestureRecognizer? tap;
      if (url != null) {
        tap = TapGestureRecognizer()..onTap = () => widget.onLink(url);
        _taps.add(tap);
      }
      spans.add(TextSpan(
        text: s.text,
        recognizer: tap,
        style: TextStyle(
          fontWeight: s.bold ? FontWeight.w700 : null,
          color: s.bold || url != null ? AppColors.text : null,
          decoration: url != null ? TextDecoration.underline : null,
        ),
      ));
    }
    return Text.rich(TextSpan(children: spans), style: style);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    switch (b.type) {
      case DocBlockType.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 4),
          child: Semantics(header: true, child: _rich(AppText.itemTitle)),
        );
      case DocBlockType.bullet:
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 22, child: Text(b.marker, style: AppText.meta)),
              Expanded(child: _rich(AppText.meta)),
            ],
          ),
        );
      case DocBlockType.paragraph:
        return Padding(padding: const EdgeInsets.only(top: 8), child: _rich(AppText.meta));
      case DocBlockType.divider:
        return Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Divider(height: 1, color: AppColors.border),
        );
    }
  }
}
