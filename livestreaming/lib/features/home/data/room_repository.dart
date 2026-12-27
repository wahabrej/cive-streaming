import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';

enum RoomType {
  live,
  audioCall,
  videoCall,
  groupCall;

  String get apiValue => switch (this) {
    RoomType.live => 'live',
    RoomType.audioCall => 'audio_call',
    RoomType.videoCall => 'video_call',
    RoomType.groupCall => 'group_call',
  };

  String get label => switch (this) {
    RoomType.live => 'Live stream',
    RoomType.audioCall => 'Audio call',
    RoomType.videoCall => 'Video call',
    RoomType.groupCall => 'Group call',
  };

  static RoomType fromApi(String value) => switch (value) {
    'live' => RoomType.live,
    'audio_call' => RoomType.audioCall,
    'video_call' => RoomType.videoCall,
    'group_call' => RoomType.groupCall,
    _ => throw FormatException('Unknown room type: $value'),
  };
}

class RoomInfo {
  const RoomInfo({
    required this.id,
    required this.roomName,
    required this.type,
    required this.title,
    required this.hostId,
    required this.isActive,
  });

  final String id;
  final String roomName;
  final RoomType type;
  final String title;
  final String hostId;
  final bool isActive;

  factory RoomInfo.fromJson(Map<String, dynamic> json) {
    return RoomInfo(
      id: json['id'] as String,
      roomName: json['room_name'] as String,
      type: RoomType.fromApi(json['room_type'] as String),
      title: json['title'] as String,
      hostId: json['host_id'] as String,
      isActive: json['is_active'] as bool,
    );
  }
}

class LiveKitCredentials {
  const LiveKitCredentials({required this.token, required this.roomName});

  final String token;
  final String roomName;

  factory LiveKitCredentials.fromJson(Map<String, dynamic> json) {
    return LiveKitCredentials(
      token: json['token'] as String,
      roomName: json['room_name'] as String,
    );
  }
}

class RoomException implements Exception {
  const RoomException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class RoomRepository {
  Future<List<RoomInfo>> activeRooms();
  Future<RoomInfo> createRoom(RoomType type, String title);
  Future<void> joinRoom(String roomId);
  Future<void> leaveRoom(String roomId);
  Future<void> endRoom(String roomId);
  Future<LiveKitCredentials> liveKitToken(String roomId, String role);
}

class ApiRoomRepository implements RoomRepository {
  const ApiRoomRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<List<RoomInfo>> activeRooms() async {
    try {
      final response = await _apiClient.dio.get<List<dynamic>>('/rooms/active');
      return response.data!
          .map((room) => RoomInfo.fromJson(room as Map<String, dynamic>))
          .toList();
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<RoomInfo> createRoom(RoomType type, String title) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/rooms',
        data: {'room_type': type.apiValue, 'title': title.trim()},
      );
      return RoomInfo.fromJson(response.data!);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> joinRoom(String roomId) async {
    try {
      await _apiClient.dio.post<void>('/rooms/$roomId/join');
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    try {
      await _apiClient.dio.post<void>('/rooms/$roomId/leave');
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> endRoom(String roomId) async {
    try {
      await _apiClient.dio.post<void>('/rooms/$roomId/end');
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<LiveKitCredentials> liveKitToken(String roomId, String role) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/livekit/token',
        data: {'room_id': roomId, 'role': role},
      );
      return LiveKitCredentials.fromJson(response.data!);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  RoomException _mapError(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic> && data['detail'] is String) {
      return RoomException(data['detail'] as String);
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const RoomException(
        'Cannot reach Live Connect. Check that the backend is running and '
        'your API URL uses your Mac LAN IP.',
      );
    }
    return const RoomException('Could not complete this room request.');
  }
}
