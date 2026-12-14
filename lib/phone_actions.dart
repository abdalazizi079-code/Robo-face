import 'package:flutter/services.dart';

class PhoneActions {
  static const _ch = MethodChannel('robo/native');

  static String _n(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  static const _alias = {
    'واتساب': 'whatsapp', 'تيك توك': 'tiktok', 'تيكتوك': 'tiktok',
    'يوتيوب': 'youtube', 'انستغرام': 'instagram', 'سناب': 'snapchat',
    'تلغرام': 'telegram', 'تليجرام': 'telegram', 'كروم': 'chrome',
    'خرائط': 'maps', 'فيسبوك': 'facebook', 'نتفلكس': 'netflix',
    'كلود': 'claude', 'اعدادات': 'settings', 'الاعدادات': 'settings',
    'الساعه': 'clock', 'الحاسبه': 'calculator',
  };

  static Future<String?> tryHandle(String raw) async {
    final t = _n(raw);
    bool has(List<String> w) => w.any((x) => t.contains(x));
    try {
      if (has(['اسكت', 'كتم', 'اصمت'])) {
        await _ch.invokeMethod('volume', {'dir': 'mute'});
        return 'كتمت الصوت';
      }
      if (t.contains('صوت') && has(['ارفع', 'زود', 'علي'])) {
        await _ch.invokeMethod('volume', {'dir': 'up'});
        return 'رفعت الصوت';
      }
      if (t.contains('صوت') && has(['خفض', 'نزل', 'قلل'])) {
        await _ch.invokeMethod('volume', {'dir': 'down'});
        return 'خفضت الصوت';
      }
      if (has(['كاميرا', 'فيديو', 'تسجيل', 'سكرين', 'صوره', 'التقط'])) {
        return null;
      }
      final m = RegExp(r'(افتح|شغل|اطلق)\s+(.+)').firstMatch(t);
      if (m == null) return null;
      final name = m.group(2)!
          .replaceAll('تطبيق', '')
          .replaceAll('برنامج', '')
          .trim();
      if (name.isEmpty) return null;
      final en = _alias[name] ?? name;
      var r = await _ch.invokeMethod<String>('openApp', {'name': en});
      if (r == 'notfound' && en != name) {
        r = await _ch.invokeMethod<String>('openApp', {'name': name});
      }
      final ok = r != null && r.startsWith('opened');
      return ok ? 'فتحت $name' : 'ما لقيت تطبيق $name';
    } catch (e) {
      return 'تعذر تنفيذ الأمر';
    }
  }
}
