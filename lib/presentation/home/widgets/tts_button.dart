import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/providers/tts_provider.dart';

class TtsButton extends ConsumerWidget {
  const TtsButton({
    required this.contentId,
    required this.text,
    this.size = 20,
    super.key,
  });

  final String contentId;
  final String text;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ttsState = ref.watch(ttsStateProvider);
    final isPlaying = ttsState == contentId;

    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      onPressed: () =>
          ref.read(ttsStateProvider.notifier).toggle(contentId, text),
      tooltip: isPlaying ? 'Vorlesen stoppen' : 'Zitat vorlesen',
      iconSize: size + 4,
      icon: Icon(
        isPlaying ? Icons.stop_rounded : Icons.volume_up_outlined,
        color: isPlaying ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}
