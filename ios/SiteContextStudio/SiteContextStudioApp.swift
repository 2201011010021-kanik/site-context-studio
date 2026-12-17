import Security
import Photos
import SwiftUI
import WebKit

@main
struct SiteContextStudioApp: App {
    var body: some Scene {
        WindowGroup { ContentView().preferredColorScheme(.light) }
    }
}

private struct Pairing: Codable {
    var serverURL: String
    var token: String
    var url: URL { URL(string: serverURL)! }

    static func load() -> Pairing? {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let file = documents.appendingPathComponent("site-context-pairing.json")
        if let data = try? Data(contentsOf: file),
           let incoming = try? JSONDecoder().decode(Pairing.self, from: data),
           let address = URL(string: incoming.serverURL), address.scheme == "https", address.host != nil,
           incoming.token.count >= 40, Keychain.store(incoming.token) {
            UserDefaults.standard.set(address.absoluteString, forKey: "serverURL")
            try? FileManager.default.removeItem(at: file)
        }
        guard let token = Keychain.read(),
              let address = UserDefaults.standard.string(forKey: "serverURL"),
              let url = URL(string: address), url.scheme == "https", url.host != nil else { return nil }
        return Pairing(serverURL: url.absoluteString, token: token)
    }
}

private enum Keychain {
    private static let service = "studio.kaniks.sitecontext.iphone"
    private static let account = "paired-device"

    static func store(_ value: String) -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: account,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

private struct BrandSplash: View {
    @State private var appeared = false
    var body: some View {
        VStack(spacing: 15) {
            Image("BrandMark")
                .resizable()
                .frame(width: 92, height: 92)
                .clipShape(RoundedRectangle(cornerRadius: 21))
                .scaleEffect(appeared ? 1 : 0.78)
            Text("KANIKS STUDIO")
                .font(.system(size: 23, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(red: 0.15, green: 0.35, blue: 0.96))
                .opacity(appeared ? 1 : 0)
            Text("SITE CONTEXT")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(.secondary)
                .opacity(appeared ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.97, green: 0.97, blue: 0.98))
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) { appeared = true } }
    }
}

struct ContentView: View {
    @State private var pairing = Pairing.load()
    @State private var loading = true
    @State private var browserError: String?
    @State private var downloadedFile: URL?
    @State private var exportNotice: String?
    @State private var reloadID = UUID()
    @State private var newServerURL = ""

    var body: some View {
        ZStack {
            if let pairing {
                StudioBrowser(pairing: pairing, loading: $loading,
                              downloadedFile: $downloadedFile, error: $browserError,
                              exportNotice: $exportNotice)
                    .id(reloadID)
                if loading { BrandSplash().transition(.opacity) }
                if let browserError { errorPanel(browserError) }
                if let exportNotice {
                    VStack {
                        Text(exportNotice)
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(.black, in: Capsule())
                            .padding(.top, 12)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }
                if let downloadedFile {
                    VStack {
                        Spacer()
                        ShareLink(item: downloadedFile) {
                            Label("Share latest export", systemImage: "square.and.arrow.up")
                                .font(.subheadline.bold())
                                .padding(13)
                                .foregroundStyle(.white)
                                .background(.black, in: Capsule())
                        }
                        .padding(.bottom, 14)
                    }
                }
            } else {
                VStack(spacing: 20) {
                    Image("BrandMark")
                        .resizable()
                        .frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                    Text("Finish pairing on your Mac").font(.title2.bold())
                    Text("Keep the iPhone connected by cable while Site Context Studio is paired. Then reopen the app.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Check again") { pairing = Pairing.load() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(28)
            }
        }
        .background(Color(red: 0.97, green: 0.97, blue: 0.98))
        .onAppear { pairing = Pairing.load() }
    }

    private func errorPanel(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image("BrandMark")
                .resizable()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 15))
            Text("Site Context is offline").font(.title2.bold())
            Text(message).font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Try again") {
                browserError = nil
                loading = true
                reloadID = UUID()
            }
            .buttonStyle(.borderedProminent)
            TextField("New HTTPS server address", text: $newServerURL)
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .foregroundStyle(.black)
            Button("Update server address") {
                guard let url = URL(string: newServerURL.trimmingCharacters(in: .whitespacesAndNewlines)),
                      url.scheme == "https", url.host != nil, let old = pairing else { return }
                UserDefaults.standard.set(url.absoluteString, forKey: "serverURL")
                pairing = Pairing(serverURL: url.absoluteString, token: old.token)
                browserError = nil
                loading = true
                reloadID = UUID()
            }
            .font(.footnote.bold())
        }
        .padding(28)
        .frame(maxWidth: 420)
        .background(Color(red: 0.97, green: 0.97, blue: 0.98), in: RoundedRectangle(cornerRadius: 24))
        .padding(24)
    }
}

