import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../home/data/room_repository.dart';
import '../data/livekit_service.dart';
import 'call_room_screen.dart';

class GroupCallScreen extends StatelessWidget {
  const GroupCallScreen({
    required this.room,
    required this.role,
    required this.roomRepository,
    required this.liveKitService,
    required this.apiClient,
    super.key,
  });

  final RoomInfo room;
  final String role;
  final RoomRepository roomRepository;
  final LiveKitService liveKitService;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return CallRoomScreen(
      roomInfo: room,
      role: role,
      roomRepository: roomRepository,
      liveKitService: liveKitService,
      apiClient: apiClient,
    );
  }
}
