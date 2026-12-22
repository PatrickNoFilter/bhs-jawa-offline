package id.basajawa.offline;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;
import android.view.KeyEvent;
import android.view.ViewGroup;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * Basa Jawa Offline - Kamus &amp; Ensiklopedia.
 * Thin Android WebView wrapper around asset index.html (100% offline).
 * Pola disalin dari id.katolikdigital.offline (katolik-digital-offline).
 */
public class MainActivity extends Activity {

    private WebView webView;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        webView = new WebView(this);
        webView.setWebViewClient(new ExternalLinkClient(this));
        webView.setWebChromeClient(new WebChromeClient());

        WebSettings s = webView.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);          // favorites/history stored in localStorage
        s.setAllowFileAccess(true);            // read local assets
        s.setLoadWithOverviewMode(true);
        s.setUseWideViewPort(true);
        s.setBuiltInZoomControls(true);
        s.setDisplayZoomControls(false);
        s.setLoadsImagesAutomatically(true);
        s.setMediaPlaybackRequiresUserGesture(true);

        webView.setBackgroundColor(0xFFFFFFFF);
        webView.setLayoutParams(new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
        webView.loadUrl("file:///android_asset/index.html");
        setContentView(webView);

        // targetSdk 36: predictive back is default-on; onKeyDown/onBackPressed
        // are no longer dispatched, so register the platform back callback.
        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT, new BackCallback(this));
        }
    }

    private void handleBack() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            finish();
        }
    }

    /**
     * Link http/https (unduhan APK update dari GitHub Release) dibuka di
     * browser sistem agar Android menangani unduh + pasang; file:// tetap
     * di dalam WebView. Named static nested class (d8-safe).
     */
    private static class ExternalLinkClient extends WebViewClient {
        private final MainActivity host;

        ExternalLinkClient(MainActivity host) {
            this.host = host;
        }

        @Override
        public boolean shouldOverrideUrlLoading(WebView view, String url) {
            if (url != null && (url.startsWith("https://") || url.startsWith("http://"))) {
                try {
                    host.startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
                } catch (Exception ignored) {
                    // tidak ada browser: abaikan, jangan crash
                }
                return true;
            }
            return false;
        }
    }

    /** Named static nested class (d8-safe) for the predictive-back callback. */
    private static class BackCallback implements OnBackInvokedCallback {
        private final MainActivity host;

        BackCallback(MainActivity host) {
            this.host = host;
        }

        @Override
        public void onBackInvoked() {
            host.handleBack();
        }
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (keyCode == KeyEvent.KEYCODE_BACK && webView.canGoBack()) {
            webView.goBack();
            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    /** Android 13+ (gesture navigation) dispatches back here instead of KEYCODE_BACK. */
    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
            return;
        }
        super.onBackPressed();
    }

    @Override
    protected void onDestroy() {
        if (webView != null) {
            webView.destroy();
        }
        super.onDestroy();
    }
}
