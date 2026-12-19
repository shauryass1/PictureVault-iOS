
import Foundation
import AVFoundation
import UIKit

enum CameraCaptureError: LocalizedError {
    case cameraUnavailable
    case configurationFailed
    case captureFailed
    case invalidImage
    case temporaryFileFailed
    case alreadyCapturing

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable:
            return "No camera is available on this device."
        case .configurationFailed:
            return "Unable to configure the camera."
        case .captureFailed:
            return "Unable to capture the photo."
        case .invalidImage:
            return "The captured image is invalid."
        case .temporaryFileFailed:
            return "Unable to save the captured photo."
        case .alreadyCapturing:
            return "A photo is already being captured."
        }
    }
}

// Capture session state is confined to sessionQueue.
nonisolated final class CameraCaptureService: NSObject, @unchecked Sendable {

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(
        label: "com.picturevault.camera.session"
    )

    private let photoOutput = AVCapturePhotoOutput()

    private var isConfigured = false

    private var captureContinuation:
        CheckedContinuation<URL, Error>?

    private var isCapturing = false



    func configure() async throws {

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in

            sessionQueue.async {

                guard !self.isConfigured else {
                    continuation.resume()
                    return
                }

                guard let camera = AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .back
                ) else {
                    continuation.resume(
                        throwing: CameraCaptureError.cameraUnavailable
                    )
                    return
                }

                do {
                    self.session.beginConfiguration()
                    self.session.sessionPreset = .photo

                    let input = try AVCaptureDeviceInput(
                        device: camera
                    )

                    guard self.session.canAddInput(input) else {
                        throw CameraCaptureError.configurationFailed
                    }

                    self.session.addInput(input)

                    guard self.session.canAddOutput(
                        self.photoOutput
                    ) else {
                        throw CameraCaptureError.configurationFailed
                    }

                    self.session.addOutput(self.photoOutput)

                    self.session.commitConfiguration()

                    self.isConfigured = true

                    continuation.resume()

                } catch {
                    self.session.commitConfiguration()
                    continuation.resume(throwing: error)
                }
            }
        }
    }



    func startSession() async throws {

        try await configure()

        await withCheckedContinuation {
            (continuation: CheckedContinuation<Void, Never>) in

            sessionQueue.async {

                if !self.session.isRunning {
                    self.session.startRunning()
                }

                continuation.resume()
            }
        }
    }



    func stopSession() {

        sessionQueue.async {

            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }



    func capturePhoto() async throws -> URL {

        return try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<URL, Error>) in

            sessionQueue.async {

                guard self.isConfigured,
                      self.session.isRunning else {
                    continuation.resume(
                        throwing: CameraCaptureError.cameraUnavailable
                    )
                    return
                }

                guard !self.isCapturing else {
                    continuation.resume(
                        throwing: CameraCaptureError.alreadyCapturing
                    )
                    return
                }

                self.isCapturing = true
                self.captureContinuation = continuation

                let settings = AVCapturePhotoSettings()

                self.photoOutput.capturePhoto(
                    with: settings,
                    delegate: self
                )
            }
        }
    }

    func removeTemporaryCapture(at url: URL) async throws {
        let temporaryDirectory = FileManager.default.temporaryDirectory
            .standardizedFileURL
        let captureURL = url.standardizedFileURL
        guard captureURL.isFileURL,
              captureURL.deletingLastPathComponent() == temporaryDirectory else {
            throw CameraCaptureError.temporaryFileFailed
        }

        try await Task.detached(priority: .utility) {
            guard FileManager.default.fileExists(atPath: captureURL.path) else {
                return
            }
            try FileManager.default.removeItem(at: captureURL)
        }
        .value
    }
}



extension CameraCaptureService: AVCapturePhotoCaptureDelegate {

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let imageData = photo.fileDataRepresentation()
        let captureFailed = error != nil

        sessionQueue.async {

            defer {
                self.isCapturing = false
            }

            guard let continuation = self.captureContinuation else {
                return
            }

            self.captureContinuation = nil

            if captureFailed {
                continuation.resume(throwing: CameraCaptureError.captureFailed)
                return
            }

            guard let imageData,
                  let image = UIImage(data: imageData),
                  image.cgImage != nil else {

                continuation.resume(
                    throwing: CameraCaptureError.invalidImage
                )
                return
            }

            let filename = UUID().uuidString + ".jpg"

            let temporaryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(filename)

            do {

                try imageData.write(
                    to: temporaryURL,
                    options: .atomic
                )

                continuation.resume(returning: temporaryURL)

            } catch {

                continuation.resume(
                    throwing: CameraCaptureError.temporaryFileFailed
                )
            }
        }
    }
}
