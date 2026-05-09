/// HTTP client for voice service communication
///
/// Handles all API calls to the Python FastAPI voice service

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

/// Voice API client
class VoiceServiceClient {
  final String baseUrl;
  final Duration timeout;
  final http.Client httpClient;

  VoiceServiceClient({
    this.baseUrl = 'http://localhost:8000',
    this.timeout = const Duration(seconds: 30),
    http.Client? httpClient,
  }) : httpClient = httpClient ?? http.Client();

  /// Health check - verify service is running
  Future<bool> healthCheck() async {
    try {
      final response =
          await httpClient.get(Uri.parse('$baseUrl/health')).timeout(timeout);

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Process audio file and convert to text
  ///
  /// [audioPath]: Local path to audio file
  /// [language]: Optional language code for hint
  /// [autoDetectLanguage]: Detect language first when no hint is provided.
  Future<VoiceInput> processAudio(
    String audioPath, {
    String? language,
    bool autoDetectLanguage = true,
  }) async {
    try {
      final languageHint = language ??
          (autoDetectLanguage ? await detectLanguage(audioPath) : null);
      final uri = Uri.parse('$baseUrl/api/v1/voice/transcribe');
      final request = http.MultipartRequest('POST', uri);

      // Add audio file
      request.files.add(
        await http.MultipartFile.fromPath('audio', audioPath),
      );

      // Add language hint if provided
      if (languageHint != null) {
        request.fields['language'] = languageHint;
      }

      final streamedResponse = await request.send().timeout(timeout);

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode != 200) {
        throw VoiceServiceException(
          'Failed to process audio: ${response.statusCode}',
          response.body,
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return VoiceInput.fromJson(json['data'] as Map<String, dynamic>);
    } catch (e) {
      throw VoiceServiceException(
        'Audio processing error',
        e.toString(),
      );
    }
  }

  /// Detect language from audio
  ///
  /// [audioPath]: Local path to audio file
  Future<String> detectLanguage(String audioPath) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/voice/detect-language');
      final request = http.MultipartRequest('POST', uri);

      request.files.add(
        await http.MultipartFile.fromPath('audio', audioPath),
      );

      final streamedResponse = await request.send().timeout(timeout);

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode != 200) {
        throw VoiceServiceException(
          'Failed to detect language: ${response.statusCode}',
          response.body,
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json['language'] as String;
    } catch (e) {
      throw VoiceServiceException(
        'Language detection error',
        e.toString(),
      );
    }
  }

  /// Process voice command
  ///
  /// [audioPath]: Local path to audio file
  /// [context]: Optional context for better command recognition
  Future<VoiceInput> processVoiceCommand(
    String audioPath, {
    String? context,
    bool autoDetectLanguage = true,
  }) async {
    try {
      final languageHint =
          autoDetectLanguage ? await detectLanguage(audioPath) : null;
      final uri = Uri.parse('$baseUrl/api/v1/voice/command');
      final request = http.MultipartRequest('POST', uri);

      request.files.add(
        await http.MultipartFile.fromPath('audio', audioPath),
      );

      if (context != null) {
        request.fields['context'] = context;
      }

      if (languageHint != null) {
        request.fields['language'] = languageHint;
      }

      final streamedResponse = await request.send().timeout(timeout);

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode != 200) {
        throw VoiceServiceException(
          'Failed to process command: ${response.statusCode}',
          response.body,
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return VoiceInput.fromJson(json['data'] as Map<String, dynamic>);
    } catch (e) {
      throw VoiceServiceException(
        'Voice command processing error',
        e.toString(),
      );
    }
  }

  /// Get list of supported languages
  Future<List<Map<String, dynamic>>> getSupportedLanguages() async {
    try {
      final response = await httpClient
          .get(Uri.parse('$baseUrl/api/v1/voice/languages'))
          .timeout(timeout);

      if (response.statusCode != 200) {
        throw VoiceServiceException(
          'Failed to fetch languages: ${response.statusCode}',
          response.body,
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(
        json['languages'] as List,
      );
    } catch (e) {
      throw VoiceServiceException(
        'Language list error',
        e.toString(),
      );
    }
  }

  /// Get service status and configuration
  Future<Map<String, dynamic>> getStatus() async {
    try {
      final response = await httpClient
          .get(Uri.parse('$baseUrl/api/v1/status'))
          .timeout(timeout);

      if (response.statusCode != 200) {
        throw VoiceServiceException(
          'Failed to get status: ${response.statusCode}',
          response.body,
        );
      }

      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      throw VoiceServiceException(
        'Status check error',
        e.toString(),
      );
    }
  }

  /// Close the HTTP client
  void close() {
    httpClient.close();
  }
}

/// Exception for voice service errors
class VoiceServiceException implements Exception {
  final String message;
  final String? details;

  VoiceServiceException(this.message, [this.details]);

  @override
  String toString() =>
      'VoiceServiceException: $message${details != null ? '\n$details' : ''}';
}
