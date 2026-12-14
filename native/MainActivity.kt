package com.robo.robo_face

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "robo/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "volume" -> result.success(volume(call.argument<String>("dir") ?: ""))
                    "openApp" -> result.success(openApp(call.argument<String>("name") ?: ""))
                    else -> result.notImplemented()
                }
            }
    }

    private fun volume(dir: String): String {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val d = when (dir) {
            "up" -> AudioManager.ADJUST_RAISE
            "down" -> AudioManager.ADJUST_LOWER
            else -> AudioManager.ADJUST_MUTE
        }
        am.adjustStreamVolume(AudioManager.STREAM_MUSIC, d, AudioManager.FLAG_SHOW_UI)
        return "ok"
    }

    private fun openApp(name: String): String {
        val pm = packageManager
        val q = name.trim().lowercase()
        if (q.isEmpty()) return "empty"
        val main = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        for (ri in pm.queryIntentActivities(main, 0)) {
            val label = ri.loadLabel(pm).toString().lowercase()
            if (label.contains(q) || q.contains(label)) {
                val i = pm.getLaunchIntentForPackage(ri.activityInfo.packageName)
                if (i != null) {
                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(i)
                    return "opened:" + label
                }
            }
        }
        return "notfound"
    }
}
