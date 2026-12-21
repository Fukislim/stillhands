import Foundation
import StillhandsCore

enum FaceStore {
    static let url = PrivateFolder.support.appending(path: "face.json")

    static func load() -> FaceTemplate? {
        guard let data = try? Data(contentsOf: url), let template = try? JSONDecoder().decode(FaceTemplate.self, from: data),
              template.modelID == FaceTemplate.currentModelID else { return nil }
        return template
    }

    static func save(_ template: FaceTemplate) throws {
        PrivateFolder.prepare(PrivateFolder.support)
        try JSONEncoder().encode(template).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    static func delete() {
        try? FileManager.default.removeItem(at: url)
    }
}
