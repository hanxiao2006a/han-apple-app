import SwiftUI

#if os(macOS)
import AppKit
#endif

struct ContentView: View {
    @StateObject private var webViewModel = WebViewModel()
    @State private var indexURL: URL?
    @State private var preparationError: String?
    @State private var preparationID = 0

    var body: some View {
        ZStack {
            if let indexURL {
                WebContentView(url: indexURL, model: webViewModel)
                    #if os(iOS)
                    .ignoresSafeArea()
                    #endif
            } else if let preparationError {
                ContentUnavailableView {
                    Label("词典打开失败", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(preparationError)
                } actions: {
                    Button("重试") {
                        preparationID += 1
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                VStack(spacing: 16) {
                    ProgressView()
                    Text("正在准备晓寒词典…")
                        .foregroundStyle(.secondary)
                }
            }

            if webViewModel.isLoading {
                VStack {
                    ProgressView()
                        .padding(10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    Spacer()
                }
                .padding(.top, 12)
            }

            if let downloadMessage = webViewModel.downloadMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                        Text(downloadMessage)
                            .lineLimit(1)
                        if let fileURL = webViewModel.lastDownloadURL {
                            ShareLink(item: fileURL) {
                                Label("分享", systemImage: "square.and.arrow.up")
                            }
                            #if os(macOS)
                            Button("在访达中显示") {
                                NSWorkspace.shared.activateFileViewerSelecting([fileURL])
                            }
                            #endif
                        }
                        Button("关闭") {
                            webViewModel.downloadMessage = nil
                            webViewModel.lastDownloadURL = nil
                        }
                    }
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .padding()
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 800, minHeight: 560)
        #endif
        .task(id: preparationID) {
            await prepare()
        }
    }

    private func prepare() async {
        preparationError = nil
        do {
            let url = try await Task.detached(priority: .userInitiated) {
                try EmbeddedWebContent.prepareIndexHTML()
            }.value
            indexURL = url
        } catch {
            preparationError = error.localizedDescription
        }
    }
}

#Preview {
    ContentView()
}
