package com.sare.secure_nfc_pay

import android.os.SystemClock
import java.lang.ref.WeakReference

/**
 * Shared in-process NFC foreground context so [CardTapPopupActivity] never
 * launches or coexists while the user is inside the main app or while any
 * in-app ISO-7816 NFC scanning flow (Sign-In, Arm, Tap-to-Pay, Send/Receive,
 * Sync) is active or cooling down.
 */
object TapatanNfcContext {
    private const val POST_SCAN_COOLDOWN_MS = 1800L

    @Volatile
    var isMainAppVisible: Boolean = false
        private set

    @Volatile
    var isMainAppResumed: Boolean = false
        private set

    @Volatile
    var isInAppScanActive: Boolean = false
        private set

    @Volatile
    private var lastInAppScanEndedElapsedMs: Long = 0L

    @Volatile
    private var activePopupRef: WeakReference<CardTapPopupActivity>? = null

    fun onMainStarted() {
        isMainAppVisible = true
        dismissActivePopup()
    }

    fun onMainResumed() {
        isMainAppVisible = true
        isMainAppResumed = true
        dismissActivePopup()
    }

    fun onMainPaused() {
        isMainAppResumed = false
    }

    fun onMainStopped() {
        isMainAppResumed = false
        isMainAppVisible = false
    }

    fun setInAppScanActive(active: Boolean) {
        isInAppScanActive = active
        if (active) {
            dismissActivePopup()
        } else {
            lastInAppScanEndedElapsedMs = SystemClock.elapsedRealtime()
        }
    }

    fun registerPopup(activity: CardTapPopupActivity) {
        activePopupRef = WeakReference(activity)
    }

    fun unregisterPopup(activity: CardTapPopupActivity) {
        val current = activePopupRef?.get()
        if (current == null || current === activity) {
            activePopupRef = null
        }
    }

    /**
     * Requests the highest supported display refresh rate (90-120Hz+) matching
     * the current physical panel resolution so animations run at native VRR/HFR.
     */
    @Suppress("DEPRECATION")
    fun enableHighRefreshRate(activity: android.app.Activity) {
        try {
            if (android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.M) return
            val display = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
                activity.display
            } else {
                activity.windowManager.defaultDisplay
            } ?: return
            val currentMode = display.mode
            val bestMode = display.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate }
                ?: currentMode
            val lp = activity.window.attributes
            if (lp.preferredDisplayModeId != bestMode.modeId ||
                lp.preferredRefreshRate != bestMode.refreshRate
            ) {
                lp.preferredDisplayModeId = bestMode.modeId
                lp.preferredRefreshRate = bestMode.refreshRate
                activity.window.attributes = lp
            }
        } catch (_: Exception) {}
    }

    fun dismissActivePopup() {
        val popup = activePopupRef?.get() ?: return
        activePopupRef = null
        popup.runOnUiThread {
            if (!popup.isFinishing && !popup.isDestroyed) {
                popup.dismissQuietly()
            }
        }
    }

    fun shouldSuppressPopup(): Boolean {
        if (isMainAppVisible || isMainAppResumed || isInAppScanActive) {
            return true
        }
        val endedAt = lastInAppScanEndedElapsedMs
        if (endedAt > 0L && (SystemClock.elapsedRealtime() - endedAt) < POST_SCAN_COOLDOWN_MS) {
            return true
        }
        return false
    }
}
