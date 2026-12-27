import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_repository.dart';
import '../../call_and_live/data/livekit_service.dart';
import '../../call_and_live/presentation/group_call_screen.dart';
import '../../call_and_live/presentation/live_room_screen.dart';
import '../data/room_repository.dart';
import 'create_room_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.user,
    required this.onSignOut,
    required this.roomRepository,
    required this.liveKitService,
    required this.apiClient,
    super.key,
  });

  final AuthUser user;
  final Future<void> Function() onSignOut;
  final RoomRepository roomRepository;
  final LiveKitService liveKitService;
  final ApiClient apiClient;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<RoomInfo> _rooms = const [];
  String? _error;
  bool _loading = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rooms = await widget.roomRepository.activeRooms();
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _createRoom([RoomType initialType = RoomType.live]) async {
    final request = await showDialog<CreateRoomRequest>(
      context: context,
      builder: (_) => CreateRoomDialog(initialType: initialType),
    );
    if (request == null) return;

    setState(() => _creating = true);
    try {
      final room = await widget.roomRepository.createRoom(
        request.type,
        request.title,
      );
      if (!mounted) return;
      await _openRoom(room);
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _openRoom(RoomInfo room) async {
    final isHost = room.hostId == widget.user.id;
    try {
      if (!isHost) await widget.roomRepository.joinRoom(room.id);
      if (!mounted) return;
      final role = isHost
          ? 'host'
          : room.type == RoomType.live
          ? 'viewer'
          : 'speaker';
      final screen = room.type == RoomType.live
          ? LiveRoomScreen(
              room: room,
              role: role,
              roomRepository: widget.roomRepository,
              liveKitService: widget.liveKitService,
              apiClient: widget.apiClient,
            )
          : GroupCallScreen(
              room: room,
              role: role,
              roomRepository: widget.roomRepository,
              liveKitService: widget.liveKitService,
              apiClient: widget.apiClient,
            );
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => screen));
      await _loadRooms();
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Connect'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRooms,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
          children: [
            Text(
              'Good to see you',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.user.email,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 24),
            _QuickActions(
              onCreateRoom: _creating ? null : () => _createRoom(RoomType.live),
              onStartCall: _creating
                  ? null
                  : () => _createRoom(RoomType.videoCall),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rooms happening now',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh rooms',
                  onPressed: _loading ? null : _loadRooms,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _RoomError(message: _error!, onRetry: _loadRooms)
            else if (_rooms.isEmpty)
              const _EmptyRooms()
            else
              ..._rooms.map(
                (room) => _RoomCard(
                  room: room,
                  isHost: room.hostId == widget.user.id,
                  onTap: () => _openRoom(room),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _creating ? null : _createRoom,
        icon: _creating
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add),
        label: const Text('Create room'),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onCreateRoom, required this.onStartCall});

  final VoidCallback? onCreateRoom;
  final VoidCallback? onStartCall;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionCard(
            icon: Icons.sensors_rounded,
            title: 'Go live',
            onTap: onCreateRoom,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionCard(
            icon: Icons.video_call_outlined,
            title: 'Start a call',
            onTap: onStartCall,
          ),
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 28,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 18),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.room,
    required this.isHost,
    required this.onTap,
  });

  final RoomInfo room;
  final bool isHost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = room.type == RoomType.live;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: isLive
              ? theme.colorScheme.errorContainer
              : theme.colorScheme.primaryContainer,
          child: Icon(
            isLive ? Icons.fiber_manual_record : Icons.call,
            color: isLive ? theme.colorScheme.error : theme.colorScheme.primary,
          ),
        ),
        title: Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${room.type.label}${isHost ? ' · You host' : ''}'),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}

class _EmptyRooms extends StatelessWidget {
  const _EmptyRooms();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 42),
      child: Column(
        children: [
          Icon(Icons.sensors_off_outlined, size: 42),
          SizedBox(height: 12),
          Text('No active rooms yet. Start one and invite a friend.'),
        ],
      ),
    );
  }
}

class _RoomError extends StatelessWidget {
  const _RoomError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 36),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
