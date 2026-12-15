import SwiftUI
import WebKit
import AVFoundation

/// Ανοίγει το instagram.com μέσα στο app, με το script που κόβει τα Reels.
struct InstagramView: UIViewRepresentable {
    static let home = URL(string: "https://www.instagram.com/")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()          // κρατάει τη σύνδεση στον λογαριασμό
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []    // ήχος και αναπαραγωγή χωρίς πάτημα
        // Κάνουμε το app να μοιάζει με το Safari, για να βγάζει το Instagram την πλήρη σελίδα του.
        config.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"

        let script = WKUserScript(source: NoReelsScript.source,
                                  injectionTime: .atDocumentStart,
                                  forMainFrameOnly: true)
        config.userContentController.addUserScript(script)

        // Διαβάζει τον αριθμό «(3)» που βάζει το Instagram στον τίτλο της σελίδας και τον στέλνει στο app.
        let badgeScript = WKUserScript(source: """
        (function () {
          if (window.__noReelsBadge) return; window.__noReelsBadge = true;
          var last = -1;
          function report() {
            var m = (document.title || "").match(/^\\((\\d+)\\+?\\)/);
            var c = m ? parseInt(m[1], 10) : 0;
            if (c !== last) {
              last = c;
              try { window.webkit.messageHandlers.noreels.postMessage({ unread: c }); } catch (e) {}
            }
          }
          setInterval(report, 3000);
        })();
        """, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(badgeScript)
        config.userContentController.add(context.coordinator, name: "noreels")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .black

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.reload(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        context.coordinator.webView = webView

        // Στο παρασκήνιο, φρεσκάρει τη σελίδα κάθε 5 λεπτά για να φαίνονται οι νέες ειδοποιήσεις.
        context.coordinator.timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak webView] _ in
            guard UIApplication.shared.applicationState != .active else { return }
            webView?.reload()
        }

        webView.load(URLRequest(url: Self.home))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        var timer: Timer?

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == "noreels",
                  let body = message.body as? [String: Any],
                  let n = body["unread"] as? Int else { return }
            NotificationManager.shared.handle(unread: n)
        }

        private let allowedHosts = ["instagram.com", "facebook.com", "fbcdn.net",
                                    "cdninstagram.com", "facebook.net", "accountscenter.instagram.com"]

        @objc func reload(_ sender: UIRefreshControl) {
            webView?.reload()
            sender.endRefreshing()
        }

        private func isReels(_ url: URL) -> Bool {
            let path = url.path
            if path.hasPrefix("/reel/") || path == "/reel" || path.hasPrefix("/reels") { return true }
            let parts = path.split(separator: "/")
            return parts.count == 2 && parts[1] == "reels"     // /username/reels/
        }

        private func isAllowedHost(_ url: URL) -> Bool {
            guard let host = url.host?.lowercased() else { return false }
            return allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }

            // Μην αφήνεις το Instagram να ανοίξει την κανονική του εφαρμογή (instagram://, App Store κ.λπ.)
            if let scheme = url.scheme?.lowercased(), scheme != "https", scheme != "http",
               scheme != "about", scheme != "blob", scheme != "data" {
                return decisionHandler(.cancel)
            }

            // Μπλοκάρισμα των σελίδων Reels
            let inMessages = webView.url?.path.hasPrefix("/direct") ?? false   // Reels από μηνύματα επιτρέπονται
            if action.targetFrame?.isMainFrame != false, isAllowedHost(url), isReels(url), !inMessages {
                decisionHandler(.cancel)
                if webView.url == nil || isReels(webView.url!) {
                    webView.load(URLRequest(url: InstagramView.home))
                }
                return
            }

            // Εξωτερικοί σύνδεσμοι ανοίγουν στο Safari
            if action.targetFrame?.isMainFrame == true, !isAllowedHost(url),
               action.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                return decisionHandler(.cancel)
            }

            decisionHandler(.allow)
        }

        // Σύνδεσμοι με target=_blank: άνοιξέ τους στο ίδιο παράθυρο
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
