import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

class VideoTile extends StatefulWidget {
  const VideoTile({required this.participant, super.key});

  final Participant participant;

  @override
  State<VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<VideoTile> {
  @override
  void initState() {
    super.initState();
    widget.participant.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant VideoTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    oldWidget.participant.removeListener(_refresh);
    widget.participant.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.participant.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  VideoTrack? get _videoTrack {
    for (final publication in widget.participant.videoTrackPublications) {
      final track = publication.track;
      if (track is VideoTrack && !publication.muted) return track;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final participant = widget.participant;
    final track = _videoTrack;
    final theme = Theme.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: participant.isSpeaking
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (track != null)
            VideoTrackRenderer(track, fit: VideoViewFit.cover)
          else
            Center(
              child: CircleAvatar(
                radius: 36,
                child: Text(
                  participant.identity.isEmpty
                      ? '?'
                      : participant.identity.characters.first.toUpperCase(),
                  style: theme.textTheme.headlineMedium,
                ),
              ),
            ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  participant.name.isNotEmpty
                      ? participant.name
                      : participant.identity,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
