import SwiftUI
import FirebaseCore

// AppDelegate for orientation control
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .portrait
    }
}

@main
struct ACLRehabTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        #if DEBUG
        // UI tests: `-resetMeasureMode YES` forgets the saved measuring method, like a fresh install.
        if UserDefaults.standard.bool(forKey: "resetMeasureMode") {
            UserDefaults.standard.removeObject(forKey: MeasureMode.storageKey)
            UserDefaults.standard.removeObject(forKey: "accuratePoseGuideSeen")
            UserDefaults.standard.removeObject(forKey: "accurateSelfTimerSeconds")
        }
        // UI tests: `-resetOnboarding YES` forgets that onboarding was finished, like a fresh install.
        // (Passing `-onboardingComplete NO` instead would also stop the app from ever finishing it.)
        if UserDefaults.standard.bool(forKey: "resetOnboarding") {
            UserDefaults.standard.removeObject(forKey: "onboardingComplete")
        }
        if UserDefaults.standard.bool(forKey: "resetSelfTimer") {
            UserDefaults.standard.removeObject(forKey: "accurateSelfTimerSeconds")
        }
        #endif
        #if ACL_MODEL_TEST
        guard let path = Bundle.main.path(forResource: "GoogleService-Test", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else {
            fatalError("Download the test app Firebase configuration. See docs/model-testing.md.")
        }
        FirebaseApp.configure(options: options)
        #else
        FirebaseApp.configure()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
            .preferredColorScheme(.dark)
        }
    }
}
