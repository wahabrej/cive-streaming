import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import 'room_chat.dart';

class ChatOverlay extends StatelessWidget {
  const ChatOverlay({required this.roomId, required this.apiClient, super.key});

  final String roomId;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return RoomChat(roomId: roomId, apiClient: apiClient, compact: true);
  }
}
