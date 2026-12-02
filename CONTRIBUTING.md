# PictureVault — Contribution Guidelines

## 1. Purpose

This document defines how the four contributors collaborate on PictureVault.

Our goal is to maintain a clean, understandable and consistently buildable codebase while allowing everyone to develop their assigned features independently.

We use a lightweight collaborative workflow. Formal Scrum ceremonies, story points and rigid branch naming conventions are not required.

## 2. Team Responsibilities

| Contributor | GitHub username | Primary ownership |
|---|---|---|
| Shaurya | shauryass1 | Architecture, integration and Gallery |
| Amit | amitsah121 | Import and image storage |
| Ngoc | ngocnguyen2408 | Metadata, Tags and Search |
| Furuichym | furuichym | AI, OCR and image processing |

Each contributor is responsible for testing and documenting their own changes.

Shared architecture and data-model changes must be discussed before implementation.

## 3. Main Branch Policy

The `main` branch represents the latest integrated version of PictureVault.

Rules:

- Keep main buildable.
- Avoid committing unfinished feature work directly to main.
- Use feature branches for development.
- Integrate completed changes regularly.
- Do not merge changes that introduce known build failures.

## 4. Branch Workflow

Create a branch from the latest main:

```bash
git checkout main
git pull origin main
git checkout -b descriptive-branch-name
```

Branch names should describe the work.

Examples:

- `gallery-screen`
- `image-import`
- `tag-management`
- `ocr-integration`

There is no mandatory naming convention beyond clarity.

## 5. Commit Guidelines

Make commits focused on a logical unit of work.

Examples:

```text
Add image import interface
Implement local thumbnail storage
Add tag creation functionality
Integrate OCR service
Fix gallery image loading
```

Avoid vague commit messages such as:

```text
changes
update
final
fix stuff
```

Do not include unrelated changes in the same commit.

## 6. Pull Request Workflow

When a feature or meaningful change is ready:

1. Build the application locally.
2. Review the changed files.
3. Commit and push your branch.
4. Open a pull request against main.
5. Explain what changed and how it was tested.
6. Request review from the relevant teammate.
7. Address review feedback.
8. Merge after approval and successful build validation.

For small changes, the review should remain lightweight.

## 7. Build Requirements

Before submitting a pull request:

- Ensure the correct Xcode project and scheme are selected.
- Build the PictureVault app target.
- Resolve compiler errors introduced by your changes.
- Verify that existing application functionality has not been unnecessarily broken.

The standard local build command is:

```bash
xcodebuild -project PictureVault/PictureVault.xcodeproj -scheme PictureVault -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

If the shared scheme is not available to command-line builds yet, use Xcode's Product → Build command.

## 8. Shared Code and Interfaces

The following components are shared across multiple contributors:

- ArchivedImage
- Tag
- PersistenceController
- ImageStorageService
- ImageRepository
- AppDependencies

Coordinate changes to these components with the relevant owners.

Do not independently create duplicate models, repositories or storage services.

When a shared interface changes, communicate:
- What changed.
- Why it changed.
- Which features are affected.
- Whether other contributors need to update their implementations.

## 9. Coding Guidelines

- Use Swift and SwiftUI.
- Follow the agreed feature-based MVVM architecture.
- Keep views focused on presentation.
- Put presentation logic in ViewModels.
- Use repositories for data access.
- Use services for specialised functionality.
- Prefer clear names and small, focused types.
- Avoid unnecessary abstractions.
- Avoid adding third-party dependencies without team agreement.
- Follow existing project conventions instead of introducing conflicting styles.

## 10. Xcode Project Guidelines

- Open the existing `PictureVault.xcodeproj`.
- Do not create another Xcode project inside the repository.
- Ensure new Swift files belong to the correct app or test target.
- Do not add `.gitkeep` files inside the app source directory.
- Avoid accidentally adding documentation or other non-code files to Copy Bundle Resources.
- Coordinate changes to build settings, signing, capabilities and deployment targets.

## 11. Security and Repository Hygiene

Never commit:
- API keys.
- Passwords.
- Private credentials.
- Personal photo collections.
- Temporary exports.
- Local build products.
- Machine-specific Xcode user data.

Check `.gitignore` before adding new generated or local files.

## 12. Handling Conflicts

If multiple contributors need to change the same shared file:

1. Communicate before editing.
2. Agree on the interface or intended change.
3. Avoid maintaining competing implementations.
4. Integrate and test the combined result.

Do not resolve complex merge conflicts by blindly accepting one side.

## 13. Communication

Keep communication practical and focused.

Share:
- Features currently being developed.
- Shared interfaces being changed.
- Build failures.
- Blockers.
- Completed work ready for integration.

No formal daily stand-ups or story-point estimation are required.

## 14. Definition of Done

A change is considered ready for integration when:

- Its intended functionality is implemented.
- It follows the agreed architecture.
- It builds successfully.
- Relevant tests have been added or updated where appropriate.
- It does not introduce known regressions.
- Its changes are documented when necessary.
- Its pull request clearly describes the work.

---

**Contribution policy:** Keep changes focused, communicate shared changes and keep main buildable.
