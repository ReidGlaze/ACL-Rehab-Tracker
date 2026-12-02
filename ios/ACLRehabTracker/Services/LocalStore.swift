import Foundation
import UIKit

/// Keeps the profile, the measurements and their photos in files on the phone. Used only in
/// local mode (see `DataStore`): the China mainland App Store version on a phone that cannot reach
/// the app's online storage. Nothing here is ever uploaded.
actor LocalStore {
    static let shared = LocalStore()

    /// What a locally saved measurement's `photoUrl` starts with. It never looks like a web address,
    /// so code that expects a download link cannot mistake one for the other.
    static let photoScheme = "local:"

    private let directory: URL

    /// `directory` is only passed by tests; the app uses Application Support/LocalData.
    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.directory = support.appendingPathComponent("LocalData", isDirectory: true)
        }
    }

    // MARK: - Stored shapes (plain JSON; the Firestore models use Firestore's own date type)

    private struct StoredProfile: Codable {
        var name: String
        var surgeryDate: Date
        var injuredKnee: String
        var injuryType: String
        var createdAt: Date
    }

    private struct StoredMeasurement: Codable {
        var id: String
        var type: String
        var angle: Int
        var timestamp: Date
        var weekPostOp: Int
        var photoUrl: String
        var method: String?
        var adjusted: Bool?
    }

    private var profileURL: URL { directory.appendingPathComponent("profile.json") }
    private var measurementsURL: URL { directory.appendingPathComponent("measurements.json") }
    private var photosDirectory: URL { directory.appendingPathComponent("photos", isDirectory: true) }

    private func photoURL(_ measurementId: String) -> URL {
        // Ids are UUIDs made by the app; anything else is reduced to safe file-name characters.
        let safe = measurementId.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        return photosDirectory.appendingPathComponent("\(safe).jpg")
    }

    // MARK: - Profile

    func loadProfile() -> UserProfile? {
        guard let stored: StoredProfile = read(profileURL) else { return nil }
        var profile = UserProfile(
            name: stored.name,
            surgeryDate: stored.surgeryDate,
            injuredKnee: KneeSide(rawValue: stored.injuredKnee) ?? .right,
            injuryType: InjuryType(rawValue: stored.injuryType) ?? .aclOnly,
            createdAt: stored.createdAt
        )
        profile.id = "info"
        return profile
    }

    func saveProfile(_ profile: UserProfile) throws {
        try write(StoredProfile(
            name: profile.name,
            surgeryDate: profile.surgeryDate,
            injuredKnee: profile.injuredKnee.rawValue,
            injuryType: profile.injuryType.rawValue,
            createdAt: profile.createdAt
        ), to: profileURL)
    }

    // MARK: - Measurements (newest first, like the online list)

    func loadMeasurements() -> [Measurement] {
        let stored: [StoredMeasurement] = read(measurementsURL) ?? []
        return stored
            .compactMap { item -> Measurement? in
                // A type this version doesn't know is skipped, never a crash.
                guard let type = MeasurementType(rawValue: item.type) else { return nil }
                return Measurement(
                    id: item.id,
                    type: type,
                    angle: item.angle,
                    timestamp: item.timestamp,
                    weekPostOp: item.weekPostOp,
                    photoUrl: item.photoUrl,
                    method: item.method.flatMap(MeasurementMethod.init(rawValue:)),
                    adjusted: item.adjusted
                )
            }
            .sorted { $0.timestamp > $1.timestamp }
    }

    /// Returns the measurement's id (a new one when it has none).
    @discardableResult
    func saveMeasurement(_ measurement: Measurement) throws -> String {
        let id = measurement.id ?? UUID().uuidString
        var stored: [StoredMeasurement] = read(measurementsURL) ?? []
        stored.removeAll { $0.id == id }
        stored.append(StoredMeasurement(
            id: id,
            type: measurement.type.rawValue,
            angle: measurement.angle,
            timestamp: measurement.timestamp,
            weekPostOp: measurement.weekPostOp,
            photoUrl: measurement.photoUrl,
            method: measurement.method?.rawValue,
            adjusted: measurement.adjusted
        ))
        try write(stored, to: measurementsURL)
        return id
    }

    func deleteMeasurement(id: String) throws {
        var stored: [StoredMeasurement] = read(measurementsURL) ?? []
        stored.removeAll { $0.id == id }
        try write(stored, to: measurementsURL)
        try? FileManager.default.removeItem(at: photoURL(id))
    }

    // MARK: - Photos

    /// Saves the photo and returns what to put in the measurement's `photoUrl`.
    func savePhoto(measurementId: String, image: UIImage) throws -> String {
        guard let data = image.jpegData(compressionQuality: 0.8) else {
            throw StorageError.imageConversionFailed
        }
        try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        try data.write(to: photoURL(measurementId), options: Self.writeOptions)
        return Self.photoScheme + measurementId
    }

    func loadPhoto(_ photoUrl: String) throws -> UIImage {
        guard photoUrl.hasPrefix(Self.photoScheme) else { throw StorageError.invalidURL }
        let id = String(photoUrl.dropFirst(Self.photoScheme.count))
        guard let image = UIImage(contentsOfFile: photoURL(id).path) else {
            throw StorageError.imageConversionFailed
        }
        return image
    }

    // MARK: - Everything

    /// "Delete all data": the profile, every measurement and every photo.
    func deleteAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    // MARK: - Files

    /// Whole-file writes, readable after the phone's first unlock (so a save still works while the
    /// phone is locked again), and part of the phone's normal backup like other app data.
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    /// Nil when the file is missing or can't be read. A damaged file is set aside (not deleted) so
    /// the next save starts clean without destroying what was there.
    private func read<T: Decodable>(_ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? Self.decoder.decode(T.self, from: data) { return value }
        let aside = url.appendingPathExtension("damaged")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }

    private func write<T: Encodable>(_ value: T, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Self.encoder.encode(value).write(to: url, options: Self.writeOptions)
    }
}
