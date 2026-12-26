package com.sare.secure_nfc_pay

import android.app.Activity
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Translucent popup activity launched by Android OS when the user taps their
 * tap@tan ISO 14443-4 smart card directly on the Android home screen.
 * Shows a floating confirmation dialog to activate whichever card is active
 * in the Cards wallet. In-app NFC flows bypass this automatically via Reader Mode.
 */
class CardTapPopupActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.sare.secure_nfc_pay/nfc_popup"
        private val SELECT_TAPAT_AID = byteArrayOf(
            0x00,
            0xA4.toByte(),
            0x04,
            0x00,
            0x0A,
            0xF0.toByte(),
            0x74,
            0x61,
            0x70,
            0x61,
            0x74,
            0x61,
            0x6E,
            0x01,
            0x01,
            0x00,
        )
    }

    private var methodChannel: MethodChannel? = null
    private var latestPayload: Map<String, Any> = emptyMap()

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode {
        return FlutterActivityLaunchConfigs.BackgroundMode.transparent
    }

    override fun getInitialRoute(): String {
        return "/nfc-quick-activate"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        if (TapatanNfcContext.shouldSuppressPopup()) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            super.onCreate(savedInstanceState)
            disableWindowTransition(isOpen = true)
            finishAndRemoveTaskSafe()
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
        )
        window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
        super.onCreate(savedInstanceState)
        TapatanNfcContext.enableHighRefreshRate(this)
        TapatanNfcContext.registerPopup(this)
        disableWindowTransition(isOpen = true)
        dispatchTapIntent(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (TapatanNfcContext.shouldSuppressPopup()) {
            finishAndRemoveTaskSafe()
            return
        }
        disableWindowTransition(isOpen = true)
        setIntent(intent)
        dispatchTapIntent(intent, notifyFlutter = true)
    }

    override fun onDestroy() {
        TapatanNfcContext.unregisterPopup(this)
        super.onDestroy()
    }

    fun dismissQuietly() {
        finishAndRemoveTaskSafe()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialTapPayload" -> {
                        if (latestPayload.isEmpty()) {
                            dispatchTapIntent(intent, notifyFlutter = false)
                        }
                        result.success(latestPayload)
                    }
                    "dismissPopup" -> {
                        result.success(true)
                        finishAndRemoveTaskSafe()
                    }
                    "openMainApp" -> {
                        TapatanNfcContext.unregisterPopup(this)
                        val launch = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP
                        }
                        startActivity(launch)
                        result.success(true)
                        finishAndRemoveTaskSafe()
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun finish() {
        super.finish()
        disableWindowTransition(isOpen = false)
    }

    private fun disableWindowTransition(isOpen: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            overrideActivityTransition(
                if (isOpen) Activity.OVERRIDE_TRANSITION_OPEN else Activity.OVERRIDE_TRANSITION_CLOSE,
                R.anim.popup_no_anim,
                R.anim.popup_no_anim,
            )
        } else {
            @Suppress("DEPRECATION")
            overridePendingTransition(R.anim.popup_no_anim, R.anim.popup_no_anim)
        }
    }

    private fun finishAndRemoveTaskSafe() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            finishAndRemoveTask()
        } else {
            finish()
        }
        disableWindowTransition(isOpen = false)
    }

    private fun dispatchTapIntent(intent: Intent?, notifyFlutter: Boolean) {
        val tag = extractNfcTag(intent)
        if (tag == null) {
            latestPayload = mapOf(
                "hasTag" to false,
                "uid" to "",
                "isTapatanCard" to false,
                "detectedAtMs" to System.currentTimeMillis(),
            )
            if (notifyFlutter) {
                methodChannel?.invokeMethod("onNewCardTap", latestPayload)
            }
            return
        }

        val uid = tag.id?.joinToString(":") { "%02X".format(it) } ?: ""
        val detectedAt = System.currentTimeMillis()
        latestPayload = mapOf(
            "hasTag" to true,
            "uid" to uid,
            "isTapatanCard" to false,
            "detectedAtMs" to detectedAt,
        )
        if (notifyFlutter) {
            methodChannel?.invokeMethod("onNewCardTap", latestPayload)
        }

        Thread {
            var isTapatanCard = false
            val isoDep = IsoDep.get(tag)
            if (isoDep != null) {
                try {
                    isoDep.timeout = 450
                    isoDep.connect()
                    val resp = isoDep.transceive(SELECT_TAPAT_AID)
                    if (resp != null && resp.size >= 2) {
                        val sw1 = resp[resp.size - 2].toInt() and 0xFF
                        val sw2 = resp[resp.size - 1].toInt() and 0xFF
                        isTapatanCard = (sw1 == 0x90 && sw2 == 0x00)
                    }
                } catch (_: Exception) {
                    // Tag moved before handshake completed; Flutter still auto-arms via UID.
                } finally {
                    try {
                        isoDep.close()
                    } catch (_: Exception) {}
                }
            }
            if (isTapatanCard) {
                val verifiedPayload = mapOf(
                    "hasTag" to true,
                    "uid" to uid,
                    "isTapatanCard" to true,
                    "detectedAtMs" to detectedAt,
                )
                runOnUiThread {
                    latestPayload = verifiedPayload
                    methodChannel?.invokeMethod("onNewCardTap", verifiedPayload)
                }
            }
        }.start()
    }

    @Suppress("DEPRECATION")
    private fun extractNfcTag(intent: Intent?): Tag? {
        if (intent == null) return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(NfcAdapter.EXTRA_TAG, Tag::class.java)
        } else {
            intent.getParcelableExtra(NfcAdapter.EXTRA_TAG)
        }
    }
}
