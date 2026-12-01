import SwiftUI

struct PrivateDocumentPreview: View {
    let path: String
    var onPreview: ((URL) -> Void)? = nil
    @State private var url: URL?
    @State private var failed = false
    var body: some View {
        VStack {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFit().frame(maxHeight: 200) }
                    else if phase.error != nil { Text("Не удалось загрузить изображение") }
                    else { ProgressView() }
                }.onTapGesture { onPreview?(url) }
            } else if failed {
                Button("Повторить загрузку приватного документа") { Task { await load() } }
            } else { ProgressView("Загрузка приватного документа…") }
        }.task(id: path) { await load() }
    }
    private func load() async {
        url = nil
        failed = false
        do { url = try await StorageService().signedDocumentURL(path) }
        catch { url = nil; failed = true }
    }
}
