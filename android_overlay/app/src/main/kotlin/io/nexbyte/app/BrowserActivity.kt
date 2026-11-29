package io.nexbyte.app

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.text.InputType
import android.text.TextUtils
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.PopupMenu
import android.widget.ProgressBar
import android.widget.Toast

/**
 * The in-app browser (Home > Browse). Any site can be opened and signed in to; the logins stay in the
 * WebView's cookie jar on this phone and are read from it when a download starts (see BrowserCookies).
 * Nexbyte never reads or stores a password.
 *
 * Answers to the app: "Download this page" returns the page's address; the shield button asks the app
 * to open the Logins screen; closing returns nothing.
 */
class BrowserActivity : Activity() {

    companion object {
        const val EXTRA_URL = "url"
        const val EXTRA_PAGE_URL = "pageUrl"
        const val EXTRA_OPEN_LOGINS = "openLogins"

        /** The start page is loaded from a string; this fake address marks it. */
        private const val START_BASE = "https://nexbyte.invalid/"

        private const val BG = 0xFF0C1015.toInt()
        private const val PILL = 0xFF1A222B.toInt()
        private const val LIME = 0xFFC6FF3D.toInt()
        private const val TEXT = 0xFFF2F5F7.toInt()
        private const val MUTED = 0xFF7D8A95.toInt()
        private const val LINE = 0xFF26303B.toInt()

        private val SITES = listOf(
            "YouTube" to "https://m.youtube.com/",
            "Instagram" to "https://www.instagram.com/",
            "Facebook" to "https://m.facebook.com/",
            "TikTok" to "https://www.tiktok.com/",
            "X" to "https://x.com/",
            "Reddit" to "https://www.reddit.com/",
            "Vimeo" to "https://vimeo.com/",
            "Pinterest" to "https://www.pinterest.com/",
            "Twitch" to "https://www.twitch.tv/",
            "Dailymotion" to "https://www.dailymotion.com/",
            "SoundCloud" to "https://soundcloud.com/",
            "Bilibili" to "https://www.bilibili.com/",
            "LinkedIn" to "https://www.linkedin.com/",
        )
    }

    private lateinit var web: WebView
    private lateinit var address: EditText
    private lateinit var progress: ProgressBar
    private lateinit var backBtn: ImageButton
    private lateinit var forwardBtn: ImageButton
    private lateinit var download: Button
    private lateinit var cookieManager: CookieManager
    private var lockIcon: android.graphics.drawable.Drawable? = null
    private var currentUrl = START_BASE

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun rounded(color: Int, radiusDp: Int) = GradientDrawable().apply {
        setColor(color)
        cornerRadius = dp(radiusDp).toFloat()
    }

    private fun isStart(url: String) = url.startsWith(START_BASE)

    /** An icon button from res/drawable/nx_ic_*.xml. bg = null: no background. */
    private fun iconButton(res: Int, description: String, bg: Int?, onClick: () -> Unit): ImageButton {
        val b = ImageButton(this)
        b.setImageResource(res)
        b.imageTintList = ColorStateList.valueOf(TEXT)
        b.scaleType = ImageView.ScaleType.CENTER_INSIDE
        b.setPadding(dp(11), dp(11), dp(11), dp(11))
        b.background = if (bg == null) ColorDrawable(Color.TRANSPARENT) else rounded(bg, 22)
        b.contentDescription = description
        b.setOnClickListener { onClick() }
        return b
    }

    @SuppressLint("SetJavaScriptEnabled")
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val startUrl = intent.getStringExtra(EXTRA_URL).orEmpty()
        window.statusBarColor = BG
        window.navigationBarColor = BG

