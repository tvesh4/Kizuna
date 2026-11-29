import Foundation
import Combine

struct GardenWatering: Identifiable, Codable {
    var id: UUID = UUID()
    let entryID: UUID
    let date: Date
    let reflection: String?
}

@MainActor
final class GardenCareStore: ObservableObject {
    @Published private(set) var waterings: [GardenWatering] = []
    @Published private(set) var loadingError: String?

    private let fileURL: URL

    init() {
        fileURL = URL.documentsDirectory
            .appendingPathComponent("garden-waterings.json")

        load()
    }

    func history(for entryID: UUID) -> [GardenWatering] {
        waterings
            .filter { $0.entryID == entryID }
            .sorted { $0.date > $1.date }
    }

    func water(
        entryID: UUID,
        reflection: String
    ) throws {
        // Don't overwrite a file that failed to load.
        guard loadingError == nil else {
            throw GardenCareError.unreadableHistory
        }

        let trimmed = reflection.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let watering = GardenWatering(
            entryID: entryID,
            date: Date(),
            reflection: trimmed.isEmpty ? nil : trimmed
        )

        var updated = waterings
        updated.append(watering)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let data = try encoder.encode(updated)

        // Atomic writing helps avoid a partially written JSON file.
        try data.write(to: fileURL, options: .atomic)

        // Update the UI only after saving succeeds.
        waterings = updated
    }

    private func load() {
        guard FileManager.default.fileExists(
            atPath: fileURL.path
        ) else {
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            waterings = try JSONDecoder().decode(
                [GardenWatering].self,
                from: data
            )
        } catch {
            loadingError = error.localizedDescription
        }
    }
}

private enum GardenCareError: LocalizedError {
    case unreadableHistory

    var errorDescription: String? {
        """
        Your watering history couldn’t be loaded. \
        New watering has been paused to avoid overwriting it.
        """
    }
}
