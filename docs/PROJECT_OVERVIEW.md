# PictureVault — Project Overview

## 1. Introduction

PictureVault is a native iOS application designed to help users import, store, organise, search and manage their personal image collections.

The application aims to provide a centralised image library with structured metadata, user-defined tags, intelligent image discovery and optional cloud integration.

PictureVault is being developed collaboratively by a team of four using Swift and SwiftUI.

## 2. Project Goals

The primary goals are:

- Provide a simple way to import images from the user's photo library.
- Store original images and thumbnails locally.
- Maintain structured image metadata.
- Allow users to organise images using custom tags.
- Provide search, filtering and sorting capabilities.
- Support image detail views and user notes.
- Introduce OCR and AI-powered image analysis.
- Explore cloud backup and synchronisation through Google Drive.

## 3. Planned Application Features

### 3.1 Image Import

Users should be able to:
- Select images using the native iOS photo picker.
- Import selected images into PictureVault.
- Extract basic image information.
- Store original image files locally.
- Generate and store thumbnails.

### 3.2 Gallery

The Gallery will:
- Display imported images.
- Present images in a grid-based layout.
- Load thumbnails efficiently.
- Support navigation to individual image details.

### 3.3 Image Details

The Image Detail feature will display:
- The selected image.
- Import date.
- Image dimensions.
- File size.
- User notes.
- Associated tags.
- Additional metadata when available.

### 3.4 Tags and Organisation

Users should be able to:
- Create custom tags.
- Rename and delete tags.
- Assign multiple tags to images.
- Organise images using tags.

### 3.5 Search

Search functionality will progressively support:
- Searching by filename.
- Searching by notes.
- Searching by tags.
- Filtering and sorting images.
- Searching extracted text when OCR is available.
- Intelligent discovery when AI capabilities are implemented.

### 3.6 AI and OCR

Planned intelligent features include:
- Extracting text from images using Apple Vision.
- Analysing image content through a dedicated AI service layer.
- Connecting extracted information to image metadata.
- Making relevant image information searchable.

The exact AI capabilities and processing requirements will be defined during implementation.

### 3.7 Cloud Integration

Google Drive integration is planned as an extended capability.

Potential functionality includes:
- Connecting a Google account.
- Backing up image files.
- Uploading and retrieving supported image data.
- Handling synchronisation and failures.

This functionality is not part of the initial MVP.

### 3.8 Additional Features

The longer-term scope includes:
- Background processing.
- Notifications.
- Location-related functionality.
- Settings.
- Activity history.

These capabilities will be introduced only when their requirements are clear.

## 4. MVP Scope

The first functional MVP will focus on a reliable local image-management workflow.

The MVP must support:

1. Importing an image through PhotosUI.
2. Storing the original image locally.
3. Generating a thumbnail.
4. Saving image metadata in SwiftData.
5. Displaying imported images in Gallery.
6. Opening an individual image in Image Detail.

The central MVP workflow is:

**Import → Store → Save Metadata → Display Gallery → View Image**

The MVP should work without requiring:
- Google Drive.
- An external AI service.
- OCR.
- Notifications.
- Location services.

These are planned extensions rather than blockers for the first usable application.

## 5. Development Roadmap

### Milestone 0 — Repository Readiness

- Prepare project documentation.
- Establish setup instructions.
- Establish contribution guidelines.
- Configure automated build validation.
- Verify that all team members can clone and build the project.

### Milestone 1 — Core Foundation

- Finalise shared data models.
- Configure SwiftData persistence.
- Define local image storage.
- Define repository interfaces.
- Establish dependency injection.
- Agree on interfaces between contributors.

### Milestone 2 — Functional MVP

- Implement photo import.
- Store original images.
- Generate thumbnails.
- Save metadata.
- Display the Gallery.
- Implement Image Detail.

### Milestone 3 — Organisation and Discovery

- Implement tag management.
- Support tag relationships.
- Implement search.
- Add filtering and sorting.
- Support notes and additional metadata.

### Milestone 4 — AI and OCR

- Integrate Apple Vision OCR.
- Implement image analysis services.
- Connect extracted information to metadata.
- Extend search capabilities.

### Milestone 5 — Extended Capabilities

- Google Drive integration.
- Background processing.
- Notifications.
- Location-related functionality.
- Settings and activity history.

### Milestone 6 — Testing and Release

- Unit testing.
- Repository and persistence testing.
- UI testing.
- Performance improvements.
- Error handling.
- Accessibility and permission handling.
- Release preparation.

## 6. Team Responsibilities

| Contributor | Primary responsibility |
|---|---|
| Shaurya | Architecture, integration and Gallery |
| Amit | Import and image storage |
| Ngoc | Metadata, Tags and Search |
| Furuichym | AI, OCR and image processing |

All contributors share responsibility for testing, documentation and integration.

## 7. Development Approach

PictureVault follows an incremental development approach.

The team will:
- Keep the main branch buildable.
- Integrate work frequently.
- Develop features in manageable increments.
- Review changes before integration.
- Coordinate changes to shared models and interfaces.
- Avoid unnecessary architectural changes.
- Prioritise a working MVP before extended functionality.

Formal Scrum ceremonies and story-point estimation are not required.

## 8. Project Success Criteria

The initial project will be considered functionally successful when a user can:

- Import an image.
- Store it locally.
- Find it in the Gallery.
- Open and inspect it.
- Organise it using tags.
- Search for it.

Extended success criteria include OCR, AI-assisted discovery and cloud integration.

---

**Project status:** Foundation and repository preparation.

**Primary objective:** Deliver a reliable native iOS image-management application through incremental collaborative development.
