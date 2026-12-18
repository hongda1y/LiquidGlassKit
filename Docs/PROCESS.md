# How LiquidGlassKit is built

The working process behind the kit: how a component is matched to iOS 26, measured, checked and
published. Follow it for every new component and every "make it look like iOS 26" change.

## Rules

- **Native on iOS 26, the kit's own drawing below it.** Every component switches on
  `#available(iOS 26.0, *)` and `liquidGlassRendering == .automatic`. The custom path is the fallback
  for iOS 16–25 (or forced with `.liquidGlassRendering(.custom)` to preview it on iOS 26).
- **Public API only.** No private classes, selectors or filters (`CABackdropLayer`, `_setSectionCornerRadius`…).
- **The kit owns every fallback.** An app never wraps a new iOS 26 API itself: the API goes into the kit,
  with its fallback, and the app calls the kit.
- **Exceptions to "native on 26"** are documented where they happen: no system twin (custom-content
  alert, context menu panel rows), or the system container can't be replaced (the sheet is always the
  system sheet on iOS 26).
- **Measure, don't guess.** Numbers come from iOS 26 itself (screenshots and recordings), and live in
  one place per component (`LiquidGlassAlertLook`, `LiquidGlassMenuMotion`, `LiquidGlassContextMenuMotion`,
  `LiquidGlassSheetLayout`…) with a comment saying what was measured.
- **Smoothness first.** No per-frame masks or offscreen passes; static glass on buttons; cached shadows
  (see *Performance* in the README).

## The loop for one component

1. **Reference.** Put the component in the example app (`Example/`), where every tab has a switch
   between the system's glass and the kit's. On the iOS 26 simulator, capture the system version:
   a still for the look and a recording for the motion.
2. **Kit version.** Capture the same screen with the kit's glass (switch on, same scroll position, same
   device), so the two differ only in the component.
3. **Measure the look.** Compare 3× screenshots pixel by pixel (`Tools/pixels.swift`): edges of cards,
   buttons and text, corner radii (left edge per row below the top), colours of fills and dimming.
   Divide pixels by 3 for points.
4. **Measure the motion.** Record (`simctl io … recordVideo`), extract every frame with its timestamp,
   and track size, position and brightness per frame (`Tools/change-bounds.swift`,
   `Tools/alert-motion.swift`, `Tools/context-menu-motion.swift`); look at crops side by side
   (`Tools/frame-strip.swift`). Read off: time to full size, overshoot (peak / final), settle time,
   where it grows from, how it closes.
5. **Tune.** Change the component's `…Look` / `…Motion` / `…Layout` numbers; keep layout maths pure
   and unit tested.
