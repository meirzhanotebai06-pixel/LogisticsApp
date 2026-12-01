import SwiftUI
import PhotosUI
import Supabase

private struct Measurement: Decodable, Identifiable {
    let id: UUID
    let question: String
    let file_path: String?
}

struct MeasurementSection: View {
    let carrier: String
    let plate: String
    let admin: Bool
    @State private var rows: [Measurement] = []
    @State private var question = ""
    @State private var busy = false
    @State private var failed = false
    private let client = SupabaseManager.client

    var body: some View {
        Section {
            if admin {
                TextField("Какой замер нужен?", text: $question)
                Button("Запросить замер") {
                    Task { await perform {
                        let params = ["p_carrier": carrier, "p_id": UUID().uuidString, "p_question": question]
                        try await client.rpc("request_truck_measurement", params: params).execute()
                        question = ""
                    } }
                }.disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 || busy)
            }
            ForEach(rows) { row in
                VStack(alignment: .leading) {
                    Text(row.question)
                    if let path = row.file_path { PrivateDocumentPreview(path: path) }
                    else if !admin {
                        MeasurementPhotoButton { data in
                            await perform {
                                let path = "\(carrier.lowercased())/measurements/\(row.id.uuidString.lowercased())/\(UUID().uuidString).jpg"
                                try await client.storage.from("driver-documents").upload(path, data: data, options: FileOptions(contentType: "image/jpeg"))
                                try await client.rpc("submit_truck_measurement", params: ["p_id": row.id.uuidString, "p_path": path]).execute()
                            }
                        }
                    }
                }
            }
            if failed { Button("Повторить загрузку") { Task { await perform {} } } }
        }.task(id: plate) { await perform {} }
    }

    @MainActor private func perform(_ action: () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do {
            try await action()
            rows = try await client.from("truck_measurements").select().eq("carrier_id", value: carrier)
                .eq("plate", value: plate.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()).order("created_at").execute().value
            failed = false
        } catch { failed = true }
    }
}

private struct MeasurementPhotoButton: View {
    let send: (Data) async -> Void
    @State private var item: PhotosPickerItem?
    @State private var failed = false
    var body: some View {
        PhotosPicker(selection: $item, matching: .images) { Text("Прикрепить фото замера") }
            .task(id: item) {
                guard let item else { return }
                guard let original = try? await item.loadTransferable(type: Data.self),
                      let data = UIImage(data: original)?.jpegData(compressionQuality: 0.75),
                      data.count <= 10_485_760 else { failed = true; return }
                failed = false
                await send(data)
                self.item = nil
            }
        if failed { Text("Выберите изображение до 10 МБ.") }
    }
}
