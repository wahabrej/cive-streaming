import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.userId,
    required this.email,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String email;
  final String body;
  final DateTime createdAt;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      email: json['email'] as String,
      body: json['body'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class ChatException implements Exception {
  const ChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatWsService {
  ChatWsService(this._apiClient);

  final ApiClient _apiClient;
  final _messages = StreamController<ChatMessage>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;

  Stream<ChatMessage> get messages => _messages.stream;

  Future<List<ChatMessage>> history(String roomId) async {
    try {
      final response = await _apiClient.dio.get<List<dynamic>>(
        '/chat/messages/$roomId',
      );
      return response.data!
          .map(
            (message) => ChatMessage.fromJson(message as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (error) {
      final detail = error.response?.data;
      if (detail is Map<String, dynamic> && detail['detail'] is String) {
        throw ChatException(detail['detail'] as String);
      }
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw const ChatException(
          'Chat history is unavailable. Check your network and try again.',
        );
      }
      throw const ChatException('Could not load chat history.');
    }
  }

  Future<void> connect(String roomId) async {
    final token = await _apiClient.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const ChatException('Please sign in again to join chat.');
    }

    final base = Uri.parse(ApiConstants.wsBaseUrl);
    final uri = base.replace(
      path: '${base.path.replaceFirst(RegExp(r'/$'), '')}/ws/chat/$roomId',
      queryParameters: {'token': token},
    );
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    _subscription = channel.stream.listen(
      _handleMessage,
      onError: (Object error, StackTrace stackTrace) {
        _messages.addError(
          const ChatException(
            'Chat connection was interrupted. Reconnect to continue.',
          ),
          stackTrace,
        );
      },
      onDone: () {
        _messages.addError(
          const ChatException('Chat disconnected. Reopen chat to reconnect.'),
        );
      },
    );

    try {
      await channel.ready.timeout(const Duration(seconds: 8));
    } on SocketException {
      throw const ChatException(
        'Could not connect to chat. Check the backend and your network.',
      );
    } on TimeoutException {
      throw const ChatException('Chat connection timed out. Please try again.');
    } on WebSocketChannelException {
      throw const ChatException(
        'Could not connect to chat. Check the backend and your network.',
      );
    }
  }

  void _handleMessage(dynamic data) {
    if (data is! String) return;
    final decoded = jsonDecode(data);
    if (decoded is! Map<String, dynamic>) return;
    if (decoded['type'] == 'error') {
      _messages.addError(
        ChatException(decoded['detail'] as String? ?? 'Chat error'),
      );
    } else if (decoded['type'] == 'message') {
      _messages.add(ChatMessage.fromJson(decoded));
    }
  }

  void send(String body) {
    final channel = _channel;
    if (channel == null) {
      throw const ChatException('Chat is not connected. Reopen chat to retry.');
    }
    final message = body.trim();
    if (message.isEmpty) return;
    if (message.length > 2000) {
      throw const ChatException('Messages must be 2,000 characters or fewer.');
    }
    channel.sink.add(jsonEncode({'body': message}));
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _channel?.sink.close(status.goingAway);
    await _messages.close();
  }
}
