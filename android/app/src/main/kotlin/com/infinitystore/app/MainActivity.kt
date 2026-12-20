// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Platform configuration for android/app/src/main/kotlin/com/infinitystore/app/MainActivity.kt.

package com.infinitystore.app

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.drawable.Drawable
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.util.Base64
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.FlutterInjector

class MainActivity : FlutterFragmentActivity() {
    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()



    private val mutedStreams = mutableSetOf<Int>()




    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applySystemBars()
    }




    private fun applySystemBars() {
        window.navigationBarColor = Color.WHITE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

            window.decorView.systemUiVisibility =
                window.decorView.systemUiVisibility or
                    View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
        }
    }


    private fun navInsetPx(): Int {
        val insets = window.decorView.rootWindowInsets ?: return 0
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            insets.getInsets(android.view.WindowInsets.Type.systemBars()).bottom
        } else {
            @Suppress("DEPRECATION")
            insets.systemWindowInsetBottom
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)


        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "infinity/system_bars")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apply" -> {
                        window.decorView.post { applySystemBars() }



                        result.success(navInsetPx())
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "infinity/voice_sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        play(call.argument<String>("asset") ?: "")
                        result.success(null)
                    }
                    "muteBeep" -> {
                        muteRecognizerBeep()
                        result.success(null)
                    }
                    "unmuteBeep" -> {
                        restoreStreams()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }




        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "infinity/upi_apps")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "list" -> {
                        try {
                            val pm = packageManager








                            val schemes = listOf(
                                "upi://pay",
                                "upi://",
                                "tez://pay",
                                "paytmmp://pay",
                            )
                            val seen = mutableSetOf<String>()
                            val out = mutableListOf<Map<String, String>>()
                            for (scheme in schemes) {
                                val intent = Intent(Intent.ACTION_VIEW)
                                intent.data = Uri.parse(scheme)
                                val infos = pm.queryIntentActivities(intent, 0)
                                for (info in infos) {
                                    val pkg = info.activityInfo.packageName
                                    if (pkg == packageName) continue
                                    if (!seen.add(pkg)) continue
                                    val label = try {
                                        pm.getApplicationLabel(
                                            pm.getApplicationInfo(pkg, 0)
                                        ).toString()
                                    } catch (_: Exception) {
                                        pkg
                                    }
                                    val iconPng = runCatching {
                                        val d = pm.getApplicationIcon(pkg)
                                        val size = 96
                                        val bmp = Bitmap.createBitmap(
                                            size, size, Bitmap.Config.ARGB_8888
                                        )
                                        val canvas = Canvas(bmp)
                                        d.setBounds(0, 0, size, size)
                                        d.draw(canvas)
                                        val bytes = ByteArrayOutputStream()
                                        bmp.compress(
                                            Bitmap.CompressFormat.PNG, 100, bytes
                                        )
                                        bmp.recycle()
                                        Base64.encodeToString(
                                            bytes.toByteArray(), Base64.NO_WRAP
                                        )
                                    }.getOrNull() ?: ""
                                    out.add(
                                        mapOf(
                                            "package" to pkg,
                                            "label" to label,
                                            "icon" to iconPng,
                                        )
                                    )
                                }
                            }
                            android.util.Log.i(
                                "UpiApps", "found ${out.size} upi apps"
                            )
                            result.success(out)
                        } catch (e: Exception) {
                            android.util.Log.e("UpiApps", "list failed", e)
                            result.success(emptyList<Map<String, String>>())
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun pool(): SoundPool = soundPool ?: SoundPool.Builder()
        .setMaxStreams(2)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()
        .also { soundPool = it }

    private fun play(asset: String) {
        if (asset.isEmpty()) return
        val pool = pool()
        val loaded = soundIds[asset]
        if (loaded != null) {
            pool.play(loaded, 1f, 1f, 1, 0, 1f)
            return
        }
        @Suppress("DEPRECATION")
        val key = asset

        val lookupKey = FlutterInjector.instance()
            .flutterLoader()
            .getLookupKeyForAsset(key)
        val fd = assets.openFd(lookupKey)
        pool.setOnLoadCompleteListener { p, id, status ->
            if (status == 0 && soundIds[asset] == id) p.play(id, 1f, 1f, 1, 0, 1f)
        }
        soundIds[asset] = pool.load(fd, 1)
        fd.close()
    }



    private var savedRingerMode: Int? = null











    private fun muteRecognizerBeep() {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        var needsVibrate = false
        for (stream in listOf(
            AudioManager.STREAM_MUSIC,
            AudioManager.STREAM_SYSTEM,
            AudioManager.STREAM_NOTIFICATION,
        )) {
            if (stream in mutedStreams) continue
            try {
                if (audio.isStreamMute(stream)) continue
                audio.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, 0)
                if (audio.isStreamMute(stream)) {
                    mutedStreams.add(stream)
                } else if (stream != AudioManager.STREAM_MUSIC) {
                    needsVibrate = true
                }
            } catch (_: SecurityException) {
                if (stream != AudioManager.STREAM_MUSIC) needsVibrate = true
            }
        }
        if (needsVibrate && savedRingerMode == null &&
            audio.ringerMode == AudioManager.RINGER_MODE_NORMAL
        ) {
            try {
                audio.ringerMode = AudioManager.RINGER_MODE_VIBRATE
                savedRingerMode = AudioManager.RINGER_MODE_NORMAL
            } catch (_: SecurityException) {
            }
        }
    }

    private fun restoreStreams() {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        for (stream in mutedStreams) {
            try {
                audio.adjustStreamVolume(stream, AudioManager.ADJUST_UNMUTE, 0)
            } catch (_: SecurityException) {
            }
        }
        mutedStreams.clear()
        savedRingerMode?.let { mode ->
            try {

                if (audio.ringerMode == AudioManager.RINGER_MODE_VIBRATE) {
                    audio.ringerMode = mode
                }
            } catch (_: SecurityException) {
            }
        }
        savedRingerMode = null
    }



    override fun onPause() {
        restoreStreams()
        super.onPause()
    }

    override fun onDestroy() {
        restoreStreams()
        soundPool?.release()
        soundPool = null
        super.onDestroy()
    }
}
