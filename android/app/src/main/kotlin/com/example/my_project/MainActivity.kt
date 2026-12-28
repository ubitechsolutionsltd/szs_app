package com.simulizi.ruhundwa

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    // SoundPool takes no audio focus, so a story or another app's music is never interrupted.
    private val uiSoundPool: SoundPool by lazy {
        SoundPool.Builder()
            .setMaxStreams(2)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
            .apply {
                setOnLoadCompleteListener { pool, id, status -> if (status == 0) pool.play(id, 1f, 1f, 1, 0, 1f) }
            }
    }
    private val uiSounds = HashMap<String, Int>()

    private fun playUiSound(asset: String) {
        // UI sounds stay silent on vibrate / silent, like the system's own.
        if (getSystemService(AudioManager::class.java).ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        val loaded = uiSounds[asset]
        if (loaded != null) {
            uiSoundPool.play(loaded, 1f, 1f, 1, 0, 1f)
            return
        }
        val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)
        assets.openFd(key).use { uiSounds[asset] = uiSoundPool.load(it, 1) }
    }

    override fun onDestroy() {
        if (uiSounds.isNotEmpty()) uiSoundPool.release()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "szs/sfx")
            .setMethodCallHandler { call, result ->
                val asset = call.arguments as? String
                if (call.method == "play" && asset != null) {
                    try {
                        playUiSound(asset)
                        result.success(null)
                    } catch (e: java.io.IOException) {
                        result.error("sfx", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
        // Empties secure storage when its contents can no longer be decrypted (see SecureStorageHealth in Dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "szs/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "reset") {
                    result.success(getSharedPreferences("FlutterSecureStorage", MODE_PRIVATE).edit().clear().commit())
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "szs/app")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "version" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val build = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(mapOf("version" to info.versionName, "build" to build.toString()))
                    }
                    // Fails for a copy that was not installed from Google Play.
                    "updateAvailable" -> AppUpdateManagerFactory.create(applicationContext).appUpdateInfo
                        .addOnSuccessListener {
                            when (it.updateAvailability()) {
                                UpdateAvailability.UPDATE_NOT_AVAILABLE -> result.success(false)
                                UpdateAvailability.UNKNOWN -> result.success(null)
                                else -> result.success(true)
                            }
                        }
                        .addOnFailureListener { result.error("update", it.message, null) }
                    else -> result.notImplemented()
                }
            }
        // Android 13+ hides the playback notification (and its lock-screen controls) until the user has granted
        // POST_NOTIFICATIONS, so the app asks for it the first time something plays.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "szs/notifications")
            .setMethodCallHandler { call, result ->
                if (call.method == "requestPermission") {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4711)
                    }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }
}