        val root = FrameLayout(this)
        root.setBackgroundColor(BG)
        root.fitsSystemWindows = true
        root.isFocusableInTouchMode = true
        val column = LinearLayout(this)
        column.orientation = LinearLayout.VERTICAL
        root.addView(column, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        // Top bar: close, address, menu.
        val top = LinearLayout(this)
        top.orientation = LinearLayout.HORIZONTAL
        top.gravity = Gravity.CENTER_VERTICAL
        top.setPadding(dp(10), dp(8), dp(10), dp(8))
        top.addView(iconButton(R.drawable.nx_ic_close, "Close browser", PILL) { closeBrowser() }, LinearLayout.LayoutParams(dp(44), dp(44)))
        address = EditText(this)
        address.setSingleLine(true)
        address.hint = "Search or enter address"
        address.setHintTextColor(MUTED)
        address.setTextColor(TEXT)
        address.textSize = 15f
        address.typeface = Typeface.DEFAULT_BOLD
        address.background = rounded(PILL, 22)
        address.setPadding(dp(16), 0, dp(16), 0)
        address.inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
        address.imeOptions = EditorInfo.IME_ACTION_GO
        address.ellipsize = TextUtils.TruncateAt.END
        address.compoundDrawablePadding = dp(8)
        address.setSelectAllOnFocus(true)
        lockIcon = resources.getDrawable(R.drawable.nx_ic_lock, theme).mutate().apply {
            setTint(LIME)
            setBounds(0, 0, dp(14), dp(14))
        }
        address.setOnEditorActionListener { _, actionId, event ->
            if (actionId == EditorInfo.IME_ACTION_GO || (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_DOWN)) {
                go(address.text.toString())
                true
            } else {
                false
            }
        }
        address.setOnFocusChangeListener { _, has ->
            if (has) {
                address.setCompoundDrawablesRelative(null, null, null, null)
                address.setText(if (isStart(currentUrl)) "" else currentUrl)
                address.selectAll()
            } else {
                updateChrome()
            }
        }
        top.addView(address, LinearLayout.LayoutParams(0, dp(44), 1f).apply {
            marginStart = dp(6)
            marginEnd = dp(6)
        })
        val more = iconButton(R.drawable.nx_ic_more, "More", PILL) { }
        more.setOnClickListener { showMenu(more) }
        top.addView(more, LinearLayout.LayoutParams(dp(44), dp(44)))
        column.addView(top)

        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal)
        progress.max = 100
        progress.progressTintList = ColorStateList.valueOf(LIME)
        progress.progressBackgroundTintList = ColorStateList.valueOf(PILL)
        column.addView(progress, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3)))

        // The page.
        web = WebView(this)
        web.setBackgroundColor(BG)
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
                if (url != null) currentUrl = url
                updateChrome()
            }

            override fun doUpdateVisitedHistory(view: WebView?, url: String?, isReload: Boolean) {
                if (url != null) currentUrl = url
                updateChrome()
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                if (url != null) currentUrl = url
                noteSite(url)
                updateChrome()
            }
        }
        web.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                progress.progress = newProgress
                progress.visibility = if (newProgress >= 100) View.INVISIBLE else View.VISIBLE
            }
        }
        column.addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        // Bottom bar: back, forward, reload, logins.
        val divider = View(this)
        divider.setBackgroundColor(LINE)
        column.addView(divider, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(1)))
        val bottom = LinearLayout(this)
        bottom.orientation = LinearLayout.HORIZONTAL
        bottom.gravity = Gravity.CENTER_VERTICAL
        bottom.setPadding(dp(8), dp(6), dp(8), dp(6))
        backBtn = iconButton(R.drawable.nx_ic_back, "Back", null) { if (web.canGoBack()) web.goBack() }
        forwardBtn = iconButton(R.drawable.nx_ic_forward, "Forward", null) { if (web.canGoForward()) web.goForward() }
        val reload = iconButton(R.drawable.nx_ic_reload, "Reload", null) { if (!isStart(currentUrl)) web.reload() }
        val logins = iconButton(R.drawable.nx_ic_shield, "Logins", null) { openLogins() }
        for (b in listOf(backBtn, forwardBtn, reload, logins)) {
            bottom.addView(b, LinearLayout.LayoutParams(0, dp(48), 1f))
        }
        column.addView(bottom)

        // The floating button: send this page to the fetch screen.
        download = Button(this)
        download.text = "Download this page"
        download.isAllCaps = false
        download.textSize = 16f
        download.typeface = Typeface.DEFAULT_BOLD
        download.setTextColor(BG)
        download.stateListAnimator = null
        download.background = rounded(LIME, 27)
        download.elevation = dp(8).toFloat()
        download.setPadding(dp(22), 0, dp(22), 0)
        val dl = resources.getDrawable(R.drawable.nx_ic_download, theme).mutate().apply {
            setTint(BG)
            setBounds(0, 0, dp(22), dp(22))
        }
        download.setCompoundDrawables(dl, null, null, null)
        download.compoundDrawablePadding = dp(10)
        download.setOnClickListener { downloadThisPage() }
        root.addView(download, FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(54)).apply {
            gravity = Gravity.BOTTOM or Gravity.END
            marginEnd = dp(16)
            bottomMargin = dp(84)
        })

        setContentView(root)
        root.requestFocus()
        if (startUrl.startsWith("https://") || startUrl.startsWith("http://")) {
            web.loadUrl(startUrl.replaceFirst("http://", "https://"))
        } else {
            loadStartPage()
        }
        updateChrome()
    }

    private fun loadStartPage() {
        val sb = StringBuilder()
        sb.append("<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1'><style>")
        sb.append("body{margin:0;padding:28px 20px;background:#0C1015;color:#F2F5F7;font-family:sans-serif}")
        sb.append("h1{font-size:26px;margin:0 0 8px}p{color:#AEB9C3;margin:0 0 22px;line-height:1.45}")
        sb.append(".g{display:grid;grid-template-columns:1fr 1fr;gap:10px}")
        sb.append("a{display:block;padding:16px;border-radius:16px;background:#1A222B;color:#F2F5F7;text-decoration:none;font-weight:700}")
        sb.append("</style></head><body><h1>Browse</h1>")
        sb.append("<p>Type an address or a search above, or pick a site. Sign in on any site you download from. ")
        sb.append("Its login is used for downloads automatically.</p><div class='g'>")
        for ((name, url) in SITES) sb.append("<a href='").append(url).append("'>").append(name).append("</a>")
        sb.append("</div></body></html>")
        currentUrl = START_BASE
        web.loadDataWithBaseURL(START_BASE, sb.toString(), "text/html", "UTF-8", START_BASE)
    }

    /** An address, or a search when the text is not an address. */
    private fun resolveInput(raw: String): String {
        val t = raw.trim()
        if (t.isEmpty()) return ""
        if (t.startsWith("https://")) return t
        if (t.startsWith("http://")) return "https://" + t.removePrefix("http://")
        val looksLikeAddress = !t.contains(' ') && t.contains('.')
        return if (looksLikeAddress) "https://$t" else "https://duckduckgo.com/?q=" + Uri.encode(t)
    }

    private fun go(raw: String) {
        val url = resolveInput(raw)
        if (url.isEmpty()) return
        (getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager).hideSoftInputFromWindow(address.windowToken, 0)
        address.clearFocus()
        web.requestFocus()
        web.loadUrl(url)
    }

    /** "https://www.example.com/a/" -> "example.com/a" */
    private fun display(url: String): String =
        url.removePrefix("https://").removePrefix("http://").removePrefix("www.").trimEnd('/')

    private fun updateChrome() {
        val start = isStart(currentUrl)
        if (!address.hasFocus()) {
            address.setText(if (start) "" else display(currentUrl))
            val secure = !start && currentUrl.startsWith("https://")
            address.setCompoundDrawablesRelative(if (secure) lockIcon else null, null, null, null)
        }
        download.visibility = if (!start && currentUrl.startsWith("http")) View.VISIBLE else View.GONE
        backBtn.alpha = if (web.canGoBack()) 1f else 0.4f
        forwardBtn.alpha = if (web.canGoForward()) 1f else 0.4f
    }

    /** Notes a visited site that has cookies, so Settings > Advanced > Logins can list it. */
    private fun noteSite(url: String?) {
        if (url == null || isStart(url) || !url.startsWith("https://")) return
        try {
            if (cookieManager.getCookie(url).isNullOrEmpty()) return
            val host = BrowserCookies.hostOf(url) ?: return
            BrowserCookies.touch(applicationContext, BrowserCookies.registrable(host))
        } catch (_: Throwable) {
        }
    }

    private fun showMenu(anchor: View) {
        val menu = PopupMenu(this, anchor)
        menu.menu.add(0, 1, 0, "Start page")
        menu.menu.add(0, 2, 1, "Copy link")
        menu.menu.add(0, 3, 2, "Open in another app")
        menu.setOnMenuItemClickListener { item ->
            when (item.itemId) {
                1 -> loadStartPage()
                2 -> if (!isStart(currentUrl)) {
                    val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.setPrimaryClip(ClipData.newPlainText("link", currentUrl))
                    Toast.makeText(this, "Link copied", Toast.LENGTH_SHORT).show()
                }
                3 -> if (!isStart(currentUrl)) {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(currentUrl)))
                    } catch (_: Exception) {
                    }
                }
            }
            true
        }
        menu.show()
    }

    private fun downloadThisPage() {
        if (isStart(currentUrl)) return
        cookieManager.flush()
        setResult(RESULT_OK, Intent().putExtra(EXTRA_PAGE_URL, currentUrl))
        finish()
    }

    private fun openLogins() {
        cookieManager.flush()
        setResult(RESULT_OK, Intent().putExtra(EXTRA_OPEN_LOGINS, true))
        finish()
    }

    private fun closeBrowser() {
        cookieManager.flush()
        setResult(RESULT_CANCELED)
        finish()
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        if (::address.isInitialized && address.hasFocus()) {
            address.clearFocus()
            updateChrome()
        } else if (::web.isInitialized && web.canGoBack()) {
            web.goBack()
        } else {
            closeBrowser()
        }
    }

    override fun onPause() {
        if (::web.isInitialized) cookieManager.flush()
        super.onPause()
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
