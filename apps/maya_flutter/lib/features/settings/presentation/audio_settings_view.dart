import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../../../core/services/audio_recording_service.dart';
import '../data/recordings_repository.dart';

class AudioSettingsView extends StatefulWidget {
  const AudioSettingsView({super.key});

  @override
  State<AudioSettingsView> createState() => _AudioSettingsViewState();
}

class _AudioSettingsViewState extends State<AudioSettingsView> {
  final _recordingService = AudioRecordingService();
  final _recordingsRepo = RecordingsRepository();

  double _inputVolume = 0.8;
  double _outputVolume = 0.6;
  String _selectedMic = 'Default System Microphone';
  String _selectedOutput = 'Realtek(R) Audio (Speakers)';

  bool _isRecording = false;
  bool _isTesting = false;
  double _currentAmplitude = 0.0;
  List<RecordingEntry> _recordings = [];
  StreamSubscription<Amplitude>? _amplitudeSub;

  final List<String> _mics = [
    'Default System Microphone',
    'USB Audio Device (HyperX QuadCast)',
    'Logitech Webcam C920',
  ];

  final List<String> _outputs = [
    'Realtek(R) Audio (Speakers)',
    'USB Audio Device (Headphones)',
    'Display Port (LG HDR 4K)',
  ];

  @override
  void initState() {
    super.initState();
    _loadRecordings();
  }

  @override
  void dispose() {
    _amplitudeSub?.cancel();
    _recordingService.dispose();
    super.dispose();
  }

  Future<void> _loadRecordings() async {
    final items = await _recordingsRepo.listRecordings();
    if (mounted) {
      setState(() => _recordings = items);
    }
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _recordingService.stopRecording();
      _amplitudeSub?.cancel();
      setState(() {
        _isRecording = false;
        _currentAmplitude = 0.0;
      });
      await _loadRecordings();
    } else {
      final hasPermission = await _recordingService.hasPermission();
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission denied.')),
          );
        }
        return;
      }

      await _recordingService.startRecording('VoiceNote');
      _amplitudeSub = _recordingService.onAmplitudeChanged().listen((amp) {
        if (mounted) {
          setState(() => _currentAmplitude = amp.current);
        }
      });
      setState(() => _isRecording = true);
    }
  }

  Future<void> _playRecording(String path) async {
    // Playback via system default player (audioplayers removed to fix Windows NuGet build issue)
    // TODO: integrate just_audio or platform channel for playback
    debugPrint('Play recording: $path');
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Input Configuration'),
          const SizedBox(height: 16),
          _buildCard([
            _buildDeviceSelector(
              'Microphone',
              Icons.mic_rounded,
              _selectedMic,
              _mics,
              (val) => setState(() => _selectedMic = val!),
            ),
            const SizedBox(height: 24),
            _buildVolumeSlider(
              'Input Volume',
              _inputVolume,
              (val) => setState(() => _inputVolume = val),
              Icons.graphic_eq_rounded,
            ),
            const SizedBox(height: 16),
            _buildTestingIndicator(),
            const SizedBox(height: 24),
            Center(
              child: FilledButton.icon(
                onPressed: _toggleRecording,
                icon: Icon(_isRecording
                    ? Icons.stop_rounded
                    : Icons.fiber_manual_record_rounded),
                label:
                    Text(_isRecording ? 'Stop Recording' : 'Quick Record Test'),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _isRecording ? colorScheme.error : colorScheme.primary,
                  foregroundColor: _isRecording
                      ? colorScheme.onError
                      : colorScheme.onPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 32),
          _buildSectionHeader('Output Configuration'),
          const SizedBox(height: 16),
          _buildCard([
            _buildDeviceSelector(
              'Output Device',
              Icons.speaker_group_rounded,
              _selectedOutput,
              _outputs,
              (val) => setState(() => _selectedOutput = val!),
            ),
            const SizedBox(height: 24),
            _buildVolumeSlider(
              'Output Volume',
              _outputVolume,
              (val) => setState(() => _outputVolume = val),
              Icons.volume_up_rounded,
            ),
            const SizedBox(height: 24),
            Center(
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() => _isTesting = true);
                  Future.delayed(const Duration(seconds: 3), () {
                    if (mounted) setState(() => _isTesting = false);
                  });
                },
                icon: Icon(
                    _isTesting ? Icons.stop_rounded : Icons.play_arrow_rounded),
                label: Text(_isTesting ? 'Testing...' : 'Test Output Sound'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 32),
          _buildSectionHeader('Recent Recordings'),
          const SizedBox(height: 16),
          _buildCard([
            if (_recordings.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('No recordings found.'),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _recordings.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final rec = _recordings[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.music_note_rounded,
                          color: colorScheme.primary, size: 20),
                    ),
                    title: Text(rec.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle:
                        Text('${rec.formattedDate} · ${rec.formattedSize}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => _playRecording(rec.path),
                          icon: const Icon(Icons.play_circle_outline_rounded),
                        ),
                        IconButton(
                          onPressed: () async {
                            await _recordingsRepo.deleteRecording(rec.path);
                            await _loadRecordings();
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ]),
          const SizedBox(height: 32),
          _buildSectionHeader('Advanced Settings'),
          const SizedBox(height: 16),
          _buildCard([
            _buildToggleRow('Noise Cancellation',
                'Reduce background noise during recordings', true),
            const Divider(height: 24),
            _buildToggleRow('Echo Suppression',
                'Prevent audio feedback from output devices', true),
            const Divider(height: 24),
            _buildToggleRow('Automatic Gain Control',
                'Adjust microphone sensitivity automatically', false),
            const Divider(height: 24),
            _buildDetailRow(
                'Audio Port', 'Physical Port: Front Panel / USB 3.0'),
          ]),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildDeviceSelector(
    String label,
    IconData icon,
    String selectedValue,
    List<String> options,
    void Function(String?) onChanged,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: colorScheme.primary),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedValue,
              isExpanded: true,
              items: options
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVolumeSlider(String label, double value,
      void Function(double) onChanged, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${(value * 100).toInt()}%',
                style: TextStyle(
                    color: colorScheme.primary, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
            Expanded(
              child: Slider(
                value: value,
                onChanged: onChanged,
                activeColor: colorScheme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTestingIndicator() {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text('Mic Level',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _isRecording
                        ? (_currentAmplitude + 40) / 40
                        : 0.0, // Normalize -40 to 0 range
                    backgroundColor: colorScheme.outlineVariant,
                    valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                    minHeight: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToggleRow(String title, String subtitle, bool value) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        Switch.adaptive(value: value, onChanged: (_) {}),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(value, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
