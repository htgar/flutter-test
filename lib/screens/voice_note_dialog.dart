import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';
import 'package:provider/provider.dart';
import 'package:doc_vault/providers/app_provider.dart';
import 'dart:io';

class VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String? _currentRecordingPath;

  bool get isRecording => _isRecording;

  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  Future<String?> startRecording(String audioDir) async {
    if (_isRecording) return null;

    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) {
      throw Exception('Microphone permission not granted');
    }

    final uuid = const Uuid().v4();
    _currentRecordingPath = '$audioDir/$uuid.m4a';

    await _recorder.start(
      const RecordConfig(),
      path: _currentRecordingPath!,
    );
    _isRecording = true;
    return _currentRecordingPath;
  }

  Future<String?> stopRecording() async {
    if (!_isRecording) return null;

    final path = await _recorder.stop();
    _isRecording = false;
    return path;
  }

  Future<void> cancelRecording() async {
    if (!_isRecording) return;

    await _recorder.stop();
    if (_currentRecordingPath != null) {
      final file = File(_currentRecordingPath!);
      if (await file.exists()) {
        await file.delete();
      }
    }
    _isRecording = false;
    _currentRecordingPath = null;
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }
}

class VoiceNoteDialog extends StatefulWidget {
  const VoiceNoteDialog({super.key});

  @override
  State<VoiceNoteDialog> createState() => _VoiceNoteDialogState();
}

class _VoiceNoteDialogState extends State<VoiceNoteDialog> {
  final VoiceRecorder _recorder = VoiceRecorder();
  bool _isRecording = false;
  Duration _duration = Duration.zero;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Voice Note'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _isRecording ? Icons.mic : Icons.mic_none,
            size: 64,
            color: _isRecording ? Colors.red : Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            _formatDuration(_duration),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            _isRecording ? 'Recording...' : 'Tap to start recording',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _recorder.cancelRecording();
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isRecording ? _stopRecording : _startRecording,
          child: Text(_isRecording ? 'Stop' : 'Record'),
        ),
      ],
    );
  }

  Future<void> _startRecording() async {
    try {
      final provider = context.read<AppProvider>();
      await _recorder.startRecording(provider.audioPath);
      setState(() => _isRecording = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start recording: $e')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    final path = await _recorder.stopRecording();
    setState(() {
      _isRecording = false;
      _duration = Duration.zero;
    });

    if (path != null && mounted) {
      Navigator.pop(context, path);
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }
}
