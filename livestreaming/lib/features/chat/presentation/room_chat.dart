import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/chat_ws_service.dart';

class RoomChat extends StatefulWidget {
  const RoomChat({
    required this.roomId,
    required this.apiClient,
    this.compact = false,
    super.key,
  });

  final String roomId;
  final ApiClient apiClient;
  final bool compact;

  @override
  State<RoomChat> createState() => _RoomChatState();
}

class _RoomChatState extends State<RoomChat> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  ChatWsService? _service;
  StreamSubscription<ChatMessage>? _subscription;
  String? _error;
  bool _loading = true;
  bool _connected = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    unawaited(_subscription?.cancel());
    unawaited(_service?.dispose());
    super.dispose();
  }

  Future<void> _connect() async {
    final service = ChatWsService(widget.apiClient);
    _service = service;
    _subscription = service.messages.listen(
      _addMessage,
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _connected = false;
          _error = error.toString();
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _connected = false);
      },
    );

    try {
      await service.connect(widget.roomId);
      if (mounted) setState(() => _connected = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }

    try {
      final history = await service.history(widget.roomId);
      if (!mounted) return;
      setState(() {
        for (final message in history) {
          if (_messages.every((existing) => existing.id != message.id)) {
            _messages.add(message);
          }
        }
        _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
    } catch (error) {
      if (mounted) setState(() => _error ??= error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _addMessage(ChatMessage message) {
    if (!mounted || _messages.any((existing) => existing.id == message.id)) {
      return;
    }
    setState(() => _messages.add(message));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _retry() async {
    await _subscription?.cancel();
    await _service?.dispose();
    if (!mounted) return;
    setState(() {
      _error = null;
      _loading = true;
      _connected = false;
    });
    await _connect();
  }

  void _send() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    try {
      _service?.send(text);
      _messageController.clear();
    } on ChatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: widget.compact ? 240 : null,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: widget.compact
            ? const BorderRadius.vertical(top: Radius.circular(20))
            : null,
        border: widget.compact
            ? Border.all(color: theme.colorScheme.outlineVariant)
            : null,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Live chat',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.circle,
                  size: 10,
                  color: _connected ? Colors.green : theme.colorScheme.error,
                ),
                const SizedBox(width: 6),
                Text(_connected ? 'Connected' : 'Offline'),
                if (_error != null)
                  IconButton(
                    tooltip: 'Reconnect chat',
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _error!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                ? const Center(child: Text('Be the first to say hello'))
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: RichText(
                          text: TextSpan(
                            style: theme.textTheme.bodyMedium,
                            children: [
                              TextSpan(
                                text: '${message.email.split('@').first}: ',
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextSpan(text: message.body),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    enabled: _connected,
                    maxLength: 2000,
                    maxLines: 1,
                    decoration: const InputDecoration(
                      hintText: 'Write a message',
                      counterText: '',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: _connected ? _send : null,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
