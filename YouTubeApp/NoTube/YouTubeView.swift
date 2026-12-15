import SwiftUI
import WebKit

/// Ανοίγει το m.youtube.com μέσα στο app, με το script που κόβει διαφημίσεις και Shorts.
struct YouTubeView: UIViewRepresentable {
    static let home = URL(string: "https://m.youtube.com/")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"

        config.userContentController.addUserScript(
            WKUserScript(source: NoTubeScript.source,
                         injectionTime: .atDocumentStart,
                         forMainFrameOnly: true))

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .black

        webView.load(URLRequest(url: Self.home))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let allowedHosts = ["youtube.com", "google.com", "gstatic.com", "googlevideo.com",
                                    "ytimg.com", "googleusercontent.com", "youtube-nocookie.com",
                                    "googleapis.com"]

        private func isAllowedHost(_ url: URL) -> Bool {
            guard let host = url.host?.lowercased() else { return false }
            return allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }

            // Μην αφήνεις το YouTube να ανοίξει την κανονική του εφαρμογή ή το App Store.
            if let scheme = url.scheme?.lowercased(),
               !["https", "http", "about", "blob", "data"].contains(scheme) {
                return decisionHandler(.cancel)
            }

            // Shorts: άνοιξέ τα ως κανονικό βίντεο.
            if action.targetFrame?.isMainFrame != false, isAllowedHost(url), url.path.hasPrefix("/shorts") {
                decisionHandler(.cancel)
                let parts = url.pathComponents            // ["/", "shorts", "ID"]
                if parts.count >= 3, let watch = URL(string: "https://m.youtube.com/watch?v=\(parts[2])") {
                    webView.load(URLRequest(url: watch))
                } else {
                    webView.load(URLRequest(url: YouTubeView.home))
                }
                return
            }

            // Εξωτερικοί σύνδεσμοι ανοίγουν στο Safari.
            if action.targetFrame?.isMainFrame == true, !isAllowedHost(url),
               action.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                return decisionHandler(.cancel)
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                if isAllowedHost(url) { webView.load(URLRequest(url: url)) }
                else { UIApplication.shared.open(url) }
            }
            return nil
        }
    }
}