private struct StudioBrowser: UIViewRepresentable {
    let pairing: Pairing
    @Binding var loading: Bool
    @Binding var downloadedFile: URL?
    @Binding var error: String?
    @Binding var exportNotice: String?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let host = pairing.url.host ?? ""
        let homeRoute = "if (location.hostname === '\(host)') history.replaceState(null, '', '#/home');"
        configuration.userContentController.addUserScript(WKUserScript(source: homeRoute,
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        configuration.userContentController.add(context.coordinator, name: "studioExport")
        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.navigationDelegate = context.coordinator
        browser.allowsBackForwardNavigationGestures = true
        browser.scrollView.contentInsetAdjustmentBehavior = .never
        var request = URLRequest(url: pairing.url.appendingPathComponent("api/mobile/session"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(pairing.token)", forHTTPHeaderField: "Authorization")
        URLSession.shared.dataTask(with: request) { _, response, requestError in
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                DispatchQueue.main.async {
                    context.coordinator.parent.error = requestError?.localizedDescription ?? "The paired server could not be reached."
                }
                return
            }
            let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, entry in
                result[String(describing: entry.key)] = String(describing: entry.value)
            }
            guard let cookie = HTTPCookie.cookies(withResponseHeaderFields: headers, for: pairing.url)
                .first(where: { $0.name == "ks_mobile" }) else {
                DispatchQueue.main.async { context.coordinator.parent.error = "The server did not finish pairing." }
                return
            }
            DispatchQueue.main.async {
                browser.configuration.websiteDataStore.httpCookieStore.setCookie(cookie) {
                    var home = URLComponents(url: pairing.url, resolvingAgainstBaseURL: false)
                    home?.fragment = "/home"
                    browser.load(URLRequest(url: home?.url ?? pairing.url, cachePolicy: .reloadIgnoringLocalCacheData))
                }
            }
        }.resume()
        return browser
    }

    func updateUIView(_ browser: WKWebView, context: Context) { context.coordinator.parent = self }

    final class Coordinator: NSObject, WKNavigationDelegate, WKDownloadDelegate, WKScriptMessageHandler {
        private struct Transfer {
            let url: URL
            let handle: FileHandle
            let expected: Int
            var received = 0
        }
        var parent: StudioBrowser
        private var downloadDestination: URL?
        private var transfers: [String: Transfer] = [:]
        init(_ parent: StudioBrowser) { self.parent = parent }

        private func destination(for filename: String) -> URL {
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let leaf = URL(fileURLWithPath: filename).lastPathComponent
            let safeName = leaf == "." || leaf == ".." || leaf.isEmpty ? "site-export.bin" : leaf
            let stem = (safeName as NSString).deletingPathExtension
            let ext = (safeName as NSString).pathExtension
            var candidate = folder.appendingPathComponent(safeName)
            var index = 2
            while FileManager.default.fileExists(atPath: candidate.path) {
                let next = ext.isEmpty ? "\(stem)-\(index)" : "\(stem)-\(index).\(ext)"
                candidate = folder.appendingPathComponent(next)
                index += 1
            }
            return candidate
        }

        private func showStatus(_ text: String) {
            DispatchQueue.main.async {
                self.parent.exportNotice = text
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    if self.parent.exportNotice == text { self.parent.exportNotice = nil }
                }
            }
        }

        private func finishFile(_ url: URL) {
            let ext = url.pathExtension.lowercased()
            if ["png", "jpg", "jpeg", "heic"].contains(ext) {
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    guard status == .authorized || status == .limited else {
                        DispatchQueue.main.async { self.parent.downloadedFile = url }
                        self.showStatus("Photos access is needed. Image saved in Files instead.")
                        return
                    }
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                    }) { saved, _ in
                        if saved {
                            try? FileManager.default.removeItem(at: url)
                            self.showStatus("Image saved to Photos")
                        } else {
                            DispatchQueue.main.async { self.parent.downloadedFile = url }
                            self.showStatus("Image saved in Files; Photos could not save it")
                        }
                    }
                }
            } else {
                DispatchQueue.main.async { self.parent.downloadedFile = url }
                showStatus("Saved to Files → On My iPhone → Site Context Studio")
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "studioExport", let body = message.body as? [String: Any],
                  let type = body["type"] as? String, let id = body["id"] as? String,
                  id.count <= 100 else { return }
            switch type {
            case "begin":
                guard let name = body["name"] as? String, name.count <= 150,
                      let size = body["size"] as? Int, size >= 0, size <= 150_000_000 else { return }
                let url = destination(for: name)
                guard FileManager.default.createFile(atPath: url.path, contents: nil),
                      let handle = try? FileHandle(forWritingTo: url) else {
                    showStatus("Could not create the export file")
                    return
                }
                transfers[id] = Transfer(url: url, handle: handle, expected: size)
            case "chunk":
                guard var transfer = transfers[id], let encoded = body["data"] as? String,
                      let bytes = Data(base64Encoded: encoded),
                      transfer.received + bytes.count <= transfer.expected else { return }
                do {
                    try transfer.handle.write(contentsOf: bytes)
                    transfer.received += bytes.count
                    transfers[id] = transfer
                } catch {
                    try? transfer.handle.close()
                    try? FileManager.default.removeItem(at: transfer.url)
                    transfers.removeValue(forKey: id)
                    showStatus("Export failed while writing to iPhone storage")
                }
            case "end":
                guard let transfer = transfers.removeValue(forKey: id) else { return }
                try? transfer.handle.close()
                guard transfer.received == transfer.expected else {
                    try? FileManager.default.removeItem(at: transfer.url)
                    showStatus("Export was incomplete. Please try again.")
                    return
                }
                finishFile(transfer.url)
            case "abort":
                guard let transfer = transfers.removeValue(forKey: id) else { return }
                try? transfer.handle.close()
                try? FileManager.default.removeItem(at: transfer.url)
                showStatus("Export was cancelled")
            default: break
            }
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            DispatchQueue.main.async { withAnimation(.easeOut(duration: 0.25)) { self.parent.loading = false } }
        }

        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            let headers = (response.response as? HTTPURLResponse)?.allHeaderFields ?? [:]
            let disposition = headers.first { String(describing: $0.key).lowercased() == "content-disposition" }
            decisionHandler(String(describing: disposition?.value ?? "").lowercased().contains("attachment") ? .download : .allow)
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                      suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
            let url = destination(for: suggestedFilename)
            downloadDestination = url
            completionHandler(url)
        }

        func downloadDidFinish(_ download: WKDownload) {
            guard let destination = downloadDestination else { return }
            finishFile(destination)
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            showStatus("Export failed: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.error = "Server unavailable: \(error.localizedDescription)" }
        }
    }
}
