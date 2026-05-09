/// Voice input widget for recording and transcription

import 'package:flutter/material.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

/// Widget for voice input recording and transcription UI
class VoiceInputWidget extends StatefulWidget {
  final KeyboardTheme theme;
  final String recognizedLanguage;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final Function(VoiceInput) onTranscriptionReceived;
  final Function(VoiceRecognitionError)? onError;
  final VoiceRecordingState recordingState;
  final String? currentTranscription;
  final double? recordingProgress;

  const VoiceInputWidget({
    Key? key,
    required this.theme,
    this.recognizedLanguage = 'en',
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onTranscriptionReceived,
    this.onError,
    required this.recordingState,
    this.currentTranscription,
    this.recordingProgress,
  }) : super(key: key);

  @override
  State<VoiceInputWidget> createState() => _VoiceInputWidgetState();
}

class _VoiceInputWidgetState extends State<VoiceInputWidget>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final isRecording = widget.recordingState == VoiceRecordingState.recording;

    return Container(
      decoration: BoxDecoration(
        color: Color(theme.backgroundColor),
        borderRadius: BorderRadius.circular(theme.cornerRadius),
        border: Border.all(
          color: Color(theme.secondaryColor).withOpacity(0.3),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Title
          Text(
            'Voice Dictation',
            style: TextStyle(
              color: Color(theme.textColor),
              fontSize: theme.fontSize * 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          // Recording button with animation
          _buildRecordingButton(theme, isRecording),

          const SizedBox(height: 16),

          // Status display
          _buildStatusDisplay(theme),

          // Transcription display
          if (widget.currentTranscription != null &&
              widget.currentTranscription!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildTranscriptionDisplay(theme),
            ),

          // Progress bar
          if (widget.recordingProgress != null && isRecording)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildProgressBar(theme),
            ),

          // Action buttons
          const SizedBox(height: 16),
          _buildActionButtons(theme),
        ],
      ),
    );
  }

  Widget _buildRecordingButton(KeyboardTheme theme, bool isRecording) {
    return GestureDetector(
      onTap: isRecording ? widget.onStopRecording : widget.onStartRecording,
      child: ScaleTransition(
        scale: isRecording
            ? Tween(begin: 0.95, end: 1.05).animate(_pulseController)
            : AlwaysStoppedAnimation(1.0),
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isRecording
                ? const Color(0xFFE53935).withOpacity(0.2)
                : Color(theme.primaryColor).withOpacity(0.2),
            border: Border.all(
              color: isRecording
                  ? const Color(0xFFE53935)
                  : Color(theme.primaryColor),
              width: 3,
            ),
          ),
          child: Center(
            child: Icon(
              isRecording ? Icons.stop : Icons.mic,
              color: isRecording
                  ? const Color(0xFFE53935)
                  : Color(theme.primaryColor),
              size: 60,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusDisplay(KeyboardTheme theme) {
    final status = _getStatusText();
    final statusColor = _getStatusColor(theme);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: statusColor,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          status,
          style: TextStyle(
            color: statusColor,
            fontSize: theme.fontSize * 0.85,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTranscriptionDisplay(KeyboardTheme theme) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Color(theme.primaryColor).withOpacity(0.05),
        border: Border.all(
          color: Color(theme.secondaryColor).withOpacity(0.2),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Transcribed:',
            style: TextStyle(
              color: Color(theme.textColor).withOpacity(0.7),
              fontSize: theme.fontSize * 0.75,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.currentTranscription!,
            style: TextStyle(
              color: Color(theme.textColor),
              fontSize: theme.fontSize,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(KeyboardTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recording time',
          style: TextStyle(
            color: Color(theme.textColor).withOpacity(0.7),
            fontSize: theme.fontSize * 0.75,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: widget.recordingProgress ?? 0.0,
            backgroundColor: Color(theme.primaryColor).withOpacity(0.1),
            valueColor: AlwaysStoppedAnimation<Color>(
              Color(theme.primaryColor),
            ),
            minHeight: 6,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(KeyboardTheme theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Clear button
        _buildActionButton(
          icon: Icons.clear,
          label: 'Clear',
          onPressed: widget.onStopRecording,
          theme: theme,
          color: const Color(0xFFE53935),
        ),

        const SizedBox(width: 12),

        // Use button
        _buildActionButton(
          icon: Icons.check,
          label: 'Use Text',
          onPressed: () {
            if (widget.currentTranscription != null &&
                widget.currentTranscription!.isNotEmpty) {
              final voiceInput = VoiceInput(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                text: widget.currentTranscription!,
                recognizedLanguage: widget.recognizedLanguage,
                confidence: 0.9,
                commandType: VoiceCommandType.dictation,
                recordingDuration: const Duration(seconds: 5),
              );
              widget.onTranscriptionReceived(voiceInput);
            }
          },
          theme: theme,
          color: const Color(0xFF4CAF50),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required KeyboardTheme theme,
    required Color color,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            border: Border.all(
              color: color.withOpacity(0.5),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: theme.fontSize * 0.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getStatusText() {
    switch (widget.recordingState) {
      case VoiceRecordingState.idle:
        return 'Ready to record';
      case VoiceRecordingState.recording:
        return 'Recording...';
      case VoiceRecordingState.processing:
        return 'Processing speech...';
      case VoiceRecordingState.error:
        return 'Error occurred';
    }
  }

  Color _getStatusColor(KeyboardTheme theme) {
    switch (widget.recordingState) {
      case VoiceRecordingState.idle:
        return Color(theme.textColor).withOpacity(0.6);
      case VoiceRecordingState.recording:
        return const Color(0xFFE53935);
      case VoiceRecordingState.processing:
        return const Color(0xFFFFC107);
      case VoiceRecordingState.error:
        return const Color(0xFFE53935);
    }
  }
}
