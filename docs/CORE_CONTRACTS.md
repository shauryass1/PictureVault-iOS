# Core Contracts

This document defines the Milestone 1 boundaries between persistence, file
storage, repository behavior, and app composition. Feature code should depend on
the repository contract rather than accessing SwiftData or managed files.

## App composition and isolation

- `AppDependencies.shared` owns one `PersistenceController`, one
  `ImageStorageService`, and one `ImageRepository` for the process.
- The repository receives the persistence controller's `container.mainContext`
  and the same storage-service instance exposed to the app.
- The app invokes repository recovery when its root view starts. Unresolved
  per-image failures and recovery-query errors are shown to the user.
- `ImageRepository` and its protocol are `@MainActor` isolated. SwiftData
  mutations and repository results are accessed on the main actor.
- `LocalImageStorageService` is an actor conforming to the `Sendable`
  `ImageStorageService` protocol. File operations are asynchronous; resolving a
  storage key to a URL is synchronous.
- `PersistenceController` owns the single SwiftData `ModelContainer` and
  registers `ArchivedImage`, `Tag`, `ImageTag`, and `DeletedImageTombstone`.

## Persisted models

### `ArchivedImage`

An archived image stores:

- identity: `id`
- managed-file metadata: `originalStorageKey`, optional
  `thumbnailStorageKey`, `originalFileName`, `fileExtension`, optional
  `contentType`, `fileSizeBytes`
- image metadata: optional `pixelWidth`, `pixelHeight`, `capturedAt`,
  `latitude`, `longitude`
- source/deduplication metadata: `sourceType`, optional `sourceIdentifier`,
  optional `contentSHA256`
- user/generated content: optional `notes`, `aiDescription`, `extractedText`
- processing state: `analysisStatus`, `syncStatus`, `ocrStatus`
- lifecycle state: `vaultState`
- tags through `ImageTag` relationship records

Only `.active` records are returned by normal repository fetches. `.pendingImport`
is a persisted cleanup intent created before managed files are written;
`.pendingDeletion` is a persisted deletion intent created before managed files
are removed. Both are recoverable after interruption.

### `Tag` and `ImageTag`

`Tag.name` is trimmed on construction and must contain at least one
non-whitespace character. `Tag` also stores its optional description and color,
creation/update timestamps, and image links.

`ImageTag` stores tag assignment provenance (`user` or `ai`), creation time, and
`removedByUser`. A user removal remains recorded so an AI assignment cannot
silently restore that tag; a later user assignment can restore it.

### `DeletedImageTombstone`

A tombstone stores only the deleted item's source type, optional source
identifier, optional SHA-256 content hash, and deletion time. It does not retain
the image metadata or file contents.

## Storage contract

`ImageStorageService` provides:

- `storeOriginal(from:imageID:)` — copy an image into managed storage and return
  its relative key and byte count.
- `createThumbnail(for:imageID:)` — create a JPEG thumbnail from the stored
  original and return its relative key and byte count. ImageIO applies embedded
  orientation while creating the thumbnail.
- `url(for:)` — resolve a validated storage key to a managed URL.
- `deleteFiles(for:)` — remove the original and thumbnail belonging to an image
  ID; it is safe to retry after partial deletion.

Keys are relative to the storage root and use `Originals/<UUID>.<extension>` or
`Thumbnails/<UUID>.jpg`. Callers persist keys, not absolute paths. Only the
storage service resolves keys or operates on managed-file locations.

Storage operations report `ImageStorageError`; repository callers receive
storage failures wrapped as `ImageRepositoryError.storageFailed`.

## Repository contract

`ImageRepositoryProtocol` exposes:

- `importImage(_:)` — import an `ImageImportRequest`; returns
  `.imported(image)` or `.alreadyPresent(image)`.
- `fetchAll()` and `fetchImage(id:)` — return active archived images only.
- `thumbnailURL(for:)` and `originalURL(for:)` — resolve active managed content
  through the storage service; missing thumbnails return `nil`.
- `updateNotes(imageID:notes:)` — update user-authored notes on an active image.
- `deleteImage(id:)` — safely remove the managed files and metadata.
- `thumbnailURL(for:)` — return the managed thumbnail URL for an
  active archived image, or `nil` if the thumbnail is unavailable.
- `originalURL(for:)` — return the managed original image URL
  for an active archived image.
  
For image content access, unknown or inactive image IDs report
`ImageRepositoryError.imageNotFound`. Invalid storage keys and missing
original files report `ImageRepositoryError.storageFailed`.

Feature code must not resolve managed storage keys directly.
Gallery and Image Detail access image content through the repository.

`ImageRepository` additionally exposes `pendingRecoveryIDs()` and
`recoverPendingDeletions()` for app-startup recovery. Failed recovery is reported
per image ID so one failure does not prevent attempts for other pending records.

Imports deduplicate first by `(sourceType, sourceIdentifier)` when a non-empty
source identifier is supplied, then by exact SHA-256 content. An active match
returns `.alreadyPresent` without replacing its user or generated data.
Import requests may supply capture date and camera-capture coordinates; absent
coordinates are read from the imported file metadata when available.

The repository reports invalid input as `invalidImportSource`, missing records
as `imageNotFound`, storage failures as `storageFailed`, persistence failures as
`persistenceFailed`, and unrecoverable lifecycle mismatches as
`inconsistentState`. Re-importing a tombstoned identity reports
`previouslyDeleted`.

## Deletion and recovery semantics

1. Import persists a `.pendingImport` record before writing managed files. If
   the import fails, recovery removes partial files and the temporary record;
   failed-import cleanup never creates a tombstone.
2. User deletion persists `.pendingDeletion` before removing managed files.
3. After the files are removed, the repository saves a tombstone and removes the
   image record in the same persistence operation. If that save fails, the
   context rolls back to the pending deletion, allowing a retry to finish and
   retain the tombstone.
4. On subsequent imports, an item with the same source type and source
   identifier is suppressed. If no source identifier is available, matching
   content hash is suppressed. This prevents a future source scan from
   re-importing an item the user intentionally removed.
5. Tombstones are durable and are not automatically expired or removed.

## Schema evolution

Persisted property names, types, and enum raw values are part of the on-device
data contract. Future changes that rename, remove, or reinterpret persisted
data must include and test an explicit SwiftData migration before release.
