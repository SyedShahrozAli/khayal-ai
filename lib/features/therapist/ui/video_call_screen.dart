import 'dart:async';

import 'package:daily_flutter/daily_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/therapist.dart';
import '../repository/therapist_repository.dart';

class VideoCallScreen extends ConsumerStatefulWidget {
  const VideoCallScreen({required this.appointment, super.key});

  final SeekerAppointment appointment;

  @override
  ConsumerState<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends ConsumerState<VideoCallScreen> {
  CallClient? _client;
  StreamSubscription<Event>? _events;
  final Map<ParticipantId, VideoViewController> _videoControllers = {};
  bool _consent = false;
  bool _bothConsented = false;
  bool _busy = false;
  bool _microphoneEnabled = true;
  bool _cameraEnabled = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _consent = widget.appointment.transcriptionConsentedByCurrentUser;
    _bothConsented = widget.appointment.transcriptionConsentedByBoth;
  }

  Future<void> _updateConsent(bool accepted) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final both = await ref
          .read(therapistRepositoryProvider)
          .setTranscriptionConsent(widget.appointment.id, accepted);
      if (!mounted) return;
      setState(() {
        _consent = accepted;
        _bothConsented = both;
      });
      ref.invalidate(seekerAppointmentsProvider);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save your choice: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    CallClient? client;
    var phase = 'requesting a secure call token';
    try {
      final join = await ref
          .read(therapistRepositoryProvider)
          .createMeetingToken(widget.appointment.id);
      phase = 'starting the video client';
      client = await CallClient.create();
      _client = client;
      _events = client.events.listen((_) {
        if (!mounted) return;
        setState(() {});
        _syncVideoTracks();
      });
      phase = 'joining the video room';
      await client.join(url: Uri.parse(join.roomUrl), token: join.token);
      // Daily requests camera and microphone permissions as part of joining.
      // Avoid a second native input update here: a permission or media-device
      // error must not tear down a call that has already joined successfully.
      if (mounted) {
        setState(() {
          _cameraEnabled = true;
          _microphoneEnabled = true;
        });
        _syncVideoTracks();
      }
    } catch (error, stackTrace) {
      debugPrint('[VideoCallScreen] Failed while $phase: $error');
      debugPrintStack(stackTrace: stackTrace);
      await _events?.cancel();
      _events = null;
      if (client != null) await client.dispose();
      _client = null;
      if (mounted) {
        setState(
          () => _error = 'Could not join this session while $phase: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _syncVideoTracks() {
    final client = _client;
    if (client == null) return;
    final participants = client.participants.all;
    for (final participant in participants.values) {
      final controller = _videoControllers.putIfAbsent(
        participant.id,
        VideoViewController.new,
      );
      unawaited(controller.setTrack(participant.media?.camera.track));
    }
    for (final id in _videoControllers.keys.toList()) {
      if (!participants.containsKey(id)) {
        _videoControllers.remove(id)?.dispose();
      }
    }
  }

  Future<void> _toggleMicrophone() async {
    final next = !_microphoneEnabled;
    await _client?.setInputsEnabled(microphone: next);
    if (mounted) setState(() => _microphoneEnabled = next);
  }

  Future<void> _toggleCamera() async {
    final next = !_cameraEnabled;
    await _client?.setInputsEnabled(camera: next);
    if (mounted) setState(() => _cameraEnabled = next);
  }

  Future<void> _leave() async {
    final client = _client;
    if (client == null) return;
    setState(() => _busy = true);
    try {
      await client.leave();
    } catch (_) {}
    await _events?.cancel();
    _events = null;
    await client.dispose();
    _client = null;
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    _videoControllers.clear();
    if (mounted) {
      ref.invalidate(seekerAppointmentsProvider);
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    final client = _client;
    if (client != null) {
      unawaited(client.leave().whenComplete(client.dispose));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final client = _client;
    final participants =
        client?.participants.all.values.toList() ?? const <Participant>[];
    return Scaffold(
      appBar: AppBar(
        title: Text('Session with ${widget.appointment.therapistName}'),
      ),
      body: SafeArea(
        child: client == null
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Icon(Icons.video_call_outlined, size: 56),
                  const SizedBox(height: 16),
                  Text(
                    'Private video session',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your call is private. Transcription only starts if both you and your therapist agree.',
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _consent,
                            onChanged: _busy
                                ? null
                                : (value) => _updateConsent(value ?? false),
                            title: const Text(
                              'I agree to transcription and AI note drafts',
                            ),
                            subtitle: const Text(
                              'The transcript is used to prepare a private therapist note and a separate note for you. Your therapist must review and share your note before it appears in your account.',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _bothConsented
                                ? 'Both participants have consented. The transcript will be processed after the call.'
                                : 'If either participant does not agree, the call can still happen without transcription.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _busy ? null : _join,
                    icon: const Icon(Icons.video_call_outlined),
                    label: Text(_busy ? 'Connecting...' : 'Join video call'),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(
                    child: participants.isEmpty
                        ? const Center(
                            child: Text(
                              'Waiting for the other participant to join...',
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: participants.length > 1
                                      ? 2
                                      : 1,
                                  childAspectRatio: 0.78,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemCount: participants.length,
                            itemBuilder: (context, index) {
                              final participant = participants[index];
                              final controller =
                                  _videoControllers[participant.id];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: ColoredBox(
                                  color: Colors.black87,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (controller != null &&
                                          participant.media?.camera.track !=
                                              null)
                                        VideoView(
                                          controller: controller,
                                          fit: VideoViewFit.cover,
                                        )
                                      else
                                        const Center(
                                          child: Icon(
                                            Icons.person_outline,
                                            color: Colors.white,
                                            size: 52,
                                          ),
                                        ),
                                      Positioned(
                                        left: 10,
                                        right: 10,
                                        bottom: 10,
                                        child: Text(
                                          participant.info.username ??
                                              'Participant',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          onPressed: _toggleMicrophone,
                          icon: Icon(
                            _microphoneEnabled ? Icons.mic : Icons.mic_off,
                          ),
                          tooltip: _microphoneEnabled
                              ? 'Mute microphone'
                              : 'Unmute microphone',
                        ),
                        const SizedBox(width: 12),
                        IconButton.filledTonal(
                          onPressed: _toggleCamera,
                          icon: Icon(
                            _cameraEnabled
                                ? Icons.videocam
                                : Icons.videocam_off,
                          ),
                          tooltip: _cameraEnabled
                              ? 'Turn camera off'
                              : 'Turn camera on',
                        ),
                        const SizedBox(width: 16),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          onPressed: _busy ? null : _leave,
                          icon: const Icon(Icons.call_end),
                          tooltip: 'Leave call',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
