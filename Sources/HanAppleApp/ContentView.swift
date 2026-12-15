import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("首页", systemImage: "house.fill")
                }

            FeatureView()
                .tabItem {
                    Label("功能", systemImage: "square.grid.2x2.fill")
                }

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape.fill")
                }
        }
    }
}

struct HomeView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("你好，Han")
                        .font(.largeTitle.bold())

                    Text("这是你的苹果应用模板，iPhone 和 Mac 都能运行。在这里开始添加你的功能。")
                        .font(.body)
                        .foregroundStyle(.secondary)

                    GroupBox("快速开始") {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("修改 Sources/HanAppleApp 里的 Swift 文件", systemImage: "hammer.fill")
                            Label("推送到 GitHub 后自动编译打包", systemImage: "arrow.triangle.2.circlepath")
                            Label("在 Actions 页面下载编译好的应用", systemImage: "arrow.down.circle.fill")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
            .navigationTitle("我的应用")
        }
    }
}

struct FeatureView: View {
    @State private var counter = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("计数器示例")
                    .font(.title2.bold())

                Text("\(counter)")
                    .font(.system(size: 64, weight: .bold, design: .rounded))

                HStack(spacing: 16) {
                    Button("减一") { counter -= 1 }
                        .buttonStyle(.bordered)

                    Button("加一") { counter += 1 }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .navigationTitle("功能")
        }
    }
}

struct SettingsView: View {
    @AppStorage("darkModeEnabled") private var darkModeEnabled = false
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true

    var body: some View {
        NavigationStack {
            Form {
                Section("偏好") {
                    Toggle("深色模式", isOn: $darkModeEnabled)
                    Toggle("通知", isOn: $notificationsEnabled)
                }

                Section("关于") {
                    LabeledContent("版本", value: "1.0")
                    LabeledContent("平台", value: platformName)
                }
            }
            .navigationTitle("设置")
        }
    }

    private var platformName: String {
        #if os(iOS)
        return "iOS"
        #elseif os(macOS)
        return "macOS"
        #else
        return "未知"
        #endif
    }
}

#Preview {
    ContentView()
}
