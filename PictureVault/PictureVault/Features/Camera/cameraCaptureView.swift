
import SwiftUI
import AVFoundation
import CoreLocation

@MainActor
struct CameraCaptureView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var permissionManager =
        CameraPermissionManager()

    @StateObject private var locationManager =
        CameraLocationManager()

    @State private var cameraService = CameraCaptureService()

    @State private var hasCameraAccess = false
    @State private var isCameraUnavailable = false
    @State private var isCapturing = false
    @State private var isLocationEnabled = false

    @State private var showPermissionAlert = false
    @State private var showLocationAlert = false
    @State private var showCaptureError = false

    @State private var alertMessage = ""
    @State private var importedMessage = ""

    private let repository: VaultImporting
    private let onImportCompleted: () -> Void

    init(
        repository: VaultImporting,
        onImportCompleted: @escaping () -> Void = {}
    ) {
        self.repository = repository
        self.onImportCompleted = onImportCompleted
    }

    var body: some View {

        VStack(spacing: 20) {

            if hasCameraAccess && !isCameraUnavailable {

                cameraInterface

            } else {

                cameraUnavailableInterface
            }
        }
        .padding()
        .navigationTitle("Capture Photo")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await requestCameraAccess()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, permissionManager.isDenied else { return }
            Task {
                await requestCameraAccess()
            }
        }
        .onDisappear {
            cameraService.stopSession()
            locationManager.cancelPendingLocationRequest()
        }
        .alert("Camera Permission", isPresented: $showPermissionAlert) {

            Button("Settings") {
                permissionManager.openSettings()
            }

            Button("Cancel", role: .cancel) {
                dismiss()
            }

        } message: {
            Text(alertMessage)
        }
        .alert("Location Unavailable", isPresented: $showLocationAlert) {

            Button("Continue Without Location") {
                isLocationEnabled = false
            }

            Button("Cancel", role: .cancel) {
                isLocationEnabled = false
            }

        } message: {
            Text(alertMessage)
        }
        .alert("Capture Error", isPresented: $showCaptureError) {

            Button("OK", role: .cancel) {}

        } message: {
            Text(alertMessage)
        }
    }



    private var cameraInterface: some View {

        VStack(spacing: 20) {

            CameraPreview(session: cameraService.session)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity)
                .frame(height: 420)

            Toggle(
                "Attach current location",
                isOn: $isLocationEnabled
            )
            .disabled(isCapturing)

            Text(
                "Location is optional and is only attached to photos captured now."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if !importedMessage.isEmpty {
                Text(importedMessage)
                    .font(.subheadline)
                    .foregroundStyle(.green)
                    .multilineTextAlignment(.center)
            }

            Button {

                Task {
                    await captureAndImport()
                }

            } label: {

                HStack {
                    if isCapturing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "camera.fill")
                    }

                    Text(
                        isCapturing
                            ? "Processing..."
                            : "Capture Photo"
                    )
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(isCapturing)

        }
    }



    private var cameraUnavailableInterface: some View {

        VStack(spacing: 20) {

            Image(systemName: "camera.fill")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("Camera Unavailable")
                .font(.title2.bold())

            Text(
                permissionManager.isDenied
                    ? "Camera permission is required to capture photos. You can enable it in Settings."
                    : "This device does not have an available camera. You can still import photos from your library."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            if permissionManager.isDenied {

                Button("Open Settings") {
                    permissionManager.openSettings()
                }
                .buttonStyle(.borderedProminent)
            }

            Button("Back to PictureVault") {
                dismiss()
            }
            .buttonStyle(.bordered)

        }
        .padding()
    }



    private func requestCameraAccess() async {

        let result = await permissionManager.requestPermission()

        guard result == .granted else {

            hasCameraAccess = false
            alertMessage =
                "PictureVault needs camera access to capture photos. You can enable camera access in Settings."

            showPermissionAlert = true
            return
        }

        do {

            try await cameraService.startSession()

            hasCameraAccess = true
            isCameraUnavailable = false

        } catch {

            hasCameraAccess = false
            isCameraUnavailable = true
            alertMessage = error.localizedDescription
        }
    }



    private func captureAndImport() async {

        guard !isCapturing else { return }

        isCapturing = true
        importedMessage = ""

        var temporaryURL: URL?

        defer { isCapturing = false }

        do {



            let capturedURL = try await cameraService.capturePhoto()
            temporaryURL = capturedURL
            let capturedAt = Date()



            var photoLocation: PhotoLocation?

            if isLocationEnabled {

                do {

                    photoLocation = try await locationManager
                        .requestCurrentLocation()

                } catch {

                    photoLocation = nil
                    isLocationEnabled = false

                    alertMessage =
                        "The photo was captured, but location was unavailable. It will be imported without location."
                    showLocationAlert = true
                }
            }



            let request = PhotoImportRequest(
                sourceURL: capturedURL,
                sourceIdentifier: nil,
                originalFilename: capturedURL.lastPathComponent,
                sourceType: "camera",
                capturedAt: capturedAt,
                location: photoLocation
            )

            let outcome = try await repository.importPhoto(request)

            switch outcome {

            case .imported:
                importedMessage = "Photo successfully added to PictureVault."
                onImportCompleted()

            case .alreadyPresent:
                importedMessage = "This photo already exists in PictureVault."
                onImportCompleted()
            }

            do {
                try await cameraService.removeTemporaryCapture(at: capturedURL)
                temporaryURL = nil
            } catch {
                alertMessage = "The photo is in PictureVault, but its temporary capture file could not be removed: \(error.localizedDescription)"
                showCaptureError = true
            }
        } catch {
            var message = error.localizedDescription
            if let temporaryURL {
                do {
                    try await cameraService.removeTemporaryCapture(at: temporaryURL)
                } catch {
                    message += " The temporary capture file could not be removed: \(error.localizedDescription)"
                }
            }
            alertMessage = message
            showCaptureError = true
        }
    }
}
