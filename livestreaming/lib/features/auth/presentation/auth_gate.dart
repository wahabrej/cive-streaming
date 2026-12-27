import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/auth_repository.dart';
import '../../call_and_live/data/livekit_service.dart';
import '../../home/data/room_repository.dart';
import '../../home/presentation/home_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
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
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AuthUser? _user;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await widget.repository.restoreSession();
      if (!mounted) return;
      setState(() {
        _user = user;
        _loading = false;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _authenticate(
    String email,
    String password,
    bool register,
  ) async {
    final user = register
        ? await widget.repository.register(email, password)
        : await widget.repository.signIn(email, password);
    if (!mounted) return;
    setState(() => _user = user);
  }

  Future<void> _signOut() async {
    await widget.repository.signOut();
    if (!mounted) return;
    setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 40),
                const SizedBox(height: 16),
                Text(_error.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _restoreSession,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_user case final user?) {
      return HomeScreen(
        user: user,
        onSignOut: _signOut,
        roomRepository: widget.roomRepository,
        liveKitService: widget.liveKitService,
        apiClient: widget.apiClient,
      );
    }

    return LoginScreen(onAuthenticate: _authenticate);
  }
}
