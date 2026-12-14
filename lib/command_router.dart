import 'package:android_intent_plus/android_intent.dart';

enum RoboAction {
  cameraFront, cameraBack, takePhoto,
  videoRecord, openVideos, screenshot, unknown
}

class CommandRouter {
  static RoboAction parse(String raw) {
    final t = raw
        .toLowerCase()
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    bool has(List<String> w) => w.any((x) => t.contains(x));
    if (has(['سكرين', 'لقطه الشاشه', 'screenshot'])) {
      return RoboAction.screenshot;
    }
    if (has(['التقط', 'صوره'])) return RoboAction.takePhoto;
    if (has(['اماميه', 'سيلفي'])) return RoboAction.cameraFront;
    if (has(['خلفيه'])) return RoboAction.cameraBack;
    if (has(['تسجيل'])) return RoboAction.videoRecord;
    if (has(['فيديو'])) return RoboAction.openVideos;
    if (has(['كاميرا'])) return RoboAction.cameraBack;
    return RoboAction.unknown;
  }

  static Future<String> run(RoboAction a) async {
    switch (a) {
      case RoboAction.cameraFront:
        await const AndroidIntent(
          action: 'android.media.action.STILL_IMAGE_CAMERA',
          arguments: {
            'android.intent.extras.CAMERA_FACING': 1,
            'android.intent.extra.USE_FRONT_CAMERA': true,
          },
        ).launch();
        return 'فتحت الكاميرا الأمامية';
      case RoboAction.cameraBack:
      case RoboAction.takePhoto:
        await const AndroidIntent(
          action: 'android.media.action.STILL_IMAGE_CAMERA',
        ).launch();
        return 'فتحت الكاميرا';
      case RoboAction.videoRecord:
        await const AndroidIntent(
          action: 'android.media.action.VIDEO_CAMERA',
        ).launch();
        return 'فتحت تسجيل الفيديو';
      case RoboAction.openVideos:
        await const AndroidIntent(
          action: 'android.intent.action.VIEW',
          data: 'content://media/external/video/media',
          type: 'video/*',
        ).launch();
        return 'فتحت الفيديوهات';
      case RoboAction.screenshot:
        return 'السكرين شوت لاحقا';
      case RoboAction.unknown:
        return 'ما فهمت الأمر';
    }
  }
}
