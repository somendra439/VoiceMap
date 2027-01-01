import 'package:flutter/material.dart';
import '../models/voice.dart';
import '../features/details.dart';
import 'design.dart';

class VoiceCard extends StatelessWidget {
  const VoiceCard(this.voice, {super.key, this.owned = false, this.onDelete});
  final Future<void> Function()? onDelete;
  final Voice voice;
  final bool owned;
  @override
  Widget build(BuildContext context) {
    final meta = owned || voice.remote
        ? voice.status!
        : '${voice.category}  ·  Anonymous';
    return Container(
      decoration: box(surface),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => openVoice(
                context,
                voice,
                onDelete: onDelete,
                from: owned ? 'My voices' : 'Explore',
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(voice.title, style: type(16, weight: semi)),
                    gap(12),
                    Text(
                      '$meta  ·  ${voice.time}',
                      style: type(13, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Hit(
            Container(
              alignment: Alignment.center,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: const EdgeInsets.all(6),
              decoration: box(mint, 32),
              child: Text(
                'Play',
                style: type(12, color: ink, weight: bold),
              ),
            ),
            () => openVoice(
              context,
              voice,
              onDelete: onDelete,
              from: owned ? 'My voices' : 'Explore',
              play: true,
            ),
            label: 'Play ${voice.title}',
          ),
        ],
      ),
    );
  }
}
