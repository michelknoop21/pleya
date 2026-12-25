package nl.michelknoop.pleya

import android.content.Context
import android.net.wifi.WifiManager
import android.util.Log

/**
 * The Wi-Fi multicast lock behind the search of the Companion Remote. Without it
 * the packet filter drops the broadcast beacons of a computer or Apple TV.
 *
 * Held only while the Dart side searches and the app is visible: leaving the app
 * lets it go, coming back to a search that still runs takes it again.
 */
class BeaconMulticastLock(context: Context) {
  private val lock: WifiManager.MulticastLock? =
    (context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager)
      ?.createMulticastLock("pleya:beacons")
      ?.apply { setReferenceCounted(false) }

  private var wanted = false
  private var appVisible = true

  fun setWanted(value: Boolean) {
    wanted = value
    update()
  }

  fun setAppVisible(value: Boolean) {
    appVisible = value
    update()
  }

  private fun update() {
    val lock = lock ?: return
    val hold = wanted && appVisible
    if (hold == lock.isHeld) return
    try {
      if (hold) lock.acquire() else lock.release()
    } catch (e: RuntimeException) {
      // Never let a search fail on the lock; it still runs without it.
      Log.w("BeaconMulticastLock", "Could not change the multicast lock", e)
    }
  }
}
