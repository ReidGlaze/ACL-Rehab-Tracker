import Foundation
import UIKit

/// Where the screens read and write the profile, the measurements and their photos.
///
/// With a signed-in user it forwards to Firestore and Storage exactly as the screens did
/// themselves before. In local mode it forwards to `LocalStore`, and nothing leaves the phone.
///
/// Local mode is entered only when the App Store is China mainland, there is no signed-in user,
/// and an anonymous sign-in attempt failed or timed out (`ContentView.ensureAuthenticated`). Once
/// entered it stays on for that phone: nothing saved locally is uploaded later.
@MainActor
final class DataStore {
    static let shared = DataStore()

    private init() {}

    private var auth: AuthService { AuthService.shared }

    var isLocalMode: Bool { auth.isLocalMode }

    /// True when data can be read and saved: a signed-in user, or local mode.
    var isReady: Bool { isLocalMode || auth.currentUserId != nil }

    private func requireUser() throws -> String {
        guard let uid = auth.currentUserId else { throw DataStoreError.notSignedIn }
        return uid
    }

    // MARK: - Profile

    func getUserProfile() async throws -> UserProfile? {
        if isLocalMode { return await LocalStore.shared.loadProfile() }
        return try await FirestoreService.shared.getUserProfile(uid: requireUser())
    }

    func saveUserProfile(_ profile: UserProfile) async throws {
        if isLocalMode { return try await LocalStore.shared.saveProfile(profile) }
        try await FirestoreService.shared.saveUserProfile(uid: requireUser(), profile: profile)
    }

    // MARK: - Measurements

    func getMeasurements() async throws -> [Measurement] {
        if isLocalMode { return await LocalStore.shared.loadMeasurements() }
        return try await FirestoreService.shared.getMeasurements(uid: requireUser())
    }

    @discardableResult
    func saveMeasurement(_ measurement: Measurement) async throws -> String {
        if isLocalMode { return try await LocalStore.shared.saveMeasurement(measurement) }
        return try await FirestoreService.shared.saveMeasurement(uid: requireUser(), measurement: measurement)
    }

    func deleteMeasurement(_ measurement: Measurement) async throws {
        guard let measurementId = measurement.id else { return }
        if isLocalMode { return try await LocalStore.shared.deleteMeasurement(id: measurementId) }
        let uid = try requireUser()
        // Delete photo from Storage if it exists
        if !measurement.photoUrl.isEmpty {
            try? await StorageService.shared.deletePhoto(uid: uid, measurementId: measurementId)
        }
        // Delete measurement from Firestore
        try await FirestoreService.shared.deleteMeasurement(uid: uid, measurementId: measurementId)
    }

    // MARK: - Photos

    /// Stores the photo and returns what goes in the measurement's `photoUrl`.
    func savePhoto(measurementId: String, image: UIImage) async throws -> String {
        if isLocalMode { return try await LocalStore.shared.savePhoto(measurementId: measurementId, image: image) }
        return try await StorageService.shared.uploadImage(uid: requireUser(), measurementId: measurementId, image: image)
    }

    func loadImage(from photoUrl: String) async throws -> UIImage {
        if photoUrl.hasPrefix(LocalStore.photoScheme) { return try await LocalStore.shared.loadPhoto(photoUrl) }
        return try await StorageService.shared.downloadImage(from: photoUrl)
    }

    // MARK: - Delete everything

    /// Profile's delete button. Online: the user's data, then the account, as before. Local mode:
    /// every local file; the phone stays in local mode.
    func deleteAllData() async throws {
        if isLocalMode { return try await LocalStore.shared.deleteAll() }
        if let uid = auth.currentUserId {
            try await FirestoreService.shared.deleteUserData(uid: uid)
        }
        try await auth.deleteUser()
    }
}

enum DataStoreError: LocalizedError {
    case notSignedIn

    var errorDescription: String? {
        String(localized: "Unable to connect. Please check your internet connection and try again.")
    }
}
