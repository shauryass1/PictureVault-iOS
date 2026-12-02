# PictureVault — Architecture

## 1. Overview

PictureVault is a native iOS application for importing, storing, organising, searching and managing images.

The application is developed using Swift and SwiftUI, following a feature-based Model-View-ViewModel (MVVM) architecture.

The architecture separates presentation, business logic, persistence, file storage and specialised services to support parallel development by four contributors.

## 2. Technology Stack

| Area | Technology |
|---|---|
| Platform | Native iOS |
| Language | Swift |
| UI framework | SwiftUI |
| Architecture | Feature-based MVVM |
| Metadata persistence | SwiftData |
| Image file storage | FileManager |
| Photo importing | PhotosUI |
| OCR | Apple Vision |
| AI capabilities | Dedicated AI service layer |
| Cloud integration | Google Drive |
| Background processing | BackgroundTasks |
| Notifications | UserNotifications |
| Location | CoreLocation |
| Unit testing | Swift Testing |
| UI testing | XCTest |

Third-party dependencies should only be introduced when there is a clear technical requirement and the team agrees to them.

## 3. Architectural Principles

### 3.1 Feature-based organisation

Application code is organised around product features rather than placing all views or ViewModels in global folders.

Each feature owns its presentation layer and related ViewModels.

### 3.2 MVVM

The application follows these responsibilities:

- **Model:** Represents application data and domain concepts.
- **View:** Displays information and captures user interactions using SwiftUI.
- **ViewModel:** Coordinates presentation logic and communicates with repositories or services.

Views should not directly implement database or file-storage operations.

### 3.3 Separation of responsibilities

- SwiftData stores structured metadata.
- FileManager stores original image files and generated thumbnails.
- Repositories coordinate data access.
- Services handle specialised functionality and integrations.
- AppDependencies provides shared application dependencies.

### 3.4 Incremental integration

The application should remain buildable throughout development.

Features should be integrated in small increments rather than combining large, disconnected implementations at the end.

## 4. Project Directory Structure

```text
PictureVault/
├── App/
│   ├── PictureVaultApp.swift
│   ├── ContentView.swift
│   └── AppDependencies.swift
│
├── Core/
│   ├── Models/
│   ├── Persistence/
│   ├── Storage/
│   ├── Repositories/
│   └── Utilities/
│
├── Features/
│   ├── Gallery/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── Import/
│   │   ├── Views/
│   │   ├── ViewModels/
│   │   └── Services/
│   ├── ImageDetail/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── Tags/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── Search/
│   │   ├── Views/
│   │   └── ViewModels/
│   ├── Settings/
│   │   └── Views/
│   └── Activity/
│       └── Views/
│
├── Services/
│   ├── AI/
│   ├── OCR/
│   ├── GoogleDrive/
│   ├── Background/
│   ├── Notifications/
│   └── Location/
│
├── Shared/
│   ├── Components/
│   ├── Extensions/
│   └── Helpers/
│
└── Resources/
```

## 5. Component Responsibilities

### App

Contains the application entry point, root view and dependency composition.

### Core/Models

Contains shared data models, including image metadata and tags.

### Core/Persistence

Contains SwiftData configuration and persistence-related components.

### Core/Storage

Responsible for managing original image files and thumbnails on the device.

### Core/Repositories

Provides the data-access layer between application features and persistence or storage implementations.

### Core/Utilities

Contains reusable core utilities.

### Features

Contains the user-facing functionality.

- **Gallery:** Displays imported images.
- **Import:** Handles photo selection and importing.
- **ImageDetail:** Displays an individual image and its information.
- **Tags:** Manages user-defined tags.
- **Search:** Provides image searching, filtering and sorting.
- **Settings:** Contains application settings.
- **Activity:** Displays relevant application activity.

### Services

Contains specialised integrations:

- AI image analysis.
- Optical character recognition.
- Google Drive.
- Background processing.
- Notifications.
- Location-related functionality.

### Shared

Contains reusable UI components, extensions and helpers that are not specific to one feature.

## 6. Data Flow

The intended image-management flow is:

1. The user selects an image through the Import feature.
2. PhotosUI provides access to the selected image.
3. The import service validates and processes the image.
4. ImageStorageService stores the original image and thumbnail.
5. ImageRepository coordinates the storage and metadata operations.
6. SwiftData stores the image metadata.
7. Gallery retrieves image information through the repository.
8. The user can open ImageDetail, assign tags or search for the image.

The repository layer should coordinate metadata and file operations so that features do not need to understand their implementation details.

## 7. Initial Data Models

The initial shared models are:

### ArchivedImage

Represents an imported image.

Planned information includes:
- Unique identifier.
- Stored filename.
- Import date.
- Original file size.
- Image dimensions.
- User notes.
- Associated tags.

### Tag

Represents a user-defined image tag.

Planned information includes:
- Unique identifier.
- Tag name.
- Display colour.
- Creation date.
- Associated images.

These models will evolve as requirements are implemented. Changes to shared models should be communicated to the team before integration.

## 8. Dependency Management

AppDependencies is the central dependency container.

It will provide shared instances of application-level components, including:
- PersistenceController.
- ImageStorageService.
- ImageRepository.
- Other shared services as they are introduced.

Features should receive dependencies through the agreed application dependency mechanism rather than independently creating duplicate instances.

## 9. Testing Strategy

Testing will be introduced incrementally.

- Unit tests for ViewModels and business logic.
- Repository tests for data-access behaviour.
- Persistence tests for SwiftData operations.
- Storage tests for image and thumbnail handling.
- UI tests for important user workflows.

The first priority is testing the image import, storage and retrieval workflow.

## 10. Architecture Change Policy

This architecture is the agreed project baseline.

Changes to the following require an explicit team decision:

- Overall architecture.
- Technology stack.
- Core data model design.
- Shared repository interfaces.
- Dependency management approach.
- Main directory organisation.

Implementation details can evolve within the established architecture.

Any proposed architectural change must explain:
1. The existing limitation.
2. Why the current approach is insufficient.
3. The proposed alternative.
4. The impact on existing code and all four contributors.

No architectural replacement should be made silently.

---

**Architecture status:** Agreed baseline for PictureVault development.
