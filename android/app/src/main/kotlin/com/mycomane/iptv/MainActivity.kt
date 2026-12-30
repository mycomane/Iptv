package com.mycomane.iptv

import android.app.ActivityManager
import android.app.UiModeManager
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.ViewGroup
import androidx.core.content.FileProvider
import androidx.lifecycle.Lifecycle
import com.alexmercerind.media_kit_video.VideoLayer
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.QueryPurchasesParams
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var smallWindow: SmallWindow? = null

    /** Sur la télé, l'image joue dans une couche placée sous l'interface. */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!isTouch()) {
            findViewById<ViewGroup>(android.R.id.content).addView(VideoLayer(this), 0)
        }
    }

    override fun getTransparencyMode(): TransparencyMode =
        if (isTouch()) super.getTransparencyMode() else TransparencyMode.transparent

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        smallWindow?.onLeave()
    }

    override fun onPictureInPictureModeChanged(small: Boolean, config: Configuration) {
        super.onPictureInPictureModeChanged(small, config)
        // Fermée plutôt qu'agrandie : l'appli est déjà arrêtée.
        smallWindow?.onChanged(small, !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        smallWindow?.dispose()
        smallWindow = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (isTouch()) {
            smallWindow = SmallWindow(this, flutterEngine.dartExecutor.binaryMessenger)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "iptv/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "availableMemory" -> {
                        val info = ActivityManager.MemoryInfo()
                        getSystemService(ActivityManager::class.java).getMemoryInfo(info)
                        result.success(info.availMem)
                    }
                    "abi" -> result.success(Build.SUPPORTED_ABIS.first())
                    // Propre à cette appli; l'essai survit à une réinstallation.
                    "id" -> result.success(
                        Settings.Secure.getString(
                            contentResolver,
                            Settings.Secure.ANDROID_ID,
                        ),
                    )
                    "touch" -> result.success(isTouch())
                    "screen" -> result.success(screen())
                    "screenMode" -> {
                        window.attributes = window.attributes.apply {
                            preferredDisplayModeId = call.arguments as Int
                        }
                        result.success(null)
                    }
                    "install" -> {
                        try {
                            install(File(call.arguments as String))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("install", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "trivue/achats")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "dates" -> purchases(result)
                    // Google Play répond déjà avec ce que le compte Google a.
                    "sync" -> result.success(null)
                    else -> result.notImplemented()
                }
            }
    }

    /** Date d'achat de chaque article, selon Google Play sur cet appareil. */
    private fun purchases(result: MethodChannel.Result) {
        val billing = BillingClient.newBuilder(this)
            .setListener { _, _ -> }
            .enablePendingPurchases(
                PendingPurchasesParams.newBuilder().enableOneTimeProducts().build(),
            )
            .build()
        var answered = false
        fun answer(dates: Map<String, Long>?) = runOnUiThread {
            if (answered) return@runOnUiThread
            answered = true
            if (dates == null) {
                result.error("achats", null, null)
            } else {
                result.success(dates)
            }
            billing.endConnection()
        }
        billing.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(setup: BillingResult) {
                if (setup.responseCode != BillingClient.BillingResponseCode.OK) {
                    answer(null)
                    return
                }
                val wanted = QueryPurchasesParams.newBuilder()
                    .setProductType(BillingClient.ProductType.INAPP)
                    .build()
                billing.queryPurchasesAsync(wanted) { query, found ->
                    val ok = query.responseCode == BillingClient.BillingResponseCode.OK
                    answer(
                        if (!ok) null else found
                            .filter { it.purchaseState == Purchase.PurchaseState.PURCHASED }
                            .flatMap { p -> p.products.map { it to p.purchaseTime } }
                            .toMap(),
                    )
                }
            }

            override fun onBillingServiceDisconnected() {
                answer(null)
            }
        })
    }

    /** Téléphone ou tablette, plutôt qu'une télé ou un boîtier à manette. */
    private fun isTouch(): Boolean {
        val tv = getSystemService(UiModeManager::class.java).currentModeType ==
            Configuration.UI_MODE_TYPE_TELEVISION ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
        return !tv &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN)
    }

    /**
     * Rythmes offerts par la télé, sans changer de définition. Aucun sur un
     * téléphone, ni si l'utilisateur l'a refusé dans les réglages d'Android.
     */
    @Suppress("DEPRECATION")
    private fun screen(): Map<String, Any>? {
        if (isTouch()) return null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            getSystemService(DisplayManager::class.java).matchContentFrameRateUserPreference ==
            DisplayManager.MATCH_CONTENT_FRAMERATE_NEVER
        ) {
            return null
        }
        val display = windowManager.defaultDisplay
        val now = display.mode
        return mapOf(
            "current" to now.modeId,
            "modes" to display.supportedModes
                .filter {
                    it.physicalWidth == now.physicalWidth &&
                        it.physicalHeight == now.physicalHeight
                }
                .map { mapOf("id" to it.modeId, "rate" to it.refreshRate.toDouble()) },
        )
    }

    private fun install(apk: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.files", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }
}
