import SwiftUI

/// Download, progress and remove buttons for the optional local cleanup model, shown where
/// Polished needs it (Style, and Settings › Cleanup) on Macs without Apple Intelligence.
struct LocalCleanupModelControls: View {
    var isLocked = false
    private var localModel = LocalCleanupModel.shared
    @State private var confirmRemoveModel = false

    init(isLocked: Bool = false) {
        self.isLocked = isLocked
    }

    var body: some View {
        switch localModel.phase {
        case .downloading:
            HStack(spacing: Theme.s3) {
                ProgressView(value: localModel.downloadFraction)
                    .tint(Theme.signal)
                    .accessibilityLabel("Downloading the cleanup model")
                Text("\(Int(localModel.downloadFraction * 100))%")
                    .font(.hkMeta.monospacedDigit())
                    .foregroundStyle(Theme.ink2)
                Button("Cancel") { localModel.cancelDownload() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        case .loading:
            HStack(spacing: Theme.s3) {
                ProgressView().controlSize(.small).accessibilityLabel("Loading the cleanup model")
                Text("Loading…").font(.hkCaption).foregroundStyle(Theme.ink2)
            }
        default:
            HStack(spacing: Theme.s2) {
                if localModel.isDownloaded {
                    Button("Remove model") { confirmRemoveModel = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(localModel.isBusy || isLocked)
                        .confirmationDialog("Remove the local cleanup model?", isPresented: $confirmRemoveModel,
                                            titleVisibility: .visible) {
                            Button("Remove model", role: .destructive) { localModel.removeModel() }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("Polished cleanup will pause until you download it again.")
                        }
                } else {
                    Button(downloadTitle) { localModel.download() }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
    }

    private var downloadTitle: String {
        if case .failed = localModel.phase { return "Try again" }
        return "Download \(ByteCountFormatter.string(fromByteCount: localModel.file.bytes, countStyle: .file))"
    }
}
