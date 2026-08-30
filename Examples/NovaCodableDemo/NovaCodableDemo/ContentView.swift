import SwiftUI

struct ContentView: View {
    @State private var selected: ExampleCase? = ExampleCase.all.first
    @State private var jsonText: String = ExampleCase.all.first?.sampleJSON ?? ""
    @State private var output: String = "选择左侧示例，点「运行」验证编解码。"

    var body: some View {
        NavigationSplitView {
            List(ExampleCase.all, selection: $selected) { example in
                VStack(alignment: .leading, spacing: 4) {
                    Text(example.title)
                        .font(.headline)
                    Text(example.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tag(example)
            }
            .navigationTitle("NovaCodable")
            .onChange(of: selected) { _, newValue in
                guard let newValue else { return }
                jsonText = newValue.sampleJSON
                output = "已切换到「\(newValue.title)」，点运行查看结果。"
            }
        } detail: {
            if let selected {
                ExampleDetailView(
                    example: selected,
                    jsonText: $jsonText,
                    output: $output
                )
            } else {
                ContentUnavailableView("选择示例", systemImage: "list.bullet.rectangle")
            }
        }
    }
}

private struct ExampleDetailView: View {
    let example: ExampleCase
    @Binding var jsonText: String
    @Binding var output: String

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(example.title)
                        .font(.title2.bold())
                    Text(example.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("运行") { run() }
                    .buttonStyle(.borderedProminent)
                Button("重置 JSON") {
                    jsonText = example.sampleJSON
                }
                .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            HStack(spacing: 0) {
                pane(title: "输入 JSON") {
                    TextEditor(text: $jsonText)
                        .font(.system(.body, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                }

                Divider()

                pane(title: "输出") {
                    ScrollView {
                        Text(output)
                            .font(.system(.body, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(12)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func pane<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            Divider()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func run() {
        do {
            guard let data = jsonText.data(using: .utf8) else {
                output = "❌ JSON 不是合法 UTF-8"
                return
            }
            output = try example.run(data)
        } catch {
            output = "❌ \(error)"
        }
    }
}

#Preview {
    ContentView()
}
