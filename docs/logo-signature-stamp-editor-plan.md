# Logo, seal/stamp and signature editor: plan

## Problem

On the company create/edit screens the logo, seal/stamp and signature were
uploaded exactly as picked. Users cannot frame a logo properly, and most
signatures and stamps are phone photos on white paper. Printed on a quotation,
that photo shows a grey or yellow box with shadows around the ink, which looks
unprofessional.

## What changes

### 1. Pick, then edit (all three images)

Tapping the logo card, or the Seal / stamp or Signature tile, opens a sheet with
**Take Photo**, **Choose Gallery** and, once an image was picked in this
session, **Adjust current image** (re-opens the editor on the original photo).

Picking opens a full-screen editor (`CompanyImageEditorScreen`):

- **Frame shape** chips: Original, plus Square / Wide 2:1 (logo), Square
  (seal), Wide 3:1 / Wide 2:1 (signature).
- **Move**: drag, or the ← ↑ ↓ → buttons.
- **Zoom**: pinch, or the + / − buttons.
- **Rotate**: 90° turn buttons, and a **Straighten** slider (±30°) for tilted
  photos.
- **Reset** (also double-tap) returns to the fitted view.
- Areas of the frame not covered by the image are saved as transparent (shown as
  a checkerboard).

What is inside the frame is saved by rendering the frame's `RepaintBoundary`
at a fixed output size, so the saved image matches the screen exactly.

### 2. Paper removal (seal/stamp and signature)

After **Next**, a second step removes the paper background:

- Before/after preview, on a see-through checkerboard or on a white page.
- **Remove paper background** switch (on by default; off by default when the
  picked file is already a transparent PNG).
- **Sensitivity** slider (Less ink ↔ More ink) for faint pens or pencil.
- **Ink colour**: As photographed, Black or Blue.
- **Trim empty space**: crop close around the ink.
- A warning appears when no ink is found.

Processing runs in a background isolate (`compute`), debounced while the slider
moves.

### 3. Paper-removal method (`ink_cleaner.dart`, pure Dart, `package:image`)

1. **Local paper colour**: the image is split into ~24 blocks across; for each
   block and colour channel the 90th-percentile brightness is the paper. A 5×5
   block maximum fills blocks that are mostly ink (a filled stamp), and values are
   bilinearly interpolated per pixel. This absorbs uneven light, shadows and
   warm/yellow casts.
2. **Ink amount**: each pixel is white-balanced against its local paper colour.
   Darkness is `1 − min(r, g, b)` of the balanced pixel, so light coloured ink (a
   faded red stamp) still counts. Darkness maps to opacity through a soft ramp
   around a threshold set by the sensitivity slider, which keeps edges smooth.
3. **Ink colour**: recovered from the paper blend
   (`ink = (observed − (1 − α)) / α`), so blue ink stays blue without a paper
   tint; or replaced by black/blue.
4. **Specks**: groups of solid pixels smaller than ~0.002% of the image are
   removed, and faint pixels more than 2 px from real ink are cleared.
5. **Trim**: the box around the ink, ignoring the outermost 0.2% of ink on each
   side so a stray dot does not stretch it, plus a 3% margin.

### 4. Upload format

Every edited image is saved as **PNG** (keeps transparency), at most 900 px
(logo) or 1000 px (seal/signature) on the longest side. The server rejects files
over 1 MB, so `prepareUploadImage` keeps the file under 950 KB: opaque images
fall back to JPEG; transparent ones are scaled down.

### 5. Server and documents

No backend change is needed. `code-setu-app` already accepts `png` uploads up to
1 MB (`CompanyServImpl.validateCompanyAssetFiles`), and the quotation, LR,
challan and packing-list templates embed the seal and signature as
`data:image/png;base64,…`. The transparent PNG therefore prints cleanly on the
document. Existing uploads are untouched; a new edited image replaces the old
asset of the same type, as before.

## Files

- `lib/company/image_editing/ink_cleaner.dart`: paper removal, speck removal,
  trimming and upload encoding (pure Dart, unit tested).
- `lib/company/image_editing/company_image_editor_screen.dart`: the editor UI.
- `lib/company/widgets/company_form_widget.dart`: source sheet for all three
  images, opens the editor, keeps the original photo for "Adjust".
- `pubspec.yaml`: `image` (already in the lockfile as a transitive dependency)
  becomes a direct dependency.
- `test/ink_cleaner_test.dart`, `test/company_image_editor_test.dart`.

## Not in this change / follow-ups

- Editing an image that is already saved on the server (it must be picked again
  first).
- On-device ML segmentation; the current method assumes ink on lighter paper.
