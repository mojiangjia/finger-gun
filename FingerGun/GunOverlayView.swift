import UIKit

/// Transparent overlay that draws a gun silhouette over the detected hand
/// and animates a muzzle flash.
final class GunOverlayView: UIView {

    // MARK: - State

    private var info: GunOverlayInfo?
    private var displayOpacity: CGFloat = 0
    private var muzzleFlashAlpha: CGFloat = 0
    private var muzzleFlashTimer: Timer?
    private var detectionFrames = 0          // consecutive frames where gesture is active
    private var isShooting = false

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { super.init(coder: coder) }

    // MARK: - Public API

    func updateGun(_ info: GunOverlayInfo?, isFingerGun: Bool) {
        self.info = info

        if isFingerGun {
            detectionFrames += 1
            let newOpacity = min(1.0, displayOpacity + 0.15)
            displayOpacity = newOpacity
        } else {
            detectionFrames = 0
            displayOpacity = max(0, displayOpacity - 0.12)
        }

        setNeedsDisplay()
    }

    /// Call when user "fires" (e.g. closes then opens fist quickly, or tap).
    func triggerMuzzleFlash() {
        isShooting = true
        muzzleFlashAlpha = 1.0
        muzzleFlashTimer?.invalidate()
        muzzleFlashTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            self.muzzleFlashAlpha -= 0.25
            if self.muzzleFlashAlpha <= 0 {
                self.muzzleFlashAlpha = 0
                self.isShooting = false
                t.invalidate()
            }
            self.setNeedsDisplay()
        }
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard displayOpacity > 0.02, let info, let ctx = UIGraphicsGetCurrentContext() else { return }

        ctx.saveGState()
        ctx.setAlpha(displayOpacity)

        // Move origin to anchor point (wrist), rotate to finger angle
        ctx.translateBy(x: info.position.x, y: info.position.y)
        ctx.rotate(by: info.angle)
        ctx.scaleBy(x: info.scale, y: info.scale)

        drawGunBody(in: ctx)

        ctx.restoreGState()

