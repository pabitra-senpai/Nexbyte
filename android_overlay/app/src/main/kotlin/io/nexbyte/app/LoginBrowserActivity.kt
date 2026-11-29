package io.nexbyte.app

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject

/**
 * The in-app browser used to sign in to a site (Settings > Advanced > Sign in with browser).
 *
 * It is a sheet over the app: the site's name and address on top, a note that the password is never
 * read, the site's own page in a rounded frame, and "I'm signed in" at the bottom. Back (the system
 * button or gesture) goes back in the page, and closes the sheet when there is no page to go back to.
 *
 * The person signs in on the site's own page. Nexbyte never reads or stores the password: when
 * "I'm signed in" is tapped, only the cookies of the addresses it was asked about are read from the
 * WebView's cookie jar and returned to EngineBridge, which keeps them on this phone (cookies.txt).
 */
class LoginBrowserActivity : Activity() {

    companion object {
        const val EXTRA_SITE_ID = "siteId"
        const val EXTRA_SITE_NAME = "siteName"
        const val EXTRA_URL = "url"
        const val EXTRA_COOKIE_URLS = "cookieUrls"
        const val EXTRA_COOKIES = "cookies"

        private const val BG = 0xFF0C1015.toInt()
        private const val SHEET = 0xFF151B22.toInt()
        private const val PILL = 0xFF1A222B.toInt()
        private const val HANDLE = 0xFF3A4651.toInt()
        private const val LIME = 0xFFC6FF3D.toInt()
        private const val TEXT = 0xFFF2F5F7.toInt()
        private const val MUTED = 0xFFAEB9C3.toInt()
    }

    private lateinit var web: WebView
    private lateinit var sheet: LinearLayout
    private lateinit var hostView: TextView
    private lateinit var lockIcon: ImageView
    private lateinit var progress: ProgressBar
    private lateinit var cookieManager: CookieManager
    private var siteId = ""
    private var cookieUrls: List<String> = emptyList()

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun rounded(color: Int, radiusDp: Int) = GradientDrawable().apply {
        setColor(color)
        cornerRadius = dp(radiusDp).toFloat()
    }

    /** A small tinted icon from res/drawable/nx_ic_*.xml. */
    private fun icon(res: Int, sizeDp: Int, color: Int): ImageView {
        val v = ImageView(this)
        v.setImageResource(res)
        v.imageTintList = ColorStateList.valueOf(color)
        v.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        v.layoutParams = LinearLayout.LayoutParams(dp(sizeDp), dp(sizeDp))
        return v
    }

