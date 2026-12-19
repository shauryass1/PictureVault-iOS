# PictureVault

**A native iOS application for organising, managing and intelligently discovering your personal image collection.**

PictureVault is a collaborative software project developed using Swift and SwiftUI. It provides a centralised image library with local storage, metadata management, custom tags, search and planned AI-powered image discovery.

## Project Status

**Development stage:** Local vault MVP integration

The Milestone 1 persistence and storage foundation is integrated. Milestone 2
adds the Photos import, local Gallery, Image Detail, and camera capture flows;
see the QA checklist for simulator and physical-device verification status.

## Planned Features

- **Image Import:** Import images using the native iOS photo picker.
- **Gallery:** Browse imported images in a visual grid.
- **Image Details:** View image information, metadata and notes.
- **Local Storage:** Store original images and generated thumbnails.
- **Tags:** Organise images using custom tags.
- **Search:** Find images using filenames, notes, tags and extracted information.
- **OCR:** Extract text from images using Apple Vision.
- **AI Analysis:** Introduce intelligent image analysis through a dedicated service layer.
- **Google Drive:** Explore cloud backup and integration.
- **Additional Capabilities:** Background processing, notifications and location-related functionality.

Search, tags management, OCR, AI, and cloud features remain planned unless
explicitly documented as implemented.

## First MVP

The first functional version will focus on a reliable local image-management workflow:

1. Import an image.
2. Store the original image locally.
3. Generate a thumbnail.
4. Save image metadata.
5. Display the image in the Gallery.
6. Open the image in Image Detail.

**Core workflow: Import → Store → Save Metadata → Display → View**

AI, OCR and cloud integration are planned for later milestones and are not required for the initial MVP.

## Technology Stack

| Area | Technology |
|---|---|
| Language | Swift |
| UI | SwiftUI |
| Architecture | Feature-based MVVM |
| Metadata persistence | SwiftData |
| Image storage | FileManager |
| Photo import | PhotosUI |
| OCR | Apple Vision |
| Cloud integration | Google Drive |
| Background processing | BackgroundTasks |
| Notifications | UserNotifications |
| Location | CoreLocation |
| Testing | Swift Testing and XCTest |

## Architecture

PictureVault follows a feature-based MVVM architecture.

```text
PictureVault/
├── App/
├── Core/
│   ├── Models/
│   ├── Persistence/
│   ├── Storage/
│   ├── Repositories/
│   └── Utilities/
├── Features/
│   ├── Gallery/
│   ├── Import/
│   ├── ImageDetail/
│   ├── Tags/
│   ├── Search/
│   ├── Settings/
│   └── Activity/
├── Services/
│   ├── AI/
│   ├── OCR/
│   ├── GoogleDrive/
│   ├── Background/
│   ├── Notifications/
│   └── Location/
├── Shared/
│   ├── Components/
│   ├── Extensions/
│   └── Helpers/
└── Resources/
```

For the complete architecture, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Getting Started

### Prerequisites

- macOS with a compatible Xcode installation.
- Git.
- An iOS Simulator runtime.
- Access to this GitHub repository.

### Clone the repository

```bash
git clone https://github.com/shauryass1/PictureVault-iOS.git
cd PictureVault-iOS
```

### Open the Xcode project

```bash
open PictureVault/PictureVault.xcodeproj
```

Select the PictureVault scheme and an iOS Simulator.

Press:

- `Command + B` to build.
- `Command + R` to run.

For complete instructions, see [docs/SETUP.md](docs/SETUP.md).

## Development Roadmap

| Milestone | Focus |
|---|---|
| 0 | Repository readiness |
| 1 | Core foundation |
| 2 | Functional MVP |
| 3 | Tags, organisation and search |
| 4 | AI and OCR |
| 5 | Extended capabilities |
| 6 | Testing and release preparation |

## Team

PictureVault is developed collaboratively by four contributors.

| Contributor | GitHub | Responsibility |
|---|---|---|
| Shaurya | [@shauryass1](https://github.com/shauryass1) | Architecture, integration and Gallery |
| Amit | [@amitsah121](https://github.com/amitsah121) | Import and image storage |
| Ngoc | [@ngocnguyen2408](https://github.com/ngocnguyen2408) | Metadata, Tags and Search |
| Furuichym | [@furuichym](https://github.com/furuichym) | AI, OCR and image processing |

## Collaboration

We follow a lightweight development workflow:

- Keep the main branch buildable.
- Develop features independently using branches.
- Integrate changes frequently.
- Review changes before merging.
- Coordinate shared model and interface changes.
- Avoid unnecessary architectural changes.

See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Project Overview](docs/PROJECT_OVERVIEW.md)
- [Development Setup](docs/SETUP.md)
- [Milestone 2 manual QA](docs/MILESTONE_2_QA.md)
- [Core contracts](docs/CORE_CONTRACTS.md)
- [Contribution Guidelines](CONTRIBUTING.md)

## Project Objective

Build a reliable, maintainable and intelligent native iOS image-management application through collaborative and incremental software development.
