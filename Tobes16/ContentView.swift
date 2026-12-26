import SwiftUI
import WebKit

final class BrowserModel: ObservableObject {
    @Published var urlString: String = "https://m.youtube.com/"
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var isLoading: Bool = false

    weak var webView: WKWebView?

    func load(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let target: String
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            target = trimmed
        } else if trimmed.contains(".") && !trimmed.contains(" ") {
            target = "https://" + trimmed
        } else {
            let q = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            target = "https://www.google.com/search?q=\(q)"
        }
        if let url = URL(string: target) {
            webView?.load(URLRequest(url: url))
        }
    }
}

struct WebViewContainer: UIViewRepresentable {
    @ObservedObject var model: BrowserModel

    private static let adBlockRules = """
    [
      {"trigger":{"url-filter":".*doubleclick\\\\.net.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googlesyndication\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googleadservices\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*youtube\\\\.com/api/stats/ads.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*youtube\\\\.com/pagead/.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*youtube\\\\.com/ptracking.*"},"action":{"type":"block"}}
    ]
    """

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        model.webView = webView

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "Tobes16AdBlock",
            encodedContentRuleList: Self.adBlockRules
        ) { list, _ in
            if let list {
                config.userContentController.add(list)
            }
            if let url = URL(string: model.urlString) {
                DispatchQueue.main.async {
                    webView.load(URLRequest(url: url))
                }
            }
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let model: BrowserModel
        init(model: BrowserModel) { self.model = model }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            model.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.isLoading = false
            model.canGoBack = webView.canGoBack
            model.canGoForward = webView.canGoForward
            if let current = webView.url?.absoluteString {
                model.urlString = current
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
        }
    }
}

struct ContentView: View {
    @StateObject private var model = BrowserModel()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { model.webView?.goBack() } label: {
                    Image(systemName: "chevron.left")
                }.disabled(!model.canGoBack)

                Button { model.webView?.goForward() } label: {
                    Image(systemName: "chevron.right")
                }.disabled(!model.canGoForward)

                TextField("URL hoặc tìm kiếm", text: $model.urlString)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .submitLabel(.go)
                    .onSubmit { model.load(model.urlString) }

                Button { model.webView?.reload() } label: {
                    Image(systemName: model.isLoading ? "xmark" : "arrow.clockwise")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            WebViewContainer(model: model)
        }
    }
}
