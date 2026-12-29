package com.mycomane.iptv

import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Rect
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.util.Rational
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Image dans l'image : Android rapetisse l'appli elle-même. Même canal que sur
 * l'iPhone; voir floating_window.dart.
 */
class SmallWindow(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "trivue/pip")
    private val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
        activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    /** Un lecteur est ouvert. */
    private var ready = false
    private var live = false
    private var paused = true
    private var shape = Rational(16, 9)
    private var focus: AudioFocusRequest? = null

    /** Arrêté par une autre appli, qui rendra le son ensuite. */
    private var interrupted = false

    private val touches = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            interrupted = false
            when (val step = intent.getDoubleExtra(STEP, 0.0)) {
                0.0 -> channel.invokeMethod("playing", paused)
                else -> channel.invokeMethod("skip", step)
            }
        }
    }

    init {
        if (supported) {
            ContextCompat.registerReceiver(
                activity,
                touches,
                IntentFilter(ACTION),
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
        }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "enable" -> {
                    ready = supported
                    live = call.argument<Boolean>("live") ?: false
                    paused = true
                    shape = Rational(16, 9)
                    refresh()
                    result.success(ready)
                }
                "disable" -> {
                    ready = false
                    paused = true
                    interrupted = false
                    refresh()
                    result.success(null)
                }
                "update" -> {
                    val now = call.argument<Boolean>("paused") ?: true
                    if (now != paused) {
                        paused = now
                        refresh()
                    }
                    result.success(null)
                }
                "shape" -> {
                    shape(call.argument<Int>("width") ?: 0, call.argument<Int>("height") ?: 0)
                    result.success(null)
                }
                "start" -> result.success(open())
                else -> result.notImplemented()
            }
        }
    }

    /** L'usager quitte l'appli. Depuis Android 12, le système s'en charge. */
    fun onLeave() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && ready && !paused) open()
    }

    fun onChanged(small: Boolean, stopped: Boolean) {
        if (small) channel.invokeMethod("open", null) else channel.invokeMethod("closed", stopped)
    }

    fun dispose() {
        if (!supported) return
        activity.unregisterReceiver(touches)
        ready = false
        paused = true
        interrupted = false
        listen()
    }

    private fun open(): Boolean {
        if (!ready || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            activity.enterPictureInPictureMode(params())
        } catch (e: IllegalStateException) {
            false // Interdite dans les réglages d'Android.
        }
    }

    private fun refresh() {
        if (!supported || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        listen()
        try {
            activity.setPictureInPictureParams(params())
        } catch (e: IllegalStateException) {
            // Rien à préparer : elle ne s'ouvrira pas.
        }
    }

    /** Android refuse une fenêtre plus allongée que 2,39 pour 1. */
    private fun shape(width: Int, height: Int) {
        if (width <= 0 || height <= 0) return
        val ratio = width.toDouble() / height
        val next = when {
            ratio > 2.39 -> Rational(239, 100)
            ratio < 1 / 2.39 -> Rational(100, 239)
            else -> Rational(width, height)
        }
        if (next == shape) return
        shape = next
        refresh()
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun params(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(shape)
            .setActions(buttons())
        if (!activity.isInPictureInPictureMode) builder.setSourceRectHint(picture())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(ready && !paused)
        }
        return builder.build()
    }

    /** Où est l'image dans l'écran, pour que la fenêtre parte de là. */
    private fun picture(): Rect? {
        val screen = activity.window.decorView
        if (screen.width == 0 || screen.height == 0) return null
        val ratio = shape.toDouble()
        val width = minOf(screen.width.toDouble(), screen.height * ratio)
        val height = width / ratio
        val left = ((screen.width - width) / 2).toInt()
        val top = ((screen.height - height) / 2).toInt()
        return Rect(left, top, left + width.toInt(), top + height.toInt())
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun buttons(): List<RemoteAction> {
        val main = if (paused) {
            button(0, android.R.drawable.ic_media_play, R.string.lire, 0.0)
        } else {
            button(0, android.R.drawable.ic_media_pause, R.string.pause, 0.0)
        }
        if (live) return listOf(main)
        return listOf(
            button(1, android.R.drawable.ic_media_rew, R.string.reculer, -10.0),
            main,
            button(2, android.R.drawable.ic_media_ff, R.string.avancer, 30.0),
        )
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun button(id: Int, icon: Int, label: Int, step: Double): RemoteAction {
        val text = activity.getString(label)
        val touch = PendingIntent.getBroadcast(
            activity,
            id,
            Intent(ACTION).setPackage(activity.packageName).putExtra(STEP, step),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return RemoteAction(Icon.createWithResource(activity, icon), text, text, touch)
    }

    /**
     * Prend le son pendant la lecture, et met en pause quand une autre appli ou
     * un appel le demande : deux vidéos ne parlent pas en même temps.
     */
    private fun listen() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val audio = activity.getSystemService(AudioManager::class.java)
        val playing = ready && !paused
        if (playing) interrupted = false
        if (playing && focus == null) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MOVIE)
                        .build(),
                )
                .setOnAudioFocusChangeListener(::onFocus)
                .build()
            focus = request
            audio.requestAudioFocus(request)
        } else if (!playing && !interrupted) {
            focus?.let(audio::abandonAudioFocusRequest)
            focus = null
        }
    }

    private fun onFocus(change: Int) {
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                interrupted = false
                focus = null
                if (!paused) channel.invokeMethod("playing", false)
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> if (!paused) {
                interrupted = true
                channel.invokeMethod("playing", false)
            }
            AudioManager.AUDIOFOCUS_GAIN -> if (interrupted) {
                interrupted = false
                channel.invokeMethod("playing", true)
            }
        }
    }

    private companion object {
        const val ACTION = "com.mycomane.iptv.PETITE_FENETRE"
        const val STEP = "pas"
    }
}
