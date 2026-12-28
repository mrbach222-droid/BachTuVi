import SwiftUI
import WebKit
import UIKit

struct ContentView: View {
    var body: some View {
        TuViWebView()
            .background(Color(uiColor: .systemBackground))
            .ignoresSafeArea(edges: .bottom)
    }
}

private struct TuViWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "tuviBridge")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.backgroundColor = .systemBackground
        webView.isOpaque = false
        webView.scrollView.backgroundColor = .systemBackground
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.scrollView.keyboardDismissMode = .interactive
        webView.uiDelegate = context.coordinator
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView

        let htmlURL = Bundle.main.url(forResource: "tu_vi_app", withExtension: "html", subdirectory: "Web")
            ?? Bundle.main.url(forResource: "tu_vi_app", withExtension: "html")

        if let htmlURL {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        } else {
            webView.loadHTMLString("<html lang='vi'><meta name='viewport' content='width=device-width, initial-scale=1'><body style='font-family:-apple-system;padding:24px'><h2>Không tìm thấy dữ liệu ứng dụng</h2><p>Vui lòng cài đặt lại Tử Vi Toàn Thư.</p></body></html>", baseURL: nil)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
        weak var webView: WKWebView?

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let action = body["action"] as? String else { return }
            switch action {
            case "printPDF":
                presentPrintSheet()
            case "exportJSON":
                shareJSON(
                    content: body["content"] as? String ?? "{}",
                    filename: body["filename"] as? String ?? "ho-so-tu-vi.json"
                )
            case "setAppIcon":
                let raw = (body["iconName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let iconName: String? = (raw.isEmpty || raw == "default") ? nil : raw
                changeAppIcon(to: iconName)
            case "shareBase64":
                if let b64 = body["base64"] as? String,
                   let data = Data(base64Encoded: b64) {
                    let filename = body["filename"] as? String ?? "AppIcon-1024.png"
                    shareBinaryData(data: data, filename: filename)
                }
            default:
                break
            }
        }

        private func changeAppIcon(to iconName: String?) {
            guard UIApplication.shared.supportsAlternateIcons else {
                presentAlert(title: "Không hỗ trợ đổi Icon", message: "Thiết bị iOS hiện tại không hỗ trợ đổi biểu tượng ứng dụng.")
                return
            }
            if UIApplication.shared.alternateIconName == iconName {
                return
            }
            UIApplication.shared.setAlternateIconName(iconName) { [weak self] error in
                if let error {
                    Task { @MainActor in
                        self?.presentAlert(title: "Chưa thể đổi Icon", message: error.localizedDescription)
                    }
                }
            }
        }

        private func presentPrintSheet() {
            guard let webView, UIPrintInteractionController.isPrintingAvailable else { return }
            let printController = UIPrintInteractionController.shared
            let printInfo = UIPrintInfo(dictionary: nil)
            printInfo.jobName = "Tử Vi Đẩu Số — Báo cáo luận giải"
            printInfo.outputType = .general
            printController.printInfo = printInfo
            printController.printFormatter = webView.viewPrintFormatter()
            printController.present(animated: true, completionHandler: nil)
        }

        private func shareJSON(content: String, filename: String) {
            shareBinaryData(data: Data(content.utf8), filename: filename.isEmpty ? "ho-so-tu-vi.json" : filename)
        }

        private func shareBinaryData(data: Data, filename: String) {
            guard let webView else { return }
            let cleanName = (filename as NSString).lastPathComponent
            let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(cleanName.isEmpty ? "export.dat" : cleanName)
            do {
                try data.write(to: fileURL, options: .atomic)
                let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
                if let popover = activity.popoverPresentationController {
                    popover.sourceView = webView
                    popover.sourceRect = CGRect(x: webView.bounds.midX, y: webView.bounds.midY, width: 1, height: 1)
                    popover.permittedArrowDirections = []
                }
                topViewController(from: webView)?.present(activity, animated: true)
            } catch {
                presentAlert(title: "Không thể xuất tệp", message: error.localizedDescription)
            }
        }

        private func topViewController(from view: UIView) -> UIViewController? {
            var controller = view.window?.rootViewController
            while let presented = controller?.presentedViewController { controller = presented }
            return controller
        }

        private func presentAlert(title: String, message: String) {
            guard let webView, let presenter = topViewController(from: webView) else { return }
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Đóng", style: .default))
            presenter.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Đóng", style: .default) { _ in completionHandler() })
            topViewController(from: webView)?.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "Đồng ý", style: .default) { _ in completionHandler(true) })
            topViewController(from: webView)?.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
            topViewController(from: webView)?.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard navigationAction.navigationType == .linkActivated,
                  let url = navigationAction.request.url,
                  !url.isFileURL,
                  ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            UIApplication.shared.open(url)
        }
    }
}
