import Foundation
import UIKit
import FirebaseFunctions

/// The AI check's verdict on whether a photo is usable for Accurate mode.
struct KneePhotoCheck: Equatable {
    var passed: Bool
    /// One of the `checkKneePhoto` problem codes.
    var problem: String
    /// A short note for the user. Nil when the photo passed or the check gave none.
    var message: String?
}

/// Accurate mode: the phone finds the joints, and (separately) Gemini says whether the photo is
/// usable. The app computes the angle from the three points, so the number always matches the
/// lines drawn on the photo.
final class KneeAnalyzer {
    static let shared = KneeAnalyzer()

    private lazy var functions = Functions.functions(region: "us-central1")

    private init() {}

    /// On-device. Nil when no complete leg (hip, knee and ankle) is found.
    func detectPose(image: UIImage, type: MeasurementType, injuredKnee: KneeSide?) async -> KneePoseEstimate? {
        guard let cgImage = image.uprightCGImage(maxDimension: 2000) else { return nil }
        let bend: KneeBend = type == .flexion ? .flexion : .extension
        let requested: KneeLeg? = injuredKnee.map { $0 == .left ? .left : .right }
        let estimate = await Task.detached(priority: .userInitiated) {
            KneePoseEstimator.estimate(image: cgImage, bend: bend, requested: requested)
        }.value
        #if DEBUG && targetEnvironment(simulator)
        // Vision's body pose request cannot run in the simulator (error 9, "Unable to setup request").
        // UI tests pass the points the same estimator found on a Mac: `-testKeypoints hx,hy,kx,ky,ax,ay`.
        if estimate == nil, let raw = UserDefaults.standard.string(forKey: "testKeypoints") {
            let v = raw.split(separator: ",").compactMap { Double($0) }
            if v.count == 6 {
                return KneePoseEstimate(
                    keypoints: KneeKeypoints(hip: NormalizedPoint(x: v[0], y: v[1]),
                                             knee: NormalizedPoint(x: v[2], y: v[3]),
                                             ankle: NormalizedPoint(x: v[4], y: v[5])),
                    measuredLeg: requested ?? .right, confidence: 0.6,
                    // `-testFacing left|right|unknown`: which side the photo shows (the seated photo shows the right).
                    sideFacingCamera: KneeLeg(rawValue: UserDefaults.standard.string(forKey: "testFacing") ?? "right"),
                    flexion3D: nil)
            }
        }
        #endif
        return estimate
    }

    /// The AI photo check (`checkKneePhoto`) is not deployed yet, so the app neither calls it nor
    /// tells users about it. Whole-body mode then measures entirely on the phone. Turn this on in the
    /// same release that deploys the function.
    static var photoCheckEnabled: Bool {
        #if DEBUG
        // Tests: `-forcePhotoCheck YES` turns the check on, to show that the China mainland store
        // still sends nothing (and that other stores do send it).
        if UserDefaults.standard.bool(forKey: "forcePhotoCheck") { return true }
        #endif
        return false
    }

    /// Returns nil when the check couldn't run (offline, rate limited, not deployed). A check that
    /// can't run must never stop the user from measuring.
    func checkPhoto(image: UIImage, type: MeasurementType) async -> KneePhotoCheck? {
        guard Self.photoCheckEnabled else { return nil }
        // Same gate as the angle request: no AI request from the China mainland App Store.
        guard await AppRegion.aiRequestsAllowed() else {
            #if DEBUG
            DebugEventLog.record("ACL_AI_REQUEST blocked checkKneePhoto (China storefront)")
            #endif
            return nil
        }
        guard let cgImage = image.uprightCGImage(maxDimension: 1280),
              let jpeg = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8) else { return nil }
        do {
            let callable = functions.httpsCallable("checkKneePhoto")
            callable.timeoutInterval = 30
            var requestData: [String: Any] = [
                "imageBase64": jpeg.base64EncodedString(),
                "measurementType": type.rawValue,
            ]
            // So the check's note to the user comes back in the language on screen. Left out in English.
            if let language = AppLanguage.backendCode {
                requestData["language"] = language
            }
            #if DEBUG
            DebugEventLog.record("ACL_AI_REQUEST sent checkKneePhoto")
            #endif
            let response = try await callable.call(requestData)
            return Self.parseCheck(response.data)
        } catch {
            return nil
        }
    }

    static func parseCheck(_ data: Any) -> KneePhotoCheck? {
        guard let dict = data as? [String: Any], let ok = dict["ok"] as? Bool else { return nil }
        return KneePhotoCheck(passed: ok, problem: dict["problem"] as? String ?? "none", message: dict["message"] as? String)
    }
}

extension UIImage {
    /// The pixels the way the photo is displayed (EXIF orientation applied), scaled down so the
    /// longer side is at most `maxDimension`.
    func uprightCGImage(maxDimension: CGFloat) -> CGImage? {
        let longest = max(size.width, size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, maxDimension / longest)
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }.cgImage
    }
}
