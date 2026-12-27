import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/network/api_client.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/call_and_live/data/livekit_service.dart';
import 'features/home/data/room_repository.dart';

void main() {
  const storage = FlutterSecureStorage();
  final apiClient = ApiClient(storage: storage);
  final repository = ApiAuthRepository(apiClient: apiClient, storage: storage);
  final roomRepository = ApiRoomRepository(apiClient);
  final liveKitService = LiveKitService(roomRepository);

  runApp(
    LiveConnectApp(
      repository: repository,
      roomRepository: roomRepository,
      liveKitService: liveKitService,
      apiClient: apiClient,
    ),
  );
}

class LiveConnectApp extends StatelessWidget {
  const LiveConnectApp({
    required this.repository,
    required this.roomRepository,
    required this.liveKitService,
    required this.apiClient,
    super.key,
  });

  final AuthRepository repository;
  final RoomRepository roomRepository;
  final LiveKitService liveKitService;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Live Connect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6657E8),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F7FB),
        useMaterial3: true,
      ),
      home: AuthGate(
        repository: repository,
        roomRepository: roomRepository,
        liveKitService: liveKitService,
        apiClient: apiClient,
      ),
    );
  }
}
