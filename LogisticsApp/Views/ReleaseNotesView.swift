import SwiftUI

/// ЛЗ 10: история релизов. Данные — Resources/release-notes.json; версии совпадают с CHANGELOG.md.
struct ReleaseNote: Decodable, Identifiable {
    let version: String
    let date: String?
    let kk: [String]
    let ru: [String]
    var id: String { version }

    static let all: [ReleaseNote] = {
        guard let url = Bundle.main.url(forResource: "release-notes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([ReleaseNote].self, from: data)) ?? []
    }()
}

struct ReleaseNotesView: View {
    @AppStorage("interfaceLanguage") private var language = "kk"

    var body: some View {
        List(ReleaseNote.all) { note in
            Section {
                ForEach(language == "ru" ? note.ru : note.kk, id: \.self) { Text(verbatim: $0) }
            } header: {
                Text(verbatim: [note.version, note.date].compactMap { $0 }.joined(separator: " · "))
            }
        }
        .navigationTitle("История релизов")
    }
}
