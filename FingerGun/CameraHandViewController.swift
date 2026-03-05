import UIKit
import AVFoundation
import Vision

final class CameraHandViewController: UIViewController {

    // MARK: - Properties

    private var captureSession: AVCaptureSession!
    private var previewLayer: AVCaptureVideoPreviewLayer!
    private var videoOutput: AVCaptureVideoDataOutput!
    private let sessionQueue = DispatchQueue(label: "com.fingergun.session")
    private let visionQueue  = DispatchQueue(label: "com.fingergun.vision")

    private var overlayView: GunOverlayView!
    private var statusLabel: UILabel!

    private let handPoseRequest: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 1
        return r
    }()

    // Gesture state for "shoot on pinch" detection
    private var wasFingerGun = false
    private var lastMiddleTipY: CGFloat = 0   // track middle-finger motion for "pull trigger" detection

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        checkCameraPermission()
        setupOverlay()
        setupStatusLabel()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        overlayView?.frame  = view.bounds
    }

    // MARK: - Camera Permission

    private func checkCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted { DispatchQueue.main.async { self?.setupCamera() } }
            }
        default:
            showPermissionDeniedUI()
        }
    }

    private func showPermissionDeniedUI() {
        DispatchQueue.main.async {
            let label = UILabel()
            label.text = "Camera access denied.\nPlease enable it in Settings."
            label.textColor = .white
            label.textAlignment = .center
            label.numberOfLines = 0
            label.translatesAutoresizingMaskIntoConstraints = false
            self.view.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: self.view.centerYAnchor),
                label.leadingAnchor.constraint(greaterThanOrEqualTo: self.view.leadingAnchor, constant: 20)
            ])
        }
    }

    // MARK: - Camera Setup

    private func setupCamera() {
        captureSession = AVCaptureSession()
        captureSession.sessionPreset = .hd1280x720

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let input  = try? AVCaptureDeviceInput(device: device),
            captureSession.canAddInput(input)
        else { return }

        captureSession.addInput(input)

        videoOutput = AVCaptureVideoDataOutput()
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: visionQueue)

        guard captureSession.canAddOutput(videoOutput) else { return }
        captureSession.addOutput(videoOutput)

        // Set portrait orientation on the output connection
        if let conn = videoOutput.connection(with: .video) {
            conn.videoOrientation = .portrait
        }

        // Add preview layer on main thread
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.previewLayer = AVCaptureVideoPreviewLayer(session: self.captureSession)
            self.previewLayer.videoGravity = .resizeAspectFill
            self.previewLayer.frame = self.view.bounds
            self.view.layer.insertSublayer(self.previewLayer, at: 0)

            // Ensure overlay stays on top
            if let overlay = self.overlayView {
                self.view.bringSubviewToFront(overlay)
            }
            if let lbl = self.statusLabel {
                self.view.bringSubviewToFront(lbl)
            }
        }

        sessionQueue.async { [weak self] in
            self?.captureSession.startRunning()
        }
    }

    // MARK: - Overlay & Status UI

    private func setupOverlay() {
        overlayView = GunOverlayView(frame: view.bounds)
        view.addSubview(overlayView)
    }

    private func setupStatusLabel() {
        statusLabel = UILabel()
        statusLabel.text = ""
        statusLabel.textColor = UIColor(red: 0.2, green: 1, blue: 0.4, alpha: 1)
        statusLabel.font = .systemFont(ofSize: 18, weight: .bold)
        statusLabel.textAlignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16)
        ])
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraHandViewController: AVCaptureVideoDataOutputSampleBufferDelegate {

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // Vision processes portrait-oriented buffer from front camera.
        // Orientation .up assumes the buffer is already portrait (which it is after
        // setting videoOrientation = .portrait on the connection).
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: .up,
                                            options: [:])
        do {
            try handler.perform([handPoseRequest])
        } catch {
            return
        }

        guard let observation = handPoseRequest.results?.first else {
            DispatchQueue.main.async { [weak self] in
                self?.overlayView.updateGun(nil, isFingerGun: false)
                self?.statusLabel.text = ""
            }
            return
        }

        let classifier   = HandGestureClassifier(observation: observation)
        let isFingerGun  = classifier.isFingerGun()
        let info         = isFingerGun ? classifier.gunOverlayInfo(in: view.bounds) : nil

        // "Shoot" detection: rapid transition out of finger-gun (trigger pull simulation)
        // We detect the middle finger flicking up while in finger-gun mode.
        var shouldShoot = false
        if isFingerGun {
            if let midTip = try? observation.recognizedPoint(.middleTip) {
                let currentY = midTip.location.y
                if wasFingerGun && abs(currentY - lastMiddleTipY) > 0.04 {
                    shouldShoot = true
                }
                lastMiddleTipY = currentY
            }
        }

        wasFingerGun = isFingerGun

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.overlayView.updateGun(info, isFingerGun: isFingerGun)

            if shouldShoot {
                self.overlayView.triggerMuzzleFlash()
                self.statusLabel.text = "BANG!"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self.statusLabel.text = isFingerGun ? "LOCKED AND LOADED" : ""
                }
            } else {
                self.statusLabel.text = isFingerGun ? "LOCKED AND LOADED" : ""
            }
        }
    }
}
