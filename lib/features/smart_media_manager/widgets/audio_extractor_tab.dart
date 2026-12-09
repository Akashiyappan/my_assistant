import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../models/smart_media_models.dart';
import '../presentation/smart_media_providers.dart';

/// Video to Audio Extractor tab supporting device picking, Android Share Intent
/// imports, MP3/AAC/M4A/WAV/OGG conversion, progress, cancel, save, and share.
class AudioExtractorTab extends ConsumerWidget {
  const AudioExtractorTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(audioExtractionProvider);
    final notifier = ref.read(audioExtractionProvider.notifier);
    final libraryAsync = ref.watch(smartMediaLibraryProvider);
    final isRunning = state.stage == ConversionStage.running;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: _ConversionBanner(),
        ),
        PremiumSurface(
          padding: const EdgeInsets.all(14),
          borderColor: context.accentColor.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: context.accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_upload_outlined,
                    color: context.accentColor,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select Local or Shared Video',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pick a video from device storage or share a video to Sky Assistant from another app.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: state.sourceItem == null
                    ? 'Upload Video'
                    : 'Change Video',
                icon: Icons.video_file_outlined,
                onPressed: isRunning ? null : notifier.pickLocalVideo,
              ),
              const SizedBox(height: 6),
              Text(
                'Supported formats: MP4, MOV, MKV, AVI...',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              libraryAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (items) {
                  final videos = items.where((i) => i.isVideo).take(5).toList();
                  if (videos.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: videos
                          .map(
                            (v) => ChoiceChip(
                              label: Text(v.title),
                              selected: state.sourceItem?.id == v.id,
                              onSelected: isRunning
                                  ? null
                                  : (_) => notifier.setSource(v),
                            ),
                          )
                          .toList(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        if (state.sourceItem != null) ...[
          const SizedBox(height: AppSpacing.md),
          StatusCard(
            title: state.sourceItem!.fileName,
            statusText:
                '${state.sourceItem!.formattedSize} • ${state.sourceItem!.formattedDuration}',
            icon: Icons.movie_outlined,
            accentOverride: AppColors.skyBlue,
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Output Audio Format',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AudioTargetFormat.values
                      .map(
                        (fmt) => ChoiceChip(
                          label: Text(fmt.label),
                          selected: state.targetFormat == fmt,
                          onSelected: isRunning
                              ? null
                              : (_) => notifier.setTargetFormat(fmt),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: state.bitrateKbps,
                  decoration: const InputDecoration(
                    labelText: 'Bitrate',
                    isDense: true,
                  ),
                  items: const [128, 192, 256, 320]
                      .map(
                        (b) => DropdownMenuItem(
                          value: b,
                          child: Text('$b kbps'),
                        ),
                      )
                      .toList(),
                  onChanged:
                      isRunning || state.targetFormat == AudioTargetFormat.wav
                      ? null
                      : (val) {
                          if (val != null) notifier.setBitrate(val);
                        },
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Extract & Convert Audio',
                  icon: Icons.audiotrack_rounded,
                  isLoading: isRunning,
                  onPressed: isRunning ? null : notifier.startExtraction,
                ),
              ],
            ),
          ),
        ],

        if (isRunning) ...[
          const SizedBox(height: AppSpacing.md),
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: state.progress > 0 ? state.progress : null,
                    minHeight: 8,
                    color: context.accentColor,
                    backgroundColor: context.subtleBorder,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Converting ${(state.progress * 100).round()}%'),
                    TextButton.icon(
                      onPressed: notifier.cancel,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 18,
                        color: AppColors.error,
                      ),
                      label: const Text(
                        'Cancel',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        if (state.errorMessage != null) ...[
          const SizedBox(height: AppSpacing.md),
          StatusCard(
            title: 'Extraction Failed',
            statusText: state.errorMessage!,
            icon: Icons.error_outline_rounded,
            isAlert: true,
          ),
        ],

        if (state.stage == ConversionStage.completed &&
            state.outputItem != null) ...[
          const SizedBox(height: AppSpacing.md),
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusCard(
                  title: state.outputItem!.fileName,
                  statusText:
                      '${state.outputItem!.formattedSize} • ${state.outputItem!.formattedDuration}',
                  icon: Icons.check_circle_outline_rounded,
                  accentOverride: AppColors.mintTeal,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrimaryButton(
                      label: 'Save Locally',
                      icon: Icons.save_alt_rounded,
                      onPressed: () async {
                        try {
                          final path = await ref
                              .read(smartMediaLibraryProvider.notifier)
                              .saveAudioLocally(state.outputItem!);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Audio saved to $path')),
                          );
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      },
                    ),
                    SecondaryButton(
                      label: 'Share Audio',
                      icon: Icons.share_outlined,
                      onPressed: () => ref
                          .read(smartMediaLibraryProvider.notifier)
                          .shareItem(state.outputItem!),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConversionBanner extends StatelessWidget {
  const _ConversionBanner();

  @override
  Widget build(BuildContext context) {
    return PremiumSurface(
      padding: const EdgeInsets.all(6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 98,
          width: double.infinity,
          color: const Color(0xFFF6F4FD),
          child: Image.asset(
            AppAssets.videoToAudioHero,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: AppColors.alarmGradient,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.movie_creation_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: context.accentColor,
                    size: 26,
                  ),
                ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: AppColors.mediaGradient,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.music_note_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
