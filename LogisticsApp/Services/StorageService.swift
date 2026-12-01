import Foundation
import Combine
import Supabase

@MainActor
class StorageService: ObservableObject {
    private let client = SupabaseManager.client
    private let bucket = "driver-documents"

    // MARK: - Upload Document File

    func uploadDocumentFile(
        userId: String,
        documentType: DocumentType,
        fileData: Data,
        fileName: String
    ) async throws -> String {
        let cleanUserId = userId.lowercased()
        let path = "\(cleanUserId)/\(documentType.fieldName)/\(fileName)"
        let options = FileOptions(
            cacheControl: "3600",
            contentType: getContentType(for: fileName),
            upsert: false
        )

        _ = try await client.storage
            .from(bucket)
            .upload(path, data: fileData, options: options)

        return path
    }

    // MARK: - Delete Document File

    func signedDocumentURL(_ stored: String) async throws -> URL {
        var path = stored
        if let url = URL(string: stored), url.scheme != nil {
            guard url.host == SupabaseConfig.url.host,
                  let range = url.path.range(of: "/driver-documents/") else { throw FreightFailure.invalidFile }
            path = String(url.path[range.upperBound...])
        }
        return try await client.storage.from(bucket).createSignedURL(path: path, expiresIn: 300)
    }

    func deleteDocumentFile(path: String) async throws {
        _ = try await client.storage
            .from(bucket)
            .remove(paths: [path])
    }

    // MARK: - Download Document File

    func downloadDocumentFile(path: String) async throws -> Data {
        try await client.storage
            .from(bucket)
            .download(path: path)
    }

    // MARK: - Helper Methods

    private func getContentType(for fileName: String) -> String {
        let fileExtension = (fileName as NSString).pathExtension.lowercased()

        switch fileExtension {
        case "pdf":
            return "application/pdf"
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "heic":
            return "image/heic"
        default:
            return "application/octet-stream"
        }
    }
}