        // Muzzle flash (drawn in view space, not transformed)
        if muzzleFlashAlpha > 0 {
            drawMuzzleFlash(at: info.muzzlePosition, alpha: muzzleFlashAlpha, in: ctx)
        }
    }

    // MARK: - Gun Drawing
    //
    // Local coordinate system:
    //   • Origin  = wrist / grip junction
    //   • +x      = barrel direction (right)
    //   • +y      = downward (toward grip)
    //   • Drawing is at 1× scale; caller applies scale via CTM

    private func drawGunBody(in ctx: CGContext) {
        // ── Shadow / glow ──────────────────────────────────────────
        ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 6,
                      color: UIColor.black.withAlphaComponent(0.7).cgColor)

        // ── SLIDE (top rectangular mass, contains barrel) ──────────
        let slide = buildSlidePath()
        UIColor(white: 0.30, alpha: 1).setFill()
        slide.fill()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        UIColor.black.setStroke()
        slide.lineWidth = 2
        slide.stroke()

        // Slide serrations (rear grip serrations on back portion of slide)
        drawSerrations(ctx: ctx)

        // Ejection port
        let ejPort = UIBezierPath(roundedRect: CGRect(x: 15, y: -22, width: 50, height: 24), cornerRadius: 3)
        UIColor(white: 0.08, alpha: 1).setFill()
        ejPort.fill()

        // Front sight
        let fSight = UIBezierPath(rect: CGRect(x: 95, y: -28, width: 7, height: 7))
        UIColor(red: 1, green: 0.25, blue: 0, alpha: 1).setFill()
        fSight.fill()

        // Rear sight (two posts)
        UIColor(red: 1, green: 0.25, blue: 0, alpha: 1).setFill()
        UIBezierPath(rect: CGRect(x: -28, y: -28, width: 6, height: 7)).fill()
        UIBezierPath(rect: CGRect(x: -16, y: -28, width: 6, height: 7)).fill()

        // ── GRIP ───────────────────────────────────────────────────
        let grip = buildGripPath()
        UIColor(white: 0.15, alpha: 1).setFill()
        grip.fill()
        UIColor.black.setStroke()
        grip.lineWidth = 2
        grip.stroke()

        // Grip texture (horizontal lines)
        UIColor(white: 0.28, alpha: 1).setStroke()
        for yOff in stride(from: CGFloat(28), through: 82, by: 7) {
            let line = UIBezierPath()
            line.move(to: CGPoint(x: -22, y: yOff))
            line.addLine(to: CGPoint(x: 14, y: yOff + 3))
            line.lineWidth = 1.5
            line.stroke()
        }

        // ── TRIGGER GUARD ──────────────────────────────────────────
        let tg = buildTriggerGuardPath()
        UIColor(white: 0.12, alpha: 1).setFill()
        tg.fill()
        UIColor.black.setStroke()
        tg.lineWidth = 2
        tg.stroke()

        // ── TRIGGER ────────────────────────────────────────────────
        UIColor(white: 0.55, alpha: 1).setFill()
        UIBezierPath(rect: CGRect(x: 26, y: 18, width: 8, height: 22)).fill()

        // ── FRAME / lower receiver connector ──────────────────────
        let frame = UIBezierPath(rect: CGRect(x: -22, y: 10, width: 100, height: 12))
        UIColor(white: 0.22, alpha: 1).setFill()
        frame.fill()
    }

    // MARK: Subpaths

    /// Slide + Barrel outline
    private func buildSlidePath() -> UIBezierPath {
        let p = UIBezierPath()
        // Start at back-top of slide
        p.move(to: CGPoint(x: -30, y: -26))
        // Go to muzzle top
        p.addLine(to: CGPoint(x: 112, y: -26))
        // Muzzle face
        p.addLine(to: CGPoint(x: 112, y: -6))
        // Step in at muzzle bottom (slight muzzle device bump)
        p.addLine(to: CGPoint(x: 115, y: -6))
        p.addLine(to: CGPoint(x: 115, y: 2))
        p.addLine(to: CGPoint(x: 90, y: 2))
        // Slide underside step
        p.addLine(to: CGPoint(x: 90, y: 10))
        p.addLine(to: CGPoint(x: -30, y: 10))
        // Back of slide (hammer area slight curve)
        p.addLine(to: CGPoint(x: -32, y: 5))
        p.addLine(to: CGPoint(x: -32, y: -20))
        p.addLine(to: CGPoint(x: -30, y: -26))
        p.close()
        return p
    }

    /// Grip outline (below frame)
    private func buildGripPath() -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: -22, y: 22))
        p.addLine(to: CGPoint(x: 14, y: 22))
        // Slight taper outward
        p.addLine(to: CGPoint(x: 10, y: 88))
        // Rounded butt
        p.addCurve(
            to: CGPoint(x: -25, y: 88),
            controlPoint1: CGPoint(x: 10, y: 94),
            controlPoint2: CGPoint(x: -25, y: 94)
        )
        p.close()
        return p
    }

    /// Trigger guard (curves from frame around the trigger well)
    private func buildTriggerGuardPath() -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 14, y: 22))
        p.addLine(to: CGPoint(x: 55, y: 22))
        // Front of trigger guard curves down
        p.addCurve(
            to: CGPoint(x: 14, y: 50),
            controlPoint1: CGPoint(x: 62, y: 22),
            controlPoint2: CGPoint(x: 62, y: 50)
        )
        p.close()
        return p
    }

    /// Slide serrations (vertical lines on rear of slide)
    private func drawSerrations(ctx: CGContext) {
        UIColor(white: 0.15, alpha: 0.9).setStroke()
        for x in stride(from: CGFloat(-5), through: -28, by: -5) {
            let line = UIBezierPath()
            line.move(to: CGPoint(x: x, y: -24))
            line.addLine(to: CGPoint(x: x, y: 8))
            line.lineWidth = 2
            line.stroke()
        }
    }

    // MARK: - Muzzle Flash

    private func drawMuzzleFlash(at point: CGPoint, alpha: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setAlpha(alpha)

        // Outer soft glow
        let glowRadius: CGFloat = 55
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [
                UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 0.9).cgColor,
                UIColor(red: 1, green: 0.4, blue: 0, alpha: 0.4).cgColor,
                UIColor.clear.cgColor
            ] as CFArray,
            locations: [0, 0.5, 1.0]
        ) {
            ctx.drawRadialGradient(
                gradient,
                startCenter: point, startRadius: 0,
                endCenter: point, endRadius: glowRadius,
                options: []
            )
        }

        // Bright core
        let corePath = UIBezierPath(ovalIn: CGRect(
            x: point.x - 12, y: point.y - 12, width: 24, height: 24))
        UIColor(red: 1, green: 1, blue: 0.9, alpha: 1).setFill()
        corePath.fill()

        // Spark lines
        let sparkColors: [UIColor] = [
            UIColor(red: 1, green: 0.9, blue: 0.2, alpha: 1),
            UIColor(red: 1, green: 0.5, blue: 0, alpha: 1)
        ]
        let angles: [CGFloat] = [-0.3, 0, 0.3, .pi/4, -.pi/4]
        for (i, sparkAngle) in angles.enumerated() {
            let sparkLen: CGFloat = CGFloat.random(in: 20...45)
            let line = UIBezierPath()
            line.move(to: point)
            line.addLine(to: CGPoint(
                x: point.x + cos(sparkAngle) * sparkLen,
                y: point.y + sin(sparkAngle) * sparkLen
            ))
            sparkColors[i % sparkColors.count].setStroke()
            line.lineWidth = CGFloat.random(in: 1.5...3)
            line.stroke()
        }

        ctx.restoreGState()
    }
}