6. **Re-measure** with a new build and the same captures until the numbers line up. Check light and dark.
7. **Check iOS 16–25 for real** on the iOS 18.6 simulator (the kit's drawing is what those users see),
   plus the interactions: tap, long press, scroll over it, VoiceOver action, close by tapping outside.
8. **Tests and docs.** Add or update tests (`Tests/LiquidGlassKitTests`), describe the behaviour and the
   measured numbers in the README section of the component.
9. **Screenshots** when the look changes (below), then commit and push.

### Measuring pitfalls (learned the hard way)

- **Baselines must match.** Compare a frame with one from the *same* layout and renderer. Switching
  Custom ↔ System changes the page, so a "System vs Custom base" diff is meaningless (an early 36 %
  dimming reading was really 20 %).
- **Use the recording's last frame as the baseline** (the screen back at rest); the first frames often
  still carry another change.
- **Limit the measuring band** to the component's area: anything else that moves pollutes a bounding box.
- **Low-opacity edges vanish** under a difference threshold: a fading panel can look like it "jumps".
  Confirm with a frame strip before calling it a bug.
- **Simulator touch timing is approximate**: compare durations from the first visible change, not
  from the tap.
- **The user may be using the simulator** at the same time; look at the screen before each step.

## Simulators and commands

- iOS 26: iPhone 17 Pro. iOS 16–25: iPhone 16 Pro on iOS 18.6. Same screen size (402 × 874 pt, 3×).
- Example app:
  ```bash
  xcodebuild -project Example/LiquidGlassKitExample.xcodeproj -scheme LiquidGlassKitExample \
    -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -quiet build
  xcrun simctl install booted <path to LiquidGlassKitExample.app>
  xcrun simctl launch booted dev.liquidglasskit.example
  ```
- Kit tests (the generated `LiquidGlassKit.xcodeproj`, if present, has to be moved aside first, then back):
  ```bash
  xcodebuild -scheme LiquidGlassKit -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
  ```
- Quick type check of the kit against iOS 16:
  ```bash
  xcrun --sdk iphonesimulator swiftc -typecheck -swift-version 5 \
    -target arm64-apple-ios16.0-simulator $(find Sources -name "*.swift")
  ```
- Recording and frames:
  ```bash
  xcrun simctl io booted recordVideo --codec=h264 --force rec.mov    # stop with Ctrl-C (SIGINT)
  ffmpeg -i rec.mov -fps_mode passthrough frames/%04d.png
  ffprobe -v error -select_streams v -show_entries frame=pts_time -of csv=p=0 rec.mov > frames/times.txt
  ```
- Appearance: `xcrun simctl ui booted appearance dark` (and `light`).
- In the OneHR app the kit is built from a Tuist-generated project that lists its files: a **new kit
  file** needs `tuist generate --path OneHR --no-open` there (with Xcode closed). The example app and
  `swift build` pick new files up on their own.

## Screenshots for GitHub

1. Clean status bar on both simulators:
   ```bash
   xcrun simctl status_bar <device> override --time "9:41" --dataNetwork wifi --wifiMode active \
     --wifiBars 3 --cellularMode notSupported --batteryState charged --batteryLevel 100
   ```
   Launch the app from the home screen (launching over another app adds a "◂ App" link to the status bar).
2. Capture on **iOS 18.6** (the kit's glass) every tab and overlay, light and dark:
   `xcrun simctl io <device> screenshot NN-name.png`. Capture the comparison screens on **iOS 26**
   (system glass) at the same scroll position as `26-NN-name.png`.
3. Build the composites: `swift Tools/readme-images.swift <shots> Docs/Screenshots` (hero strip and the
   iOS 18.6 vs iOS 26 comparison). Single screens: 600 px wide JPEG,
   `sips -s format jpeg -s formatOptions 85 --resampleWidth 600 in.png --out Docs/Screenshots/NN-name.jpg`.
4. Clear the status bar again: `xcrun simctl status_bar <device> clear`.
5. Keep the README gallery and the example app's content neutral (no app or company names).

## Example app

- `Example/Project.swift` (Tuist) generates `Example/LiquidGlassKitExample.xcodeproj`, which is checked
  in so the app opens without Tuist (`Example/.gitignore` re-includes it; the repo otherwise ignores
  generated projects). Regenerate with `tuist generate --path Example --no-open`.
- No generated sources: bundle and resource accessors are turned off, and the app has its own
  `Info.plist`, so nothing depends on an ignored `Derived/` folder.
- New component → add it to the right tab and to the Search tab's component list.

## Publishing

- Commit kit changes (`Sources`, `Tests`) and docs/example changes separately, with a message listing
  what changed and what was measured.
- Push to `main` on GitHub only when asked; check afterwards that the README images load
  (`https://raw.githubusercontent.com/hongda1y/LiquidGlassKit/main/Docs/Screenshots/hero.jpg`).
- The repository is public: no app-specific or company details in code, example or screenshots.

## Gotchas found while building

- **SwiftUI buttons ignore UIKit touch cancelling (iOS 18+).** A long press must not also tap the view:
  cancel the other recognizers under the finger *and* disable the view while the overlay shows.
  Recognizing simultaneously is needed, or SwiftUI's own button gesture blocks the long press.
- **`ToolbarContentBuilder` takes a plain `if`**, not `if #available`; decide the version in a
  `static var` and branch on that.
- **No static stored properties in generic types**: use computed `static var` or a non-generic holder.
- **SwiftUI's thinnest material blurs far more than iOS 26's context-menu backdrop**: use the kit's
  partial blur (`PartialBlurView` with a low intensity).
- **iOS 26's sheet keeps its own glass** under `presentationBackground(.clear)`; drawing more glass
  inside it shows a second card.
- **A union shape is the first item's shape over the joined frame**: circles must become a capsule.
- **Fixed close timers cut springs short**: use a fixed-length curve for closing and remove the overlay
  after exactly that long.
- **`@AppStorage` inside an `ObservableObject`** doesn't publish reliably; use `@Published` with
  `UserDefaults` in `didSet`.
- **Command-line image drawing**: draw with Core Graphics into a `CGContext`, not into an `NSImage`
  (it comes out black without a window server context).

## Roadmap

Ideas for what to add next, most useful first:

1. **Bottom accessory above the tab bar** (iOS 26 `tabViewBottomAccessory`): a glass bar that shrinks
   into the tab bar when it minimizes — a mini player, or a "Clocked in" bar.
2. **Toast / HUD**: a small glass banner that materializes and dismisses itself ("Saved", "Copied").
3. **Bottom toolbar**: iOS 26's floating glass toolbar with grouped glass buttons.
4. **Standalone glass search field** for pushed screens and `.searchable` below iOS 26.
5. **Glass text field and text editor** (the alert field's look, for forms and chat input).
6. **Floating action button** that morphs into actions (packaging the morphing code).
7. **Page indicator, stepper, progress bar.**
8. **Popover** with an arrow (iPad; the iOS 26-style confirmation dialog).

Known gaps in what exists:

- Switch knobs are grey in dark mode (iOS uses white).
- Menu and context-menu rows are more compact than iOS 26's (≈44 pt vs ≈56 pt, less leading space,
  smaller corners, full-width divider instead of inset).
- A menu left open while rotating stays where its button was.
- The alert text field takes the keyboard at once; iOS 26 didn't show a cursor in the measured case.
