import Vision
import UIKit

// Information needed to render the gun overlay
struct GunOverlayInfo {
    /// Position of the gun anchor (wrist) in view coordinates
    let position: CGPoint
    /// Rotation angle (radians). 0 = barrel pointing right.
    let angle: CGFloat
    /// Scale relative to the reference gun drawing size
    let scale: CGFloat
    /// Muzzle position in view coordinates (for muzzle-flash effects)
    let muzzlePosition: CGPoint
}

struct HandGestureClassifier {
    private let obs: VNHumanHandPoseObservation

    init(observation: VNHumanHandPoseObservation) {
        self.obs = observation
    }

    // MARK: - Public API

    /// Returns true when the hand looks like a finger-gun.
    func isFingerGun() -> Bool {
        guard
            let wrist     = pt(.wrist),
            let idxMCP    = pt(.indexMCP),
            let idxPIP    = pt(.indexPIP),
            let idxTip    = pt(.indexTip),
            let midMCP    = pt(.middleMCP),
            let midPIP    = pt(.middlePIP),
            let midTip    = pt(.middleTip),
            let rngMCP    = pt(.ringMCP),
            let rngTip    = pt(.ringTip),
            let litMCP    = pt(.littleMCP),
            let litTip    = pt(.littleTip),
            let tmbCMC    = pt(.thumbCMC),
            let tmbMCP    = pt(.thumbMP),
            let tmbTip    = pt(.thumbTip)
        else { return false }

        let minConf: Float = 0.4
        guard wrist.confidence > minConf,
              idxTip.confidence > minConf,
              midTip.confidence > minConf else { return false }

        // Reference size: wrist → index MCP
        let refSize = dist(wrist.location, idxMCP.location)
        guard refSize > 0.04 else { return false }

        // --- Index finger: must be EXTENDED ---
        // Check that tip is further from wrist than PIP (finger straightened out)
        let idxTipDist = dist(wrist.location, idxTip.location)
        let idxPIPDist = dist(wrist.location, idxPIP.location)
        let indexExtended = idxTipDist > idxPIPDist * 1.15

        // --- Thumb: must be EXTENDED away from the palm ---
        let thumbSpan = dist(tmbCMC.location, tmbTip.location)
        let tmbMCPSpan = dist(tmbCMC.location, tmbMCP.location)
        let thumbExtended = thumbSpan > tmbMCPSpan * 1.6

        // --- Middle finger: must be CURLED ---
        // Curled: tip is close to the MCP relative to a fully extended length
        let midExtendedLen = dist(wrist.location, midPIP.location) + dist(midPIP.location, midTip.location)
        let midDirectLen   = dist(wrist.location, midTip.location)
        let middleCurled   = midDirectLen < midExtendedLen * 0.70

        // --- Ring and little: must be CURLED ---
        let rngLen  = dist(rngMCP.location, rngTip.location) / refSize
        let litLen  = dist(litMCP.location, litTip.location) / refSize
        let rngCurled = rngLen < 1.1
        let litCurled = litLen < 1.1

        return indexExtended && thumbExtended && middleCurled && rngCurled && litCurled
    }

    /// Computes the GunOverlayInfo (view-space) for the current hand pose.
    func gunOverlayInfo(in viewBounds: CGRect) -> GunOverlayInfo {
        // Fallback positions
        let center = CGPoint(x: viewBounds.midX, y: viewBounds.midY)
        let fallback = GunOverlayInfo(position: center, angle: 0, scale: 1, muzzlePosition: center)

        guard
            let wrist  = pt(.wrist),
            let idxMCP = pt(.indexMCP),
            let idxTip = pt(.indexTip)
        else { return fallback }

        // Convert Vision normalized coords (origin bottom-left) to view coords.
        // We mirror x for the front camera (preview is already mirrored).
        func toView(_ p: CGPoint) -> CGPoint {
            CGPoint(
                x: (1.0 - p.x) * viewBounds.width,
                y: (1.0 - p.y) * viewBounds.height
            )
        }

        let wristV  = toView(wrist.location)
        let mcpV    = toView(idxMCP.location)
        let tipV    = toView(idxTip.location)

        // Angle = direction from index MCP → index tip
        let dx    = tipV.x - mcpV.x
        let dy    = tipV.y - mcpV.y
        let angle = atan2(dy, dx)

        // Scale relative to wrist-MCP distance (reference ≈ 80 pt)
        let handPx = hypot(mcpV.x - wristV.x, mcpV.y - wristV.y)
        let scale  = max(0.6, min(2.5, handPx / 55.0))

        // Gun anchor: wrist in view space
        let anchor = wristV

        // Muzzle position: project from anchor along angle by ~(130 * scale)
        let barrelLen: CGFloat = 130 * scale
        let muzzle = CGPoint(
            x: anchor.x + cos(angle) * barrelLen,
            y: anchor.y + sin(angle) * barrelLen
        )

        return GunOverlayInfo(position: anchor, angle: angle, scale: scale, muzzlePosition: muzzle)
    }

    // MARK: - Helpers

    private func pt(_ joint: VNHumanHandPoseObservation.JointName) -> VNRecognizedPoint? {
        try? obs.recognizedPoint(joint)
    }

    private func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }
}
