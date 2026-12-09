import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../models/smart_media_models.dart';
import '../presentation/smart_media_providers.dart';

enum _LibraryFilter { all, videos, downloadedAudio, convertedAudio }

/// Local Media Library displaying downloaded videos, downloaded audio,
/// and converted audio with inline playback, gallery save, share, and delete.
class MediaLibraryTab extends ConsumerStatefulWidget {
  const MediaLibraryTab({super.key, required this.onSwitchToExtractor});

  final VoidCallback onSwitchToExtractor;

  @override
  ConsumerState<MediaLibraryTab> createState() => _MediaLibraryTabState();
}

class _MediaLibraryTabState extends ConsumerState<MediaLibraryTab> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  StoredMediaItem? _playingAudio;
  _LibraryFilter _filter = _LibraryFilter.all;

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _toggleAudioPlay(StoredMediaItem item) async {
    try {
      if (_playingAudio?.id == item.id) {
        if (_audioPlayer.playing) {
          await _audioPlayer.pause();
        } else {
          await _audioPlayer.play();
        }
        return;
      }

      if (!await File(item.filePath).exists()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Audio file was not found on device.')),
        );
        return;
      }

      await _audioPlayer.setFilePath(item.filePath);
      setState(() => _playingAudio = item);
      await _audioPlayer.play();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Playback error: $error')));
    }
  }

  Future<void> _openVideoPreview(StoredMediaItem item) async {
    if (!await File(item.filePath).exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video file was not found on device.')),
      );
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _VideoPreviewDialog(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final libraryAsync = ref.watch(smartMediaLibraryProvider);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filter == _LibraryFilter.all,
                    onSelected: (_) =>
                        setState(() => _filter = _LibraryFilter.all),
                  ),
                  ChoiceChip(
                    label: const Text('Videos'),
                    selected: _filter == _LibraryFilter.videos,
                    onSelected: (_) =>
                        setState(() => _filter = _LibraryFilter.videos),
                  ),
                  ChoiceChip(
                    label: const Text('Imported Audio'),
                    selected: _filter == _LibraryFilter.downloadedAudio,
                    onSelected: (_) => setState(
                      () => _filter = _LibraryFilter.downloadedAudio,
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Converted Audio'),
                    selected: _filter == _LibraryFilter.convertedAudio,
                    onSelected: (_) => setState(
                      () => _filter = _LibraryFilter.convertedAudio,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              libraryAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => StatusCard(
                  title: 'Library Error',
                  statusText: '$err',
                  icon: Icons.error_outline_rounded,
                  isAlert: true,
                ),
                data: (items) {
                  final filtered = items.where((item) {
                    return switch (_filter) {
                      _LibraryFilter.all => true,
                      _LibraryFilter.videos => item.isVideo,
                      _LibraryFilter.downloadedAudio =>
                        item.category == MediaEntryCategory.downloadedAudio,
                      _LibraryFilter.convertedAudio =>
                        item.category == MediaEntryCategory.convertedAudio,
                    };
                  }).toList();

                  if (filtered.isEmpty) {
                    return const StatusCard(
                      title: 'Media Library is empty',
                      statusText:
                          'Imported videos and converted audio files appear here for offline playback and sharing.',
                      icon: Icons.perm_media_outlined,
                      accentOverride: AppColors.skyBlue,
                    );
                  }

                  return Column(
                    children: filtered.map((item) {
                      final isCurrent = _playingAudio?.id == item.id;
                      final accent = item.isAudio
                          ? AppColors.skyBlue
                          : AppColors.skyViolet;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PremiumSurface(
                          child: ListTile(
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                item.isAudio
                                    ? Icons.audiotrack_rounded
                                    : Icons.movie_outlined,
                                color: accent,
                              ),
                            ),
                            title: Text(
                              item.fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${item.category.label} • ${item.formattedSize} • ${item.formattedDuration}',
                            ),
                            onTap: () => item.isAudio
                                ? _toggleAudioPlay(item)
                                : _openVideoPreview(item),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: item.isAudio ? 'Play/Pause' : 'Open',
                                  onPressed: () => item.isAudio
                                      ? _toggleAudioPlay(item)
                                      : _openVideoPreview(item),
                                  icon: Icon(
                                    isCurrent
                                        ? Icons.equalizer_rounded
                                        : Icons.play_circle_outline_rounded,
                                    color: context.accentColor,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) async {
                                    if (action == 'gallery') {
                                      try {
                                        await ref
                                            .read(
                                              smartMediaLibraryProvider
                                                  .notifier,
                                            )
                                            .saveToGallery(item);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('Saved to Gallery.'),
                                          ),
                                        );
                                      } catch (e) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text('$e')),
                                        );
                                      }
                                    } else if (action == 'save_audio') {
                                      try {
                                        final path = await ref
                                            .read(
                                              smartMediaLibraryProvider
                                                  .notifier,
                                            )
                                            .saveAudioLocally(item);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text('Saved to $path'),
                                          ),
                                        );
                                      } catch (e) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text('$e')),
                                        );
                                      }
                                    } else if (action == 'extract') {
                                      ref
                                          .read(
                                            audioExtractionProvider.notifier,
                                          )
                                          .setSource(item);
                                      widget.onSwitchToExtractor();
                                    } else if (action == 'share') {
                                      await ref
                                          .read(
                                            smartMediaLibraryProvider
                                                .notifier,
                                          )
                                          .shareItem(item);
                                    } else if (action == 'delete') {
                                      final ok =
                                          await CustomDialog.showConfirmation(
                                            context,
                                            title: 'Delete Media File?',
                                            message:
                                                'Delete "${item.fileName}" from local storage?',
                                            confirmLabel: 'Delete',
                                            isDestructive: true,
                                          );
                                      if (ok == true) {
                                        if (_playingAudio?.id == item.id) {
                                          await _audioPlayer.stop();
                                          setState(() => _playingAudio = null);
                                        }
                                        await ref
                                            .read(
                                              smartMediaLibraryProvider
                                                  .notifier,
                                            )
                                            .deleteItem(item.id);
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (item.isVideo) ...[
                                      const PopupMenuItem(
                                        value: 'gallery',
                                        child: Text('Save to Gallery'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'extract',
                                        child: Text('Extract Audio'),
                                      ),
                                    ] else
                                      const PopupMenuItem(
                                        value: 'save_audio',
                                        child: Text('Save Audio Locally'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'share',
                                      child: Text('Share'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
        if (_playingAudio != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: context.cardSurface,
              border: Border(top: BorderSide(color: context.subtleBorder)),
            ),
            child: StreamBuilder<PlayerState>(
              stream: _audioPlayer.playerStateStream,
              builder: (context, playerSnap) {
                final playing = playerSnap.data?.playing ?? false;
                return StreamBuilder<Duration>(
                  stream: _audioPlayer.positionStream,
                  builder: (context, posSnap) {
                    final pos = posSnap.data ?? Duration.zero;
                    final total = _audioPlayer.duration ?? Duration.zero;
                    final maxMs = total.inMilliseconds > 0
                        ? total.inMilliseconds.toDouble()
                        : 1.0;
                    final valMs = pos.inMilliseconds
                        .clamp(0, maxMs.toInt())
                        .toDouble();

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => playing
                                  ? _audioPlayer.pause()
                                  : _audioPlayer.play(),
                              icon: Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: context.accentColor,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _playingAudio!.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            Text(
                              '${_fmt(pos)} / ${_fmt(total)}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                        Slider(
                          min: 0,
                          max: maxMs,
                          activeColor: context.accentColor,
                          value: valMs,
                          onChanged: total.inMilliseconds > 0
                              ? (v) => _audioPlayer.seek(
                                  Duration(milliseconds: v.round()),
                                )
                              : null,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  String _fmt(Duration d) {
    final total = d.inSeconds;
    return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }
}

class _VideoPreviewDialog extends StatefulWidget {
  const _VideoPreviewDialog({required this.item});
  final StoredMediaItem item;

  @override
  State<_VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<_VideoPreviewDialog> {
  VideoPlayerController? _controller;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final ctrl = VideoPlayerController.file(File(widget.item.filePath));
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _ready = true;
      });
      await ctrl.play();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.dialogRadius),
      ),
      title: Text(
        widget.item.fileName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 320,
        child: _error != null
            ? Text('Could not preview video: $_error')
            : !_ready || _controller == null
            ? const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            : AspectRatio(
                aspectRatio: _controller!.value.aspectRatio > 0
                    ? _controller!.value.aspectRatio
                    : 16 / 9,
                child: VideoPlayer(_controller!),
              ),
      ),
      actions: [
        PrimaryButton(
          label: 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
