import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../../core/network/api_client.dart';
import '../../../features/chat/presentation/chat_room_screen.dart';
import '../../../features/chat/presentation/chat_overlay.dart';
import '../../home/data/room_repository.dart';
import '../data/livekit_service.dart';
import 'widgets/call_controls.dart';
import 'widgets/video_tile.dart';

class CallRoomScreen extends StatefulWidget {
  const CallRoomScreen({
    required this.roomInfo,
    required this.role,
    required this.roomRepository,
    required this.liveKitService,
    required this.apiClient,
    super.key,
  });

  final RoomInfo roomInfo;
  final String role;
  final RoomRepository roomRepository;
  final LiveKitService liveKitService;
  final ApiClient apiClient;

  @override
  State<CallRoomScreen> createState() => _CallRoomScreenState();
}

class _CallRoomScreenState extends State<CallRoomScreen> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  String? _error;
  String? _connectionStatus;
  bool _connecting = true;
  bool _leaving = false;
  bool _allowPop = false;

  bool get _isLive => widget.roomInfo.type == RoomType.live;
  bool get _showCamera => widget.roomInfo.type != RoomType.audioCall;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _detachRoom();
    super.dispose();
  }

  void _detachRoom() {
    final room = _room;
    room?.removeListener(_refresh);
    _room = null;
    unawaited(_listener?.dispose());
    _listener = null;
    if (room != null) {
      unawaited(widget.liveKitService.disconnect(room));
    }
  }

  Future<void> _connect() async {
    setState(() {
      _connecting = true;
      _error = null;
      _connectionStatus = null;
    });
    try {
      final room = await widget.liveKitService.connect(
        roomId: widget.roomInfo.id,
        role: widget.role,
        type: widget.roomInfo.type,
      );
      if (!mounted) {
        await widget.liveKitService.disconnect(room);
        return;
      }
      _room = room;
      room.addListener(_refresh);
      _listener = room.createListener()
        ..on<RoomReconnectingEvent>((_) {
          if (mounted) {
            setState(() => _connectionStatus = 'Reconnecting media…');
          }
        })
        ..on<RoomReconnectedEvent>((_) {
          if (mounted) setState(() => _connectionStatus = null);
        })
        ..on<RoomDisconnectedEvent>((event) {
          if (mounted && !_leaving) {
            setState(
              () => _connectionStatus = event.reason == null
                  ? 'Media disconnected. Leave and rejoin the room.'
                  : 'Media disconnected: ${event.reason}',
            );
          }
        });
      setState(() => _connecting = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyError(error);
        _connecting = false;
      });
    }
  }

  String _friendlyError(Object error) {
    if (error is SocketException || error is TimeoutException) {
      return 'Could not connect to LiveKit. Check that the server is running, '
          'the Mac LAN IP is correct, and UDP ports 50000–50020 are reachable.';
    }
    return error.toString();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_friendlyError(error))));
  }

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      if (widget.role == 'host') {
        await widget.roomRepository.endRoom(widget.roomInfo.id);
      } else {
        await widget.roomRepository.leaveRoom(widget.roomInfo.id);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _leaving = false);
        _showError(error);
      }
      return;
    }

    final room = _room;
    room?.removeListener(_refresh);
    await _listener?.dispose();
    _listener = null;
    _room = null;
    if (room != null) await widget.liveKitService.disconnect(room);
    if (!mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  void _openChat() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(
          roomId: widget.roomInfo.id,
          title: '${widget.roomInfo.title} chat',
          apiClient: widget.apiClient,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Leave room',
            onPressed: _leaving ? null : _leave,
            icon: const Icon(Icons.arrow_back),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.roomInfo.title, maxLines: 1),
              Text(
                _isLive ? 'LIVE' : widget.roomInfo.type.label,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          actions: [
            if (_isLive)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Chip(
                  avatar: const Icon(Icons.circle, color: Colors.red, size: 10),
                  label: const Text('LIVE'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        body: _connecting
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Connecting to room…'),
                  ],
                ),
              )
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.signal_wifi_connected_no_internet_4,
                        size: 40,
                      ),
                      const SizedBox(height: 16),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _connect,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reconnect'),
                      ),
                      TextButton(
                        onPressed: _leave,
                        child: const Text('Leave room'),
                      ),
                    ],
                  ),
                ),
              )
            : _room == null
            ? const Center(child: Text('Room connection is unavailable.'))
            : Column(
                children: [
                  if (_connectionStatus != null)
                    MaterialBanner(
                      content: Text(_connectionStatus!),
                      leading: const Icon(Icons.wifi_off),
                      actions: [
                        TextButton(
                          onPressed: _leave,
                          child: const Text('Leave'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: _isLive ? _liveStage(_room!) : _groupStage(_room!),
                  ),
                  CallControls(
                    room: _room!,
                    service: widget.liveKitService,
                    role: widget.role,
                    showCamera: _showCamera,
                    onLeave: _leave,
                    onOpenChat: _openChat,
                    onError: _showError,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _liveStage(Room room) {
    Participant? host;
    final local = room.localParticipant;
    if (local?.identity == widget.roomInfo.hostId) {
      host = local;
    } else {
      for (final participant in room.remoteParticipants.values) {
        if (participant.identity == widget.roomInfo.hostId) {
          host = participant;
          break;
        }
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (host != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: VideoTile(participant: host),
          )
        else
          const Center(child: Text('Waiting for the host to publish…')),
        Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          height: 220,
          child: ChatOverlay(
            roomId: widget.roomInfo.id,
            apiClient: widget.apiClient,
          ),
        ),
      ],
    );
  }

  Widget _groupStage(Room room) {
    final participants = <Participant>[
      if (room.localParticipant != null) room.localParticipant!,
      ...room.remoteParticipants.values,
    ];
    if (participants.isEmpty) {
      return const Center(child: Text('Waiting for participants…'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: participants.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (context, index) =>
          VideoTile(participant: participants[index]),
    );
  }
}
