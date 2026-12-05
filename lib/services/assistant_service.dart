import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/robot_state.dart';

class AssistantService {
  final http.Client _client;
  AssistantService({http.Client? client}) : _client = client ?? http.Client();

  Future<ParsedReply> ask(String message, {String? userName}) async {
    final response = await _client.post(
      Uri.parse(RoboConfig.assistantEndpoint),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'message': message,
        'userName': userName,
        'systemPrompt': RoboConfig.systemPrompt,
      }),
    ).timeout(const Duration(seconds: 35));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Assistant server returned ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return parseTaggedReply((data['reply'] ?? '').toString());
  }

  ParsedReply parseTaggedReply(String raw) {
    var text = raw.trim();
    FaceEmotion emotion = FaceEmotion.neutral;
    String? action;

    final emotionMatch = RegExp(r'\[(happy|sad|angry|surprised|thinking|neutral)\]',
            caseSensitive: false)
        .firstMatch(text);
    if (emotionMatch != null) {
      final tag = emotionMatch.group(1)!.toLowerCase();
      emotion = FaceEmotion.values.firstWhere(
        (e) => e.name == tag,
        orElse: () => FaceEmotion.neutral,
      );
      text = text.replaceFirst(emotionMatch.group(0)!, '').trim();
    }

    final actionMatch = RegExp(
      r'\[(look_left|look_right|look_up|nod|shake)\]',
      caseSensitive: false,
    ).firstMatch(text);
    if (actionMatch != null) {
      action = actionMatch.group(1)!.toLowerCase();
      text = text.replaceFirst(actionMatch.group(0)!, '').trim();
    }
    return ParsedReply(text: text, emotion: emotion, action: action);
  }

  void dispose() => _client.close();
}
