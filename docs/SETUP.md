# PictureVault — Development Setup Guide

## 1. Prerequisites

Every team member should have:

- A Mac capable of running the installed Xcode version.
- Xcode with iOS development support.
- Git installed.
- Access to the PictureVault GitHub repository.
- An iOS Simulator runtime compatible with the project's deployment target.

The project uses Swift, SwiftUI and SwiftData. SwiftData requires iOS 17 or later.

All contributors should use the same Xcode version wherever possible to reduce compatibility issues.

Camera capture requires a physical iPhone for end-to-end verification; the
Photos import and local vault workflows can be exercised in the Simulator.
Location is optional and is requested only when enabled for a new camera capture.

## 2. Repository

GitHub repository:

https://github.com/shauryass1/PictureVault-iOS

The repository is private or access-controlled, so contributors must be invited before cloning.

## 3. Clone the Repository

Open Terminal and navigate to the directory where you want to store the project.

For example:

```bash
cd ~/Documents
```

Clone the repository:

```bash
git clone https://github.com/shauryass1/PictureVault-iOS.git
```

Navigate into the repository:

```bash
cd PictureVault-iOS
```

## 4. Open the Xcode Project

The Xcode project is located at:

```text
PictureVault/PictureVault.xcodeproj
```

Open it from the repository root:

```bash
open PictureVault/PictureVault.xcodeproj
```

Wait for Xcode to finish loading the project and resolving any required project configuration.

## 5. Build the Application

1. Select the PictureVault scheme in Xcode.
2. Select an available iOS Simulator.
3. Press Command + B.
4. Wait for the build to complete.

A successful build should show:

**Build Succeeded**

## 6. Run the Application

1. Select an available iOS Simulator.
2. Press Command + R.
3. Wait for the simulator to launch.
4. Verify that PictureVault opens.

Use the Photo tab to select accessible Photos through the system picker. The
Camera capture option is unavailable on Simulator hardware; Photos import
remains available as an alternative.

The current local-vault MVP supports Photos import, a repository-backed Gallery,
Image Detail, local-only deletion, and camera capture. Review
`docs/MILESTONE_2_QA.md` for automated and manual acceptance steps; camera
capture must be verified on a physical iPhone.

## 7. Keep Your Local Repository Updated

Before starting new work, navigate to the repository root and run:

```bash
git checkout main
git pull origin main
```

This ensures that your local main branch contains the latest integrated changes.

## 8. Working on Changes

Use a separate branch for feature development.

Create a branch:

```bash
git checkout -b feature-name
```

Make your changes and check that the project builds.

Review your changes:

```bash
git status
```

Stage and commit:

```bash
git add .
git commit -m "Describe your changes"
```

Push your branch:

```bash
git push -u origin feature-name
```

Replace `feature-name` with a descriptive name for your work.

Open a pull request on GitHub so the changes can be reviewed and integrated into main.

## 9. Integration Guidelines

- Do not commit directly to main for ordinary feature development.
- Pull the latest main before beginning new work.
- Build the application before submitting changes.
- Avoid modifying shared models or repository interfaces without coordinating with the relevant contributors.
- Keep commits focused and understandable.
- Do not commit credentials, private keys, API tokens or personal data.
- Do not commit generated build products or local Xcode user-specific settings.

## 10. Troubleshooting

### Xcode cannot find the project

Ensure you opened:

```text
PictureVault/PictureVault.xcodeproj
```

Do not open the repository root as an Xcode project.

### Build fails after pulling changes

1. Check that the correct Xcode version is installed.
2. Confirm the selected scheme is PictureVault.
3. Read the first meaningful compiler error in Xcode's Issue Navigator.
4. Check whether the failure is related to a recent integrated change.
5. Coordinate with the contributor responsible for that component.

Do not independently rewrite shared architecture or delete project configuration to work around an unexplained error.

### GitHub authentication fails

Confirm that:
- Your GitHub account has been invited to the repository.
- You have accepted the invitation.
- Your Git credentials are configured correctly.

### Simulator is unavailable

Open Xcode → Settings → Platforms and check whether an appropriate iOS Simulator runtime is installed.

## 11. Development Environment Consistency

All contributors should communicate changes involving:

- Xcode versions.
- iOS deployment target.
- Swift language settings.
- Build configurations.
- Required packages.
- Project-level capabilities and permissions.

The team should agree before changing shared project configuration.

---

**Setup guide status:** Initial development setup.

**Expected outcome:** Every team member can independently clone, open, build and run PictureVault.
