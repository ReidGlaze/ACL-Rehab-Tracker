#if DEBUG
import Foundation
import UIKit

/// Checks `LocalStore` against a throwaway folder. There is no unit-test target for app code, so
/// a UI test starts the app with `-localStoreSelfTest YES` and reads the result off the screen.
enum LocalStoreSelfTest {
    static func run() async -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("LocalStoreSelfTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        var failures: [String] = []
        var count = 0
        func check(_ name: String, _ condition: Bool) {
            count += 1
            if !condition { failures.append(name) }
        }

        do {
            let store = LocalStore(directory: folder)

            // Empty to start with
            check("empty profile", await store.loadProfile() == nil)
            check("empty measurements", await store.loadMeasurements().isEmpty)

            // Profile save and load
            let surgery = Date(timeIntervalSince1970: 1_790_000_000)
            try await store.saveProfile(UserProfile(name: "Sam", surgeryDate: surgery, injuredKnee: .left, injuryType: .aclMeniscus, createdAt: surgery))
            let profile = await store.loadProfile()
            check("profile name", profile?.name == "Sam")
            check("profile knee", profile?.injuredKnee == .left)
            check("profile injury", profile?.injuryType == .aclMeniscus)
            check("profile date", profile?.surgeryDate == surgery)

            // Measurements save and load, newest first, every field kept
            let older = Measurement(id: "a", type: .extension, angle: 5, timestamp: Date(timeIntervalSince1970: 1_790_000_100), weekPostOp: 1, photoUrl: "")
            let newer = Measurement(id: "b", type: .flexion, angle: 95, timestamp: Date(timeIntervalSince1970: 1_790_000_200), weekPostOp: 2,
                                    photoUrl: LocalStore.photoScheme + "b", method: .onDevice, adjusted: true)
            try await store.saveMeasurement(older)
            try await store.saveMeasurement(newer)
            var list = await store.loadMeasurements()
            check("two measurements", list.count == 2)
            check("newest first", list.first?.id == "b")
            check("fields kept", list.first?.type == .flexion && list.first?.angle == 95 && list.first?.weekPostOp == 2
                  && list.first?.method == .onDevice && list.first?.adjusted == true && list.first?.timestamp == newer.timestamp)
            check("optional fields stay empty", list.last?.method == nil && list.last?.adjusted == nil)
            try await store.saveMeasurement(newer)
            let countAfterResave = await store.loadMeasurements().count
            check("saving again replaces, not duplicates", countAfterResave == 2)
            let madeId = try await store.saveMeasurement(Measurement(type: .extension, angle: 1, weekPostOp: 0))
            let countAfterNew = await store.loadMeasurements().count
            check("an id is made when missing", !madeId.isEmpty && countAfterNew == 3)
            try await store.deleteMeasurement(id: madeId)

            // Photo round trip
            let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30)).image { context in
                UIColor.red.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
            }
            let photoUrl = try await store.savePhoto(measurementId: "b", image: image)
            check("photo link is local", photoUrl == "local:b" && !photoUrl.hasPrefix("http"))
            let loaded = try await store.loadPhoto(photoUrl)
            check("photo round trip", loaded.size.width * loaded.scale == image.size.width * image.scale
                  && loaded.size.height * loaded.scale == image.size.height * image.scale)
            check("a web link is refused", (try? await store.loadPhoto("https://example.com/a.jpg")) == nil)

            // Delete one: the measurement and its photo
            try await store.deleteMeasurement(id: "b")
            list = await store.loadMeasurements()
            check("delete one", list.count == 1 && list.first?.id == "a")
            check("its photo is gone", (try? await store.loadPhoto(photoUrl)) == nil)

            // A second store on the same folder reads what the first wrote (a relaunch)
            check("survives relaunch", await LocalStore(directory: folder).loadMeasurements().count == 1)

            // Damaged files read as empty, without a crash, and saving works again
            try Data("not json {".utf8).write(to: folder.appendingPathComponent("measurements.json"))
            try Data([0xFF, 0x00, 0x12]).write(to: folder.appendingPathComponent("profile.json"))
            check("damaged measurements read as empty", await store.loadMeasurements().isEmpty)
            check("damaged profile reads as none", await store.loadProfile() == nil)
            check("damaged file is set aside", FileManager.default.fileExists(atPath: folder.appendingPathComponent("measurements.json.damaged").path))
            try await store.saveMeasurement(older)
            check("saving works after damage", await store.loadMeasurements().count == 1)

            // Delete everything
            try await store.deleteAll()
            check("delete all: measurements", await store.loadMeasurements().isEmpty)
            check("delete all: profile", await store.loadProfile() == nil)
            check("delete all: folder", !FileManager.default.fileExists(atPath: folder.path))
            try await store.deleteAll()
            check("delete all twice is harmless", true)
        } catch {
            failures.append("threw \(error)")
        }

        return failures.isEmpty ? "PASS \(count)/\(count)" : "FAIL \(failures.joined(separator: "; "))"
    }
}
#endif
