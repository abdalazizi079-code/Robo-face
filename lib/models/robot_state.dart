enum FaceEmotion {
  neutral, happy, sad, angry, surprised, sleepy, wink, thinking, listening, speaking
}

enum RobotScreen { face, clock, camera, weather }

class ParsedReply {
  const ParsedReply({required this.text, required this.emotion, this.action});
  final String text;
  final FaceEmotion emotion;
  final String? action;
}
