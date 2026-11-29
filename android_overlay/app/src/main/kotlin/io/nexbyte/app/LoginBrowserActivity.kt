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
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject

/**
 * The in-app browser used to sign in to a site (Settings > Advanced > Sign in with browser).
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
        private const val PILL = 0xFF1A222B.toInt()
        private const val LIME = 0xFFC6FF3D.toInt()
        private const val TEXT = 0xFFF2F5F7.toInt()
        private const val LINE = 0xFF26303B.toInt()
    }

    private lateinit var web: WebView
    private lateinit var urlView: TextView
    private lateinit var progress: ProgressBar
    private lateinit var backBtn: Button
    private lateinit var forwardBtn: Button
    private lateinit var cookieManager: CookieManager
    private var siteId = ""
    private var cookieUrls: List<String> = emptyList()

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun rounded(color: Int, radiusDp: Int) = GradientDrawable().apply {
        setColor(color)
        cornerRadius = dp(radiusDp).toFloat()
    }

    private fun roundButton(glyph: String, description: String, sizeDp: Int, onClick: () -> Unit): Button {
        val b = Button(this)
        b.text = glyph
        b.textSize = 20f
        b.isAllCaps = false
        b.setTextColor(TEXT)
        b.minWidth = 0
        b.minHeight = 0
        b.minimumWidth = 0
        b.minimumHeight = 0
        b.setPadding(0, 0, 0, 0)
        b.stateListAnimator = null
        b.background = rounded(PILL, sizeDp / 2)
        b.contentDescription = description
        b.layoutParams = LinearLayout.LayoutParams(dp(sizeDp), dp(sizeDp))
        b.setOnClickListener { onClick() }
        return b
    }

    @SuppressLint("SetJavaScriptEnabled")
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        siteId = intent.getStringExtra(EXTRA_SITE_ID).orEmpty()
        val startUrl = intent.getStringExtra(EXTRA_URL).orEmpty()
        cookieUrls = intent.getStringArrayListExtra(EXTRA_COOKIE_URLS) ?: arrayListOf()
        // Only https pages are opened: a login must never travel unencrypted.
        if (siteId.isEmpty() || !startUrl.startsWith("https://")) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }
        window.statusBarColor = BG
        window.navigationBarColor = BG

        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.setBackgroundColor(BG)
        root.fitsSystemWindows = true

        // Top bar: close, address, reload.
        val top = LinearLayout(this)
        top.orientation = LinearLayout.HORIZONTAL
        top.gravity = Gravity.CENTER_VERTICAL
        top.setPadding(dp(12), dp(12), dp(12), dp(12))
        top.addView(roundButton("\u2715", "Close", 44) { cancel() })
        urlView = TextView(this)
        urlView.textSize = 15f
        urlView.typeface = Typeface.DEFAULT_BOLD
        urlView.setTextColor(TEXT)
        urlView.gravity = Gravity.CENTER_VERTICAL
        urlView.maxLines = 1
        urlView.ellipsize = TextUtils.TruncateAt.END
        urlView.setPadding(dp(16), 0, dp(16), 0)
        urlView.background = rounded(PILL, 22)
        urlView.layoutParams = LinearLayout.LayoutParams(0, dp(44), 1f).apply {
            marginStart = dp(8)
            marginEnd = dp(8)
        }
        top.addView(urlView)
        top.addView(roundButton("\u21BB", "Reload", 44) { web.reload() })
        root.addView(top)

        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal)
        progress.max = 100
        progress.progressTintList = ColorStateList.valueOf(LIME)
        progress.progressBackgroundTintList = ColorStateList.valueOf(PILL)
        root.addView(progress, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3)))

        // The page.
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
                updateNav()
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                showAddress(url)
                updateNav()
            }
        }
        web.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                progress.progress = newProgress
                progress.visibility = if (newProgress >= 100) View.INVISIBLE else View.VISIBLE
            }
        }
        root.addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        // Bottom bar: back, forward, done.
        val bottom = LinearLayout(this)
        bottom.orientation = LinearLayout.HORIZONTAL
        bottom.gravity = Gravity.CENTER_VERTICAL
        bottom.setBackgroundColor(BG)
        bottom.setPadding(dp(16), dp(12), dp(16), dp(12))
        backBtn = roundButton("\u2039", "Back", 48) { if (web.canGoBack()) web.goBack() }
        forwardBtn = roundButton("\u203A", "Forward", 48) { if (web.canGoForward()) web.goForward() }
        val gap = dp(10)
        (forwardBtn.layoutParams as LinearLayout.LayoutParams).apply {
            marginStart = gap
            marginEnd = gap
        }
        val done = Button(this)
        done.text = "I'm signed in"
        done.isAllCaps = false
        done.textSize = 16f
        done.typeface = Typeface.DEFAULT_BOLD
        done.setTextColor(BG)
        done.stateListAnimator = null
        done.background = rounded(LIME, 24)
        done.layoutParams = LinearLayout.LayoutParams(0, dp(48), 1f)
        done.setOnClickListener { finishWithCookies() }
        bottom.addView(backBtn)
        bottom.addView(forwardBtn)
        bottom.addView(done)
        val divider = View(this)
        divider.setBackgroundColor(LINE)
        root.addView(divider, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(1)))
        root.addView(bottom)

        setContentView(root)
        showAddress(startUrl)
        updateNav()
        web.loadUrl(startUrl)
    }

    private fun showAddress(url: String?) {
        val host = try {
            Uri.parse(url ?: "").host.orEmpty()
        } catch (_: Throwable) {
            ""
        }
        urlView.text = host
        urlView.setTextColor(if (url?.startsWith("https://") == true) LIME else TEXT)
    }

    private fun updateNav() {
        backBtn.alpha = if (web.canGoBack()) 1f else 0.4f
        forwardBtn.alpha = if (web.canGoForward()) 1f else 0.4f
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
