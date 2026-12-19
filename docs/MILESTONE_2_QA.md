# Milestone 2 Manual QA

## Simulator and automated checks

- [ ] Clean-clone Debug build and full unit/UI test suite pass.
- [ ] Gallery launch shows an empty state and an Import Photos action.
- [ ] Select one supported photo; verify it appears in the Gallery.
- [ ] With limited Photos access, verify the picker can import accessible
  selections without requiring full-library permission.
- [ ] Import multiple photos; verify per-item results, progress, duplicate
  reporting, and retry for failed items.
- [ ] Import the same photo again; verify it is reported as already present.
- [ ] Open a Gallery item; verify preview, filename, source, import date, and
  available capture date/dimensions/size.
- [ ] Delete an item from PictureVault; verify confirmation says the Photos
  source is preserved and the Gallery refreshes after deletion.
- [ ] Force quit and relaunch; verify the archive remains available.
- [ ] Enable Airplane Mode after import; verify Gallery and Image Detail work
  offline.
- [ ] Simulate storage/persistence failures; verify errors are visible and
  interrupted operations remain recoverable.

## Physical-device camera acceptance

- [ ] On a physical iPhone, grant camera permission and capture an image.
- [ ] Verify captured image enters the same import pipeline and appears in the
  Gallery after relaunch.
- [ ] Deny camera permission; verify the Settings route and Photos import remain
  available.
- [ ] Enable optional location and verify coordinates are attached only to the
  newly captured image; deny location and verify capture continues without it.

Simulator build/test results do not replace the required physical-device camera
checks. Record device model, iOS version, and results before declaring Wave B
accepted.
