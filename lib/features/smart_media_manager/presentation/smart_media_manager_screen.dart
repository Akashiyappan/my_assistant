import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../widgets/audio_extractor_tab.dart';
import '../widgets/media_library_tab.dart';

/// Video to Audio Extractor & local Media Library screen.
class SmartMediaManagerScreen extends ConsumerStatefulWidget {
  const SmartMediaManagerScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<SmartMediaManagerScreen> createState() =>
      _SmartMediaManagerScreenState();
}

class _SmartMediaManagerScreenState
    extends ConsumerState<SmartMediaManagerScreen> {
  late int _tabIndex = widget.initialTabIndex.clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.page,
              AppSpacing.page,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(
                  title: 'Video to Audio Extractor',
                  subtitle: 'Convert any video to high-quality audio.',
                  leadingIcon: Icons.smart_display_rounded,
                  leadingColor: AppColors.skyBlue,
                  showBackButton: true,
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Extractor'),
                      icon: Icon(Icons.audiotrack_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Library'),
                      icon: Icon(Icons.perm_media_outlined, size: 16),
                    ),
                  ],
                  selected: {_tabIndex},
                  onSelectionChanged: (sel) =>
                      setState(() => _tabIndex = sel.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                const AudioExtractorTab(),
                MediaLibraryTab(
                  onSwitchToExtractor: () => setState(() => _tabIndex = 0),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
