import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

class OpenAiApiException implements Exception {
  const OpenAiApiException(this.message);

  final String message;

  @override
  String toString() => 'OpenAiApiException: $message';
}

class OpenAiApiClient {
  OpenAiApiClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  Future<RockAnalysis> analyzeRockImage({
    required Uint8List imageBytes,
    required String mimeType,
    String model = AppConfig.openAiModel,
  }) async {
    final imageBase64 = base64Encode(imageBytes);
    final response = await createChatCompletionWithMessages(
      model: model,
      responseFormat: {'type': 'json_object'},
      messages: [
        {
          'role': 'user',
          'content': [
            {
              'type': 'text',
              'text':
                  'Analyze this rock/mineral photo. Return only valid JSON with these string keys: '
                  'mineralType, professionalName, alternativeOne, alternativeTwo, '
                  'sampleImagePrompt, description. sampleImagePrompt should describe a clear '
                  'reference photo of the most likely mineral for image generation.',
            },
            {
              'type': 'image_url',
              'image_url': {'url': 'data:$mimeType;base64,$imageBase64'},
            },
          ],
        },
      ],
    );

    final decoded = _decodeJsonObject(response);
    return RockAnalysis.fromJson(decoded);
  }

  Future<Uint8List> createRockSampleImage({
    required String prompt,
    String model = AppConfig.openAiImageModel,
  }) async {
    final apiKey = AppConfig.openAiApiKey;

    final uri = Uri.parse('${AppConfig.openAiBaseUrl}/images/generations');
    final response = await _httpClient.post(
      uri,
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'prompt': prompt,
        'size': '1024x1024',
        'quality': 'low',
      }),
    );

    final decoded = _decodeResponse(response);
    final data = decoded['data'];
    if (data is! List || data.isEmpty) {
      throw const OpenAiApiException(
        'OpenAI image response did not include data.',
      );
    }

    final firstImage = data.first;
    if (firstImage is! Map<String, Object?> ||
        firstImage['b64_json'] is! String) {
      throw const OpenAiApiException('OpenAI image response was malformed.');
    }

    return base64Decode(firstImage['b64_json']! as String);
  }

  Future<String> createChatCompletion({
    required String prompt,
    String model = AppConfig.openAiModel,
  }) {
    return createChatCompletionWithMessages(
      messages: [
        {'role': 'user', 'content': prompt},
      ],
      model: model,
    );
  }

  Future<String> createChatCompletionWithMessages({
    required List<Map<String, Object?>> messages,
    String model = AppConfig.openAiModel,
    Map<String, Object?>? responseFormat,
  }) async {
    final apiKey = AppConfig.openAiApiKey;

    final requestBody = <String, Object?>{'model': model, 'messages': messages};
    if (responseFormat != null) {
      requestBody['response_format'] = responseFormat;
    }

    final uri = Uri.parse('${AppConfig.openAiBaseUrl}/chat/completions');
    final response = await _httpClient.post(
      uri,
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(requestBody),
    );

    final decoded = _decodeResponse(response);

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const OpenAiApiException(
        'OpenAI response did not include choices.',
      );
    }

    final firstChoice = choices.first;
    if (firstChoice is! Map<String, Object?>) {
      throw const OpenAiApiException('OpenAI response choice was malformed.');
    }

    final message = firstChoice['message'];
    if (message is! Map<String, Object?> || message['content'] is! String) {
      throw const OpenAiApiException('OpenAI response message was malformed.');
    }

    return message['content']! as String;
  }

  Map<String, Object?> _decodeResponse(http.Response response) {
    final decoded = jsonDecode(response.body) as Map<String, Object?>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'];
      if (error is Map<String, Object?> && error['message'] is String) {
        throw OpenAiApiException(error['message']! as String);
      }
      throw OpenAiApiException(
        'OpenAI request failed with ${response.statusCode}.',
      );
    }

    return decoded;
  }

  Map<String, Object?> _decodeJsonObject(String content) {
    final trimmed = content.trim();
    final withoutFence = trimmed
        .replaceFirst(RegExp(r'^```json\s*'), '')
        .replaceFirst(RegExp(r'^```\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '');
    final decoded = jsonDecode(withoutFence) as Map<String, Object?>;
    return decoded;
  }

  void close() {
    _httpClient.close();
  }
}

class RockAnalysis {
  const RockAnalysis({
    required this.mineralType,
    required this.professionalName,
    required this.alternativeOne,
    required this.alternativeTwo,
    required this.sampleImagePrompt,
    required this.description,
  });

  final String mineralType;
  final String professionalName;
  final String alternativeOne;
  final String alternativeTwo;
  final String sampleImagePrompt;
  final String description;

  factory RockAnalysis.fromJson(Map<String, Object?> json) {
    return RockAnalysis(
      mineralType: _readString(json, 'mineralType'),
      professionalName: _readString(json, 'professionalName'),
      alternativeOne: _readString(json, 'alternativeOne'),
      alternativeTwo: _readString(json, 'alternativeTwo'),
      sampleImagePrompt: _readString(json, 'sampleImagePrompt'),
      description: _readString(json, 'description'),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'mineralType': mineralType,
      'professionalName': professionalName,
      'alternativeOne': alternativeOne,
      'alternativeTwo': alternativeTwo,
      'sampleImagePrompt': sampleImagePrompt,
      'description': description,
    };
  }

  static String _readString(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    throw OpenAiApiException('OpenAI response was missing "$key".');
  }
}
