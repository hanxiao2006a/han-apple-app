import SwiftUI
import WebKit

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

final class WebViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var lastDownloadURL: URL?
    @Published var downloadMessage: String?
}

#if os(iOS)
struct WebContentView: UIViewRepresentable {
    let url: URL
    let model: WebViewModel

    func makeCoordinator() -> WebViewCoordinator {
        WebViewCoordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = makeWebView(coordinator: context.coordinator)
        load(webView, coordinator: context.coordinator)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.loadedURL != url {
            load(webView, coordinator: context.coordinator)
        }
    }

    private func load(_ webView: WKWebView, coordinator: WebViewCoordinator) {
        coordinator.loadedURL = url
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }
}
#elseif os(macOS)
struct WebContentView: NSViewRepresentable {
    let url: URL
    let model: WebViewModel

    func makeCoordinator() -> WebViewCoordinator {
        WebViewCoordinator(model: model)
    }

    func makeNSView(context: Context) -> WKWebView {
        let webView = makeWebView(coordinator: context.coordinator)
        load(webView, coordinator: context.coordinator)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if context.coordinator.loadedURL != url {
            load(webView, coordinator: context.coordinator)
        }
    }

    private func load(_ webView: WKWebView, coordinator: WebViewCoordinator) {
        coordinator.loadedURL = url
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }
}
#endif

private func makeWebView(coordinator: WebViewCoordinator) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    // Persistent store: localStorage / IndexedDB progress survives relaunch.
    configuration.websiteDataStore = .default()
    configuration.defaultWebpagePreferences.allowsContentJavaScript = true
    configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
    // Pronunciation audio and other media may start without an extra tap.
    configuration.mediaTypesRequiringUserActionForPlayback = []
    #if os(iOS)
    configuration.allowsInlineMediaPlayback = true
    configuration.allowsPictureInPictureMediaPlayback = true
    #endif

    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.navigationDelegate = coordinator
    webView.uiDelegate = coordinator
    webView.allowsBackForwardNavigationGestures = true
    #if os(iOS)
    webView.scrollView.contentInsetAdjustmentBehavior = .never
    webView.backgroundColor = .systemBackground
    webView.isOpaque = false
    #endif
    return webView
}

final class WebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private weak var model: WebViewModel?
    var loadedURL: URL?
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    init(model: WebViewModel) {
        self.model = model
        super.init()
    }

    private func updateModel(_ change: @escaping (WebViewModel) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let model = self?.model else { return }
            change(model)
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        updateModel {
            $0.isLoading = true
            $0.errorMessage = nil
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        updateModel { $0.isLoading = false }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        reportLoadError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reportLoadError(error)
    }

    private func reportLoadError(_ error: Error) {
        let nsError = error as NSError
        // -999 (cancelled) happens on redirects/interrupted loads; not a failure.
        guard nsError.code != NSURLErrorCancelled else { return }
        updateModel {
            $0.isLoading = false
            $0.errorMessage = "页面加载失败：\(error.localizedDescription)"
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if ["http", "https", "file", "about", "data", "blob"].contains(scheme) {
            decisionHandler(.allow)
        } else {
            openExternal(url)
            decisionHandler(.cancel)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if !navigationResponse.canShowMIMEType {
            decisionHandler(.download)
            return
        }
        if let httpResponse = navigationResponse.response as? HTTPURLResponse,
           let disposition = httpResponse.value(forHTTPHeaderField: "Content-Disposition"),
           disposition.lowercased().contains("attachment") {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        do {
            let directory = try downloadsDirectory()
            let destination = uniqueURL(in: directory, filename: suggestedFilename)
            downloadDestinations[ObjectIdentifier(download)] = destination
            completionHandler(destination)
        } catch {
            updateModel { $0.errorMessage = "无法保存下载文件：\(error.localizedDescription)" }
            completionHandler(nil)
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        let destination = downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        updateModel {
            $0.lastDownloadURL = destination
            $0.downloadMessage = destination.map { "已保存：\($0.lastPathComponent)" }
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        updateModel { $0.errorMessage = "下载失败：\(error.localizedDescription)" }
    }

    private func downloadsDirectory() throws -> URL {
        let documents = try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = documents.appendingPathComponent("Downloads", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func uniqueURL(in directory: URL, filename: String) -> URL {
        let safeName = filename.isEmpty ? "download" : filename
        var candidate = directory.appendingPathComponent(safeName)
        let base = candidate.deletingPathExtension().lastPathComponent
        let ext = candidate.pathExtension
        var counter = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let name = ext.isEmpty ? "\(base)-\(counter)" : "\(base)-\(counter).\(ext)"
            candidate = directory.appendingPathComponent(name)
            counter += 1
        }
        return candidate
    }

    // MARK: - WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // New-window links stay inside the app.
        if let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        presentPanel(message: message, showsCancel: false, promptDefault: nil) { _, _ in
            completionHandler()
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        presentPanel(message: message, showsCancel: true, promptDefault: nil) { confirmed, _ in
            completionHandler(confirmed)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        presentPanel(message: prompt, showsCancel: true, promptDefault: defaultText ?? "") { confirmed, text in
            completionHandler(confirmed ? text : nil)
        }
    }

    #if os(macOS)
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.begin { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }
    #endif

    private func presentPanel(
        message: String,
        showsCancel: Bool,
        promptDefault: String?,
        completion: @escaping (Bool, String?) -> Void
    ) {
        #if os(iOS)
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow })
            .first?.rootViewController else {
            completion(false, nil)
            return
        }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        let alert = UIAlertController(title: "晓寒词典", message: message, preferredStyle: .alert)
        if let promptDefault {
            alert.addTextField { $0.text = promptDefault }
        }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completion(true, alert.textFields?.first?.text)
        })
        if showsCancel {
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                completion(false, nil)
            })
        }
        top.present(alert, animated: true)
        #elseif os(macOS)
        let alert = NSAlert()
        alert.messageText = "晓寒词典"
        alert.informativeText = message
        alert.addButton(withTitle: "确定")
        if showsCancel {
            alert.addButton(withTitle: "取消")
        }
        var textField: NSTextField?
        if let promptDefault {
            let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
            field.stringValue = promptDefault
            alert.accessoryView = field
            textField = field
        }
        let response = alert.runModal()
        completion(response == .alertFirstButtonReturn, textField?.stringValue)
        #endif
    }

    private func openExternal(_ url: URL) {
        #if os(iOS)
        UIApplication.shared.open(url)
        #elseif os(macOS)
        NSWorkspace.shared.open(url)
        #endif
    }
}
