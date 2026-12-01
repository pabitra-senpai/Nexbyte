package io.nexbyte.app

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * Settings > App icon. The home-screen icon is chosen by which launcher alias is enabled in the
 * manifest (LauncherRedTray ... LauncherBlackRed). Exactly one is enabled at a time.
 * The ids are the ones the Dart side uses (lib/features/settings/app_icon.dart); the alias names
 * must match AndroidManifest.xml.
 */
object AppIcon {
    const val DEFAULT_ID = "red_tray"

    private val aliases = linkedMapOf(
        "red_tray" to "LauncherRedTray",
        "black_tray" to "LauncherBlackTray",
        "white_tray" to "LauncherWhiteTray",
        "red_arcs" to "LauncherRedArcs",
        "lime_arcs" to "LauncherLimeArcs",
        "black_red" to "LauncherBlackRed",
    )

    private fun component(context: Context, alias: String) =
        ComponentName(context.packageName, "io.nexbyte.app.$alias")

    /** The id of the icon that is on the home screen now. */
    fun current(context: Context): String {
        val pm = context.packageManager
        for ((id, alias) in aliases) {
            if (pm.getComponentEnabledSetting(component(context, alias)) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            ) return id
        }
        // Nothing was switched on explicitly: the manifest default (red tray) is the one showing.
        return DEFAULT_ID
    }

    /** Switches to [id]. Returns false for an unknown id or if Android refuses. */
    fun set(context: Context, id: String): Boolean {
        val target = aliases[id] ?: return false
        val pm = context.packageManager
        return try {
            // New one on first, then the others off, so there is never a moment with no icon.
            pm.setComponentEnabledSetting(
                component(context, target),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            for ((otherId, alias) in aliases) {
                if (otherId == id) continue
                pm.setComponentEnabledSetting(
                    component(context, alias),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (_: Throwable) {
            false
        }
    }
}
