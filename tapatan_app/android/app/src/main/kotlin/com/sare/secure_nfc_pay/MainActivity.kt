package com.sare.secure_nfc_pay

import android.nfc.NfcAdapter
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val NFC_CONTEXT_CHANNEL = "com.sare.secure_nfc_pay/nfc_context"
        private const val IDLE_READER_FLAGS =
            NfcAdapter.FLAG_READER_NFC_A or
                NfcAdapter.FLAG_READER_NFC_B or
                NfcAdapter.FLAG_READER_NFC_F or
                NfcAdapter.FLAG_READER_NFC_V or
                NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK or
                NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS
    }

    private var idleReaderGuardActive = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NFC_CONTEXT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setInAppScanActive" -> {
                    val active = (call.arguments as? Boolean) ?: false
                    TapatanNfcContext.setInAppScanActive(active)
                    if (active) {
                        // Let nfc_manager.enableReaderMode atomically swap the
                        // ReaderCallback without creating a window gap.
                        idleReaderGuardActive = false
                    } else if (TapatanNfcContext.isMainAppResumed) {
                        runOnUiThread { enableIdleReaderGuard() }
                    }
                    result.success(true)
                }
                "isMainAppInForeground" -> {
                    result.success(TapatanNfcContext.isMainAppVisible)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        TapatanNfcContext.enableHighRefreshRate(this)
    }

    override fun onStart() {
        super.onStart()
        TapatanNfcContext.onMainStarted()
    }

    override fun onResume() {
        super.onResume()
        TapatanNfcContext.enableHighRefreshRate(this)
        TapatanNfcContext.onMainResumed()
        if (!TapatanNfcContext.isInAppScanActive) {
            enableIdleReaderGuard()
        }
    }

    override fun onPause() {
        TapatanNfcContext.onMainPaused()
        disableIdleReaderGuard()
        super.onPause()
    }

    override fun onStop() {
        TapatanNfcContext.onMainStopped()
        super.onStop()
    }

    override fun onDestroy() {
        TapatanNfcContext.onMainStopped()
        super.onDestroy()
    }

    private fun enableIdleReaderGuard() {
        if (isFinishing || isDestroyed) return
        val adapter = NfcAdapter.getDefaultAdapter(this) ?: return
        if (!adapter.isEnabled) return
        try {
            adapter.enableReaderMode(
                this,
                { /* Silently absorb card taps while inside tap@tan */ },
                IDLE_READER_FLAGS,
                null,
            )
            idleReaderGuardActive = true
        } catch (_: Exception) {
            idleReaderGuardActive = false
        }
    }

    private fun disableIdleReaderGuard() {
        if (!idleReaderGuardActive) return
        try {
            NfcAdapter.getDefaultAdapter(this)?.disableReaderMode(this)
        } catch (_: Exception) {
        } finally {
            idleReaderGuardActive = false
        }
    }
}
