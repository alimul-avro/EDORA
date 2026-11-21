# EDORA brand assets

## What is in this folder

| File | Purpose |
| --- | --- |
| `README.md` | This note. |

## Official assets: status

The Step 1 deliverable board lists these outputs:

- SVG vector files
- Transparent PNGs (HD)
- App icons (Windows / Android)
- Brand guidelines PDF

**Those individual files were not part of the hand-off.** Only the two composite
boards (Step 1 brand identity, Step 2 UI/UX) were supplied, and a composite board
cannot be scaled into app icons or high-DPI logo files without re-creating the mark.

Until the official files are provided, EDORA renders the approved mark as a vector
(`lib/shared/widgets/edora_logo.dart`, `EdoraMarkPainter`) traced from the approved
board geometry and palette (primary `#0F2858`, secondary `#14B8A6`, accent `#10B981`).
The light and dark variants follow the board's "correct usage" rules:

- on light surfaces → two-tone mark + navy wordmark
- on dark surfaces → reversed mark (white + teal) + white wordmark
- monochrome → single-ink mark for stamps, checkmarks and printing

## Swapping in the official files (no code changes)

1. Drop the official files here, for example:

   ```
   assets/brand/edora_logo_light.png
   assets/brand/edora_logo_dark.png
   assets/brand/edora_symbol_light.png
   assets/brand/edora_symbol_dark.png
   assets/brand/app_icon.png
   ```

2. In the app open **Settings → School identity → Brand assets** and set the
   *horizontal logo* / *symbol* asset paths (stored in `app_settings`, see
   `BrandAssetKeys`). The logo widget loads the configured image and falls back to
   the vector mark if the file is missing.

No rebuild of the widget tree is required: the assets are declared by folder in
`pubspec.yaml` (`assets/brand/`), so a new file is picked up on the next install.

## Fonts

`assets/fonts/` carries the licensed Google Fonts used by the approved design:
Inter (primary Latin UI), Niramit (localised text), and Hind Siliguri plus Noto
Sans Bengali for full Bangla glyph coverage. All are OFL licensed and may be
redistributed with the application.
