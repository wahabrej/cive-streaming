import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import 'room_chat.dart';

class ChatRoomScreen extends StatelessWidget {
  const ChatRoomScreen({
    required this.roomId,
    required this.title,
    required this.apiClient,
    super.key,
  });

  final String roomId;
  final String title;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RoomChat(roomId: roomId, apiClient: apiClient),
    );
  }
}
