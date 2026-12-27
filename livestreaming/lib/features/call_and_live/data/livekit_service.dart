import 'package:livekit_client/livekit_client.dart';

import '../../../core/constants/api_constants.dart';
import '../../home/data/room_repository.dart';

class LiveKitService {
  LiveKitService(this._repository);

  final RoomRepository _repository;
  final Map<Room, CameraPosition> _cameraPositions = {};

  Future<Room> connect({
    required String roomId,
    required String role,
    required RoomType type,
  }) async {
    final credentials = await _repository.liveKitToken(roomId, role);
    final room = Room(
      roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true),
    );
    try {
      await room.connect(ApiConstants.liveKitUrl, credentials.token);
      if (role != 'viewer') {
        await room.localParticipant?.setMicrophoneEnabled(true);
        if (type != RoomType.audioCall) {
          await room.localParticipant?.setCameraEnabled(true);
        }
      }
      return room;
    } catch (_) {
      await room.dispose();
      rethrow;
    }
  }

  Future<void> toggleMicrophone(Room room) async {
    final participant = room.localParticipant;
    if (participant == null) return;
    await participant.setMicrophoneEnabled(!participant.isMicrophoneEnabled());
  }

  Future<void> toggleCamera(Room room) async {
    final participant = room.localParticipant;
    if (participant == null) return;
    await participant.setCameraEnabled(!participant.isCameraEnabled());
  }

  Future<void> flipCamera(Room room) async {
    final participant = room.localParticipant;
    if (participant == null) return;
    for (final publication in participant.videoTrackPublications) {
      final track = publication.track;
      if (track is LocalVideoTrack) {
        final position = _cameraPositions[room] ?? CameraPosition.front;
        final nextPosition = position == CameraPosition.front
            ? CameraPosition.back
            : CameraPosition.front;
        await track.setCameraPosition(nextPosition);
        _cameraPositions[room] = nextPosition;
        return;
      }
    }
  }

  Future<void> disconnect(Room room) async {
    _cameraPositions.remove(room);
    await room.disconnect();
    await room.dispose();
  }
}
