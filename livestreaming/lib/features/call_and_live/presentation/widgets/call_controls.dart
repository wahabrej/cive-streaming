import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../data/livekit_service.dart';

class CallControls extends StatefulWidget {
  const CallControls({
    required this.room,
    required this.service,
    required this.role,
    required this.showCamera,
    required this.onLeave,
    required this.onOpenChat,
    required this.onError,
    super.key,
  });

  final Room room;
  final LiveKitService service;
  final String role;
  final bool showCamera;
  final VoidCallback onLeave;
  final VoidCallback onOpenChat;
  final ValueChanged<Object> onError;

  @override
  State<CallControls> createState() => _CallControlsState();
}

class _CallControlsState extends State<CallControls> {
  @override
  void initState() {
    super.initState();
    widget.room.localParticipant?.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant CallControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    oldWidget.room.localParticipant?.removeListener(_refresh);
    widget.room.localParticipant?.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.room.localParticipant?.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      widget.onError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final participant = widget.room.localParticipant;
    final canPublish = widget.role != 'viewer';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (canPublish)
              IconButton.filledTonal(
                tooltip: participant?.isMicrophoneEnabled() == true
                    ? 'Mute microphone'
                    : 'Unmute microphone',
                onPressed: participant == null
                    ? null
                    : () => _run(
                        () => widget.service.toggleMicrophone(widget.room),
                      ),
                icon: Icon(
                  participant?.isMicrophoneEnabled() == true
                      ? Icons.mic
                      : Icons.mic_off,
                ),
              ),
            if (canPublish && widget.showCamera) ...[
              IconButton.filledTonal(
                tooltip: participant?.isCameraEnabled() == true
                    ? 'Turn camera off'
                    : 'Turn camera on',
                onPressed: participant == null
                    ? null
                    : () =>
                          _run(() => widget.service.toggleCamera(widget.room)),
                icon: Icon(
                  participant?.isCameraEnabled() == true
                      ? Icons.videocam
                      : Icons.videocam_off,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Flip camera',
                onPressed: participant == null
                    ? null
                    : () => _run(() => widget.service.flipCamera(widget.room)),
                icon: const Icon(Icons.cameraswitch),
              ),
            ],
            IconButton.filledTonal(
              tooltip: 'Open chat',
              onPressed: widget.onOpenChat,
              icon: const Icon(Icons.chat_bubble_outline),
            ),
            IconButton.filled(
              tooltip: 'Leave room',
              onPressed: widget.onLeave,
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              icon: const Icon(Icons.call_end),
            ),
          ],
        ),
      ),
    );
  }
}