    @SuppressLint("SetJavaScriptEnabled")
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        siteId = intent.getStringExtra(EXTRA_SITE_ID).orEmpty()
        val siteName = intent.getStringExtra(EXTRA_SITE_NAME).orEmpty().ifEmpty { "Sign in" }
        val startUrl = intent.getStringExtra(EXTRA_URL).orEmpty()
        cookieUrls = intent.getStringArrayListExtra(EXTRA_COOKIE_URLS) ?: arrayListOf()
        // Only https pages are opened: a login must never travel unencrypted.
        if (siteId.isEmpty() || !startUrl.startsWith("https://")) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }
        // Draw behind the system bars; the insets are applied by hand below.
        if (Build.VERSION.SDK_INT >= 30) window.setDecorFitsSystemWindows(false)

        // The see-through root: a tap on the dimmed app above the sheet closes it.
        val root = FrameLayout(this)
        root.setOnClickListener { cancel() }

        val r = dp(28).toFloat()
        sheet = LinearLayout(this)
        sheet.orientation = LinearLayout.VERTICAL
        sheet.isClickable = true
        sheet.background = GradientDrawable().apply {
            setColor(SHEET)
            cornerRadii = floatArrayOf(r, r, r, r, 0f, 0f, 0f, 0f)
        }
        val sheetParams = FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        sheetParams.topMargin = dp(56)
        root.addView(sheet, sheetParams)

        // Handle.
        val handle = View(this)
        handle.background = rounded(HANDLE, 3)
        sheet.addView(handle, LinearLayout.LayoutParams(dp(44), dp(5)).apply {
            gravity = Gravity.CENTER_HORIZONTAL
            topMargin = dp(10)
            bottomMargin = dp(4)
        })

        // Header: site tile, name and address, close.
        val header = LinearLayout(this)
        header.orientation = LinearLayout.HORIZONTAL
        header.gravity = Gravity.CENTER_VERTICAL
        header.setPadding(dp(18), dp(6), dp(12), dp(10))
        val tile = ImageView(this)
        tile.setImageResource(R.drawable.nx_ic_globe)
        tile.imageTintList = ColorStateList.valueOf(BG)
        tile.scaleType = ImageView.ScaleType.CENTER_INSIDE
        tile.setPadding(dp(11), dp(11), dp(11), dp(11))
        tile.background = rounded(LIME, 14)
        tile.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        header.addView(tile, LinearLayout.LayoutParams(dp(44), dp(44)))

        val titles = LinearLayout(this)
        titles.orientation = LinearLayout.VERTICAL
        val title = TextView(this)
        title.text = siteName
        title.textSize = 18f
        title.typeface = Typeface.DEFAULT_BOLD
        title.setTextColor(TEXT)
        title.maxLines = 1
        title.ellipsize = TextUtils.TruncateAt.END
        titles.addView(title)
        val addressRow = LinearLayout(this)
        addressRow.orientation = LinearLayout.HORIZONTAL
        addressRow.gravity = Gravity.CENTER_VERTICAL
        lockIcon = icon(R.drawable.nx_ic_lock, 14, LIME)
        (lockIcon.layoutParams as LinearLayout.LayoutParams).marginEnd = dp(6)
        addressRow.addView(lockIcon)
        hostView = TextView(this)
        hostView.textSize = 13f
        hostView.setTextColor(MUTED)
        hostView.maxLines = 1
        hostView.ellipsize = TextUtils.TruncateAt.END
        addressRow.addView(hostView)
        titles.addView(addressRow, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(2)
        })
        header.addView(titles, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
            marginStart = dp(12)
            marginEnd = dp(8)
        })

        val close = ImageButton(this)
        close.setImageResource(R.drawable.nx_ic_close)
        close.imageTintList = ColorStateList.valueOf(TEXT)
        close.scaleType = ImageView.ScaleType.CENTER_INSIDE
        close.setPadding(dp(11), dp(11), dp(11), dp(11))
        close.background = rounded(PILL, 22)
        close.contentDescription = "Close"
        close.setOnClickListener { cancel() }
        header.addView(close, LinearLayout.LayoutParams(dp(44), dp(44)))
        sheet.addView(header)

        // Privacy note.
        val note = LinearLayout(this)
        note.orientation = LinearLayout.HORIZONTAL
        note.gravity = Gravity.CENTER_VERTICAL
        note.setPadding(dp(12), dp(10), dp(12), dp(10))
        note.background = rounded(PILL, 14)
        val shield = icon(R.drawable.nx_ic_shield, 20, LIME)
        (shield.layoutParams as LinearLayout.LayoutParams).marginEnd = dp(10)
        note.addView(shield)
        val noteText = TextView(this)
        noteText.text = "Nexbyte never sees your password. Only login cookies stay on this phone."
        noteText.textSize = 13f
        noteText.setTextColor(MUTED)
        noteText.setLineSpacing(0f, 1.1f)
        note.addView(noteText)
        sheet.addView(note, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            setMargins(dp(16), 0, dp(16), dp(10))
        })

        // The page, in a rounded frame with a thin progress line on top.
        val frame = FrameLayout(this)
        frame.background = rounded(Color.WHITE, 20)
        frame.clipToOutline = true
        web = WebView(this)
        web.setBackgroundColor(Color.WHITE)
        val s = web.settings
        s.javaScriptEnabled = true
        s.domStorageEnabled = true
        s.allowFileAccess = false
        s.allowContentAccess = false
        s.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        s.setSupportZoom(true)
        s.builtInZoomControls = true
        s.displayZoomControls = false
        // Some sites refuse a page that says it is an embedded WebView; present it as a normal mobile browser.
        s.userAgentString = s.userAgentString.replace("; wv", "").replace(Regex("Version/\\d+\\.\\d+ "), "")
        cookieManager = CookieManager.getInstance()
        cookieManager.setAcceptCookie(true)
        cookieManager.setAcceptThirdPartyCookies(web, true)
        web.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                val scheme = request?.url?.scheme?.lowercase()
                // intent:// and app links are ignored; the person stays on the web page.
                return scheme != "http" && scheme != "https"
            }

            override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                showAddress(url)
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                showAddress(url)
            }
        }
        web.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                progress.progress = newProgress
                progress.visibility = if (newProgress >= 100) View.INVISIBLE else View.VISIBLE
            }
        }
        frame.addView(web, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal)
        progress.max = 100
        progress.progressTintList = ColorStateList.valueOf(LIME)
        progress.progressBackgroundTintList = ColorStateList.valueOf(PILL)
        frame.addView(progress, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3)).apply {
            gravity = Gravity.TOP
        })
        sheet.addView(frame, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f).apply {
            setMargins(dp(12), 0, dp(12), 0)
        })

        // Bottom: the big button and a hint.
        val bottom = LinearLayout(this)
        bottom.orientation = LinearLayout.VERTICAL
        bottom.setPadding(dp(16), dp(12), dp(16), dp(20))
        val done = Button(this)
        done.text = "I'm signed in"
        done.isAllCaps = false
        done.textSize = 17f
        done.typeface = Typeface.DEFAULT_BOLD
        done.setTextColor(BG)
        done.stateListAnimator = null
        done.background = rounded(LIME, 28)
        done.setOnClickListener { finishWithCookies() }
        bottom.addView(done, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(56)))
        val hint = TextView(this)
        hint.text = "Tap after the site shows you are logged in"
        hint.textSize = 12f
        hint.setTextColor(MUTED)
        hint.gravity = Gravity.CENTER
        bottom.addView(hint, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(8)
        })
        sheet.addView(bottom)

        // Keep the sheet below the status bar, and above the navigation bar and the keyboard.
        root.setOnApplyWindowInsetsListener { _, insets ->
            sheetParams.topMargin = insets.systemWindowInsetTop + dp(24)
            sheet.layoutParams = sheetParams
            sheet.setPadding(0, 0, 0, insets.systemWindowInsetBottom)
            insets
        }

        setContentView(root)
        showAddress(startUrl)
        web.loadUrl(startUrl)

        // The sheet slides up (not again after a screen change).
        if (savedInstanceState == null) {
            sheet.visibility = View.INVISIBLE
            sheet.post {
                sheet.translationY = sheet.height.toFloat()
                sheet.visibility = View.VISIBLE
                sheet.animate().translationY(0f).setDuration(280).start()
            }
        }
    }

    private fun showAddress(url: String?) {
        val host = try {
            Uri.parse(url ?: "").host.orEmpty()
        } catch (_: Throwable) {
            ""
        }
        hostView.text = host
        val secure = url?.startsWith("https://") == true
        lockIcon.imageTintList = ColorStateList.valueOf(if (secure) LIME else MUTED)
    }

    /** "www.youtube.com" -> "youtube.com" (all sites here use a two-part domain). */
    private fun registrable(host: String): String = host.split('.').takeLast(2).joinToString(".")

    private fun finishWithCookies() {
        val arr = JSONArray()
        for (u in cookieUrls) {
            val cookie = cookieManager.getCookie(u)
            if (cookie.isNullOrBlank()) continue
            val host = Uri.parse(u).host ?: continue
            arr.put(JSONObject().put("domain", registrable(host)).put("cookie", cookie))
        }
        if (arr.length() == 0) {
            Toast.makeText(this, "No login found yet. Sign in first, then tap \"I'm signed in\".", Toast.LENGTH_LONG).show()
            return
        }
        cookieManager.flush()
        setResult(
            RESULT_OK,
            Intent().putExtra(EXTRA_SITE_ID, siteId).putExtra(EXTRA_COOKIES, arr.toString()),
        )
        finish()
    }

    private fun cancel() {
        setResult(RESULT_CANCELED)
        finish()
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        if (::web.isInitialized && web.canGoBack()) web.goBack() else cancel()
    }

    override fun onDestroy() {
        if (::web.isInitialized) {
            web.stopLoading()
            (web.parent as? ViewGroup)?.removeView(web)
            web.destroy()
        }
        super.onDestroy()
    }
}
