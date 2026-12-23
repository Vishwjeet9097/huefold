import AppKit
import SwiftUI

/// Confirms what happened after icons were applied or restored.
struct ResultScreen: View {
    @EnvironmentObject var model: AppModel
    let result: ApplyResult
    @State private var appeared = false

    private var succeeded: Bool { result.failed.isEmpty }

    private var title: String {
        if !succeeded { return result.done.isEmpty ? "Could not apply" : "Partly applied" }
        return result.restored ? "Default icon restored" : "Applied successfully"
    }

    private var message: String {
        let count = result.done.count
        let folders = count == 1 ? "1 folder" : "\(count) folders"
        var text = result.restored ? "\(folders) restored." : "\(folders) updated with the new icon."
        if !succeeded {
            let names = result.failed.prefix(4).map(\.lastPathComponent).joined(separator: ", ")
            text += "\n\(result.failed.count) failed: \(names). Check that you have permission to change them."
        }
        return text
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.18).ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 64))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, succeeded ? .green : .orange)
                    .symbolEffect(.bounce, value: appeared)

                Text(title).font(.title.weight(.semibold))
                Text(message)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    ForEach(result.done.prefix(5), id: \.self) { url in
                        VStack(spacing: 4) {
                            // Read back from Finder, so this is what was really saved.
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable()
                                .frame(width: 64, height: 64)
                            Text(url.lastPathComponent)
                                .font(.caption)
                                .lineLimit(1)
                                .frame(width: 76)
                        }
                    }
                    if result.done.count > 5 {
                        Text("+\(result.done.count - 5)").font(.headline).foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 12) {
                    if !result.done.isEmpty {
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting(result.done)
                        }
                        .glassButton()
                    }
                    Button("Done") { model.result = nil }
                        .glassButton(prominent: true)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.extraLarge)
                .padding(.top, 6)
            }
            .padding(32)
            .frame(width: 480)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 30, y: 12)
        }
        .onExitCommand { model.result = nil }
        .onAppear { appeared = true }
    }
}
