import Foundation
import FirebaseAuth
import Combine

@MainActor
class AuthService: ObservableObject {
    static let shared = AuthService()

    @Published var currentUser: User?
    @Published var isAuthenticated = false
    @Published var isLoading = true

    /// Local mode: everything is kept on the phone and no account is used (see `DataStore`).
    /// Only ever turned on for the China mainland App Store with no user and a failed sign-in.
    @Published private(set) var isLocalMode = UserDefaults.standard.bool(forKey: AuthService.localModeKey)
    private static let localModeKey = "localDataMode"

    private var authStateListener: AuthStateDidChangeListenerHandle?

    private init() {
        setupAuthStateListener()
    }

    deinit {
        if let listener = authStateListener {
            Auth.auth().removeStateDidChangeListener(listener)
        }
    }

    private func setupAuthStateListener() {
        authStateListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                let user = Self.debugHidesUser ? nil : user
                self?.currentUser = user
                self?.isAuthenticated = user != nil
                self?.isLoading = false
            }
        }
    }

    /// Sign in anonymously
    func signInAnonymously() async throws -> String {
        #if DEBUG
        // Tests: `-simulateFirebaseBlocked YES` makes a new sign-in fail at once, the way it does
        // where Google's servers can't be reached. A user who is already signed in stays signed in.
        if UserDefaults.standard.bool(forKey: "simulateFirebaseBlocked") {
            if let uid = currentUserId { return uid }
            throw NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        }
        #endif
        let result = try await Auth.auth().signInAnonymously()
        return result.user.uid
    }

    /// Get current user ID
    var currentUserId: String? {
        if Self.debugHidesUser { return nil }
        return Auth.auth().currentUser?.uid
    }

    /// Check if user is signed in
    var isSignedIn: Bool {
        currentUserId != nil
    }

    /// Turns local mode on. It stays on for this phone.
    func enterLocalMode() {
        UserDefaults.standard.set(true, forKey: Self.localModeKey)
        isLocalMode = true
    }

    /// Tests: `-simulateNoFirebaseUser YES` hides the simulator's own signed-in user, to stand in
    /// for a phone that has never been able to sign in.
    private static var debugHidesUser: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "simulateNoFirebaseUser")
        #else
        return false
        #endif
    }

    #if DEBUG
    /// Tests: `-resetLocalData YES` forgets local mode and deletes the local files.
    func debugResetLocalMode() async {
        // A local-mode test run may have finished onboarding for real; undo that with it.
        if isLocalMode { UserDefaults.standard.removeObject(forKey: "onboardingComplete") }
        UserDefaults.standard.removeObject(forKey: Self.localModeKey)
        isLocalMode = false
        try? await LocalStore.shared.deleteAll()
    }
    #endif

    /// Sign out
    func signOut() throws {
        try Auth.auth().signOut()
    }

    /// Delete current user account
    func deleteUser() async throws {
        try await Auth.auth().currentUser?.delete()
    }
}
