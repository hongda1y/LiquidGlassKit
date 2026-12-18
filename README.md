# LiquidGlassKit

An iOS 26-style Liquid Glass look for **iOS 16 and later**, built with public API only.

![LiquidGlassKit's own glass on iOS 18.6: glass effects, controls, a context menu and an alert](Docs/Screenshots/hero.jpg)

<sub>Every screen above is iOS 18.6, drawn by the kit. On iOS 26 the same code uses the system's Liquid Glass —
see [the comparison](#screenshots).</sub>

- **iOS 26+:** every component is the native SwiftUI one: `.glassEffect`, `GlassEffectContainer`,
  `glassEffectUnion` / `glassEffectID` / `glassEffectTransition`, `.glass` / `.glassProminent` buttons,
  `Toggle` (`.switch`), `Slider`, segmented `Picker`, `Menu`, the system sheet and bars. The custom
  drawing below is only the fallback (or forced with `.liquidGlassRendering(.custom)`).
  For tabs use `LiquidGlassTabView` (the system `TabView` on iOS 26); `LiquidGlassTabBar` is the bar
  alone, with no native twin, and is what `LiquidGlassTabView` floats below iOS 26.
- **iOS 16–25:** draws its own glass: a light partial blur, a fill, an optional tint, a soft
  bright band inside the edge, a thin specular rim, a shadow drawn only outside the shape, and
  (when interactive) a light that follows the finger plus a small grow on press.
- **Reduce Transparency:** a solid fill replaces the blur. **Increase Contrast:** a stronger,
  thicker rim.

There is no real refraction (bending what's behind the glass). Telegram gets that with private Core
Animation API (`CABackdropLayer`, private `CAFilter`s and a mesh transform), which this package does
not use.

## Example app

`Example/` is a small app showing every component on a colourful, scrolling page:

| Tab | What it shows |
|---|---|
| **Glass** | `.regular` / `.clear` / tinted / interactive glass, any shape, materialize, container blending, union, morphing |
| **Controls** | glass buttons (regular, prominent, tinted, sizes, disabled), segmented control, switches, sliders, a toolbar glass button |
| **Overlays** | menu, context menu, alerts (destructive, title only, text field, long actions, custom content), confirmation dialog, sheet |
| **Settings** | the iOS 26 inset grouped list, a pushed screen (glass back button, toolbar button, safe-area bar), zoom transition |
| **Search** | the tab bar's search mode, filtering the component list |

Open `Example/LiquidGlassKitExample.xcodeproj`, pick an iPhone simulator and run — the project is
checked in, so no Tuist is needed (it uses the package from `..`; `tuist generate --path Example`
rebuilds the project from `Example/Project.swift`). On iOS 16–25 everything is the kit's glass. On iOS
26 it's the system's; the switch at the top of each tab (or *Settings › Use the kit's glass*) shows the
kit's glass there instead, which is what iOS 16–25 users get.

## Screenshots

**The kit on iOS 18.6 next to the system on iOS 26**, same code:

![LiquidGlassKit on iOS 18.6 next to the system Liquid Glass on iOS 26](Docs/Screenshots/compare.jpg)

**iOS 18.6** (iPhone 16 Pro simulator), all drawn by LiquidGlassKit:

| | | | |
|:---:|:---:|:---:|:---:|
| <img src="Docs/Screenshots/01-glass.jpg" width="200"><br>Glass | <img src="Docs/Screenshots/02-glass-container.jpg" width="200"><br>Blending, union, morphing | <img src="Docs/Screenshots/03-controls.jpg" width="200"><br>Buttons | <img src="Docs/Screenshots/04-controls-lens.jpg" width="200"><br>Lens controls |
| <img src="Docs/Screenshots/05-menu.jpg" width="200"><br>Menu | <img src="Docs/Screenshots/06-context-menu.jpg" width="200"><br>Context menu | <img src="Docs/Screenshots/07-alert.jpg" width="200"><br>Alert | <img src="Docs/Screenshots/08-dialog.jpg" width="200"><br>Confirmation dialog |
| <img src="Docs/Screenshots/09-sheet.jpg" width="200"><br>Sheet | <img src="Docs/Screenshots/10-settings.jpg" width="200"><br>Inset grouped list | <img src="Docs/Screenshots/11-detail.jpg" width="200"><br>Navigation bar, safe-area bar | <img src="Docs/Screenshots/12-search.jpg" width="200"><br>Tab bar search |
| <img src="Docs/Screenshots/13-dark-glass.jpg" width="200"><br>Dark | <img src="Docs/Screenshots/14-dark-controls.jpg" width="200"><br>Dark controls | | |

## Usage

```swift
import LiquidGlassKit

Image(systemName: "plus")
    .frame(width: 56, height: 56)
    .liquidGlassEffect(.regular.interactive(), in: Circle())

Text("Clocked in")
    .padding()
    .liquidGlassEffect(.regular.tint(.green))            // capsule by default

card
    .liquidGlassEffect(.clear, in: RoundedRectangle(cornerRadius: 28, style: .continuous))

badge.transition(.liquidGlassMaterialize)
```

`LiquidGlass` mirrors iOS 26's `Glass`: `.regular`, `.clear`, `.identity`, `.tint(_:)`, `.interactive(_:)`.

## Components

### `LiquidGlassTabView` — iOS 26 tab view

```swift
LiquidGlassTabView(
    selection: $tab,
    tabs: [LiquidGlassTabViewTab(value: Tab.home, title: "Home", systemImage: "house"), …],
    accentColor: .blue,
    search: LiquidGlassTabViewSearch(value: Tab.search, title: "Search", text: $query, prompt: "Search")
) { tab in
    NavigationStack { screen(for: tab) }
}
```

- iOS 26: the system `TabView` with `Tab`, `Tab(role: .search)` (`.searchable` in the toolbar) and
  `.tabBarMinimizeBehavior(.onScrollDown)`. It keeps the environment's tint (`accentColor` is not
  applied, so the tabs' content isn't tinted).
- Below it: a system `TabView` with its bar hidden (only the visible tab is in the window, so
  switching is cheap), `LiquidGlassTabBar` and `LiquidGlassScrollEdge` floating on top, the search
  tab opened by the round search button (the tab circle goes back to the last tab), the bar's height
  added to every tab stack's bottom safe area (UIKit `additionalSafeAreaInsets`), minimize-on-scroll
  from the current screen's scroll view, and the bar hidden under the keyboard except in search.
- Put a `NavigationStack` in each tab: the safe area and minimize-on-scroll work through the tabs'
  navigation controllers.

### `LiquidGlassTabBar` — iOS 26 tab bar

```swift
LiquidGlassTabBar(
    selection: $tab,
    items: [LiquidGlassTabItem(id: 0, title: "Home", systemImage: "house.fill"), …],
    accentColor: .blue,
    search: LiquidGlassTabSearch(text: $query, isPresented: $isSearching, prompt: "Search"),
    isMinimized: $isBarMinimized          // optional: iOS 26 minimize-on-scroll
)
```

- Selection pill; pressing swells a clear lens that follows the finger and magnifies the tabs
  (the tab under the lens fades out, so no mask or fill is needed).
- On release the lens settles first and `selection` changes about 0.28 s later, once the bar is
  still, so a heavy screen swap doesn't stutter the animation (as the system bar does).
- Search button: morphs the bar into a tab circle plus a glass field, with a bounce; ✕ appears
  while typing or with text; `autoFocus` option.
- `isMinimized`: bar shrinks to a circle with the current tab's icon, search to a small circle;
  tapping the circle sets it back to false. The app decides when (usually scrolling down).
- Layout numbers: `LiquidGlassTabBarLayout` (unit tested).

### Glass buttons — iOS 26's `.glass` / `.glassProminent`

```swift
Button("Cancel") { … }
    .liquidGlassButtonStyle()                         // regular glass, label in the tint colour
Button("Submit") { … }
    .liquidGlassButtonStyle(.prominent)               // filled with the tint, white label
    .tint(.green)
Button { … } label: { Image(systemName: "xmark") }
    .liquidGlassButtonStyle(shape: .circle)
```

- iOS 26: the system `.glass` / `.glassProminent` styles (`shape` sets `buttonBorderShape`).
  Below iOS 26, or under `.liquidGlassRendering(.custom)`: `LiquidGlassButtonStyle`.
- The prominent fill reads the environment's `.tint(…)`, so it can come before or after the style.
- Pressing grows and lights the glass from the button's own `isPressed` (no drag gesture), so the
  button doesn't get in the way of scrolling. The light sits in the middle, not under the finger.
- Sizes follow `controlSize` (`LiquidGlassButtonLayout`, unit tested); `.disabled` greys it out.
- `LiquidGlassButtonStyle` / `.buttonStyle(.liquidGlass)` force the custom button on every version.
- `.buttonStyle(.liquidGlassEffect(glass, in: shape))` (`LiquidGlassEffectButtonStyle`): any glass
  behind a button that lays out its own label, no padding added, pressed by the button. iOS 26: the system interactive `glassEffect`; custom below it.

### `LiquidGlassContainer` — iOS 26's `GlassEffectContainer`

```swift
LiquidGlassContainer(spacing: 24) {
    HStack(spacing: together ? 4 : 64) {          // animate `together`: the glass blends as they meet
        editButton.liquidGlassButtonStyle(shape: .circle)
        shareButton.liquidGlassButtonStyle(shape: .circle)
    }
}

LiquidGlassContainer {
    HStack(spacing: 6) {
        ForEach(tools) { tool in
            icon(tool)
                .liquidGlassEffect(.regular, in: Circle())
                .liquidGlassEffectUnion(id: "format", namespace: ns)   // one capsule-like piece
        }
    }
}
```

- iOS 26: the system `GlassEffectContainer` / `glassEffectUnion`.
- Below it, glass inside the container doesn't draw itself: it reports its shape, frame, glass and
  press, and the container draws all of it **behind the container's content**.
- Shapes further apart than `spacing` look exactly like glass outside a container. Shapes within
  `spacing` (directly or through a neighbour) are drawn as one: their outlines are blurred together
  and cut at half strength (`GlassField`), and the rim and edge glow are bands of that same field, so
  they follow the merged outline. `spacing: nil` blends only shapes that touch.
- The container animates the glass itself (`ContainerGlassLayer` is `Animatable`), so blending
  follows the in-between positions of a `withAnimation` layout change, both ways.
- Speed: one blur view for the whole container, one canvas for the shadow, one for the surface, all
  on the GPU and redrawn only when glass moves or is pressed. Each blended group costs several blur
  passes per redraw, so keep blended groups small and their moves short.
- Union: the shape and glass come from the first view with that id; the union spans all their frames.

### Morphing — iOS 26's `glassEffectID` / `glassEffectTransition`

```swift
LiquidGlassContainer(spacing: 20) {
    HStack(spacing: 12) {
        toggleButton
            .liquidGlassButtonStyle(.prominent, shape: .circle)
            .liquidGlassEffectID("toggle", in: ns)
        if isExpanded {
            ForEach(actions) { action in
                actionButton(action)
                    .liquidGlassButtonStyle(shape: .circle)
                    .liquidGlassEffectID(action.id, in: ns)       // grows out of the toggle's glass
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))   // the icon
            }
        }
    }
}
// withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { isExpanded.toggle() }
```

- `.matchedGeometry` (default): glass with an id grows out of the **nearest** glass in the container
  and flows back into it when removed; the container's blending draws the liquid bridge between them.
  An id that moves to another view moves its glass there.
- `.materialize`: grows from its own centre and fades. `.identity`: appears and goes at once.
- The glass follows the change's own animation (`withAnimation`); the content needs its own
  `.transition`.
- How: the container keeps one slot per piece of glass (by id, or by place for glass without one), in
  a fixed order, and stores each slot's values relative to an anchor set when it's made (the glass it
  grows from, or its own centre). A slot the animation hasn't seen yet counts as zeros, i.e. "at the
  anchor, not there yet", so new glass starts there. Removed glass stays as a slot while it flows away;
  past 8 such slots they are dropped and that one change isn't animated (`GlassSlotStore`).

### `LiquidGlassMenu` — iOS 26's glass menu

```swift
LiquidGlassMenu {
    Button { edit() } label: { Label("Edit", systemImage: "pencil") }
    Divider().padding(.vertical, 4)
    Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
} label: {
    Image(systemName: "ellipsis").frame(width: 24, height: 24)
}
.liquidGlassButtonStyle(shape: .circle)
```

- iOS 26: the system `Menu`. Below it: tapping the label hides it and one piece of glass grows from
  the label's frame and roundness into the panel; the rows fade and scale in from the button. A row
  runs its action, then the glass shrinks back into the label; tapping outside or the escape
  gesture closes it.
- The panel is in a clear overlay added to the window, so no `ScrollView` or list clips it. It covers
  the button and opens downward, or upward when there's more room above, keeps the button's leading
  edge (left half) or trailing edge (right half), stays in the safe area, and scrolls when too tall
  (`LiquidGlassMenuLayout`, unit tested).
- Rows: `Button`s with an optional `Label` (icon in a leading column, like iOS 26), `role:
  .destructive` in red, `Divider`, `Text`. Pickers, toggles and submenus aren't supported below iOS 26.
- The overlay is its own view tree: the menu passes on colour scheme, layout direction, locale, text
  size, font and the glass renderer. Other environment values (an app's own) don't reach the rows.
- The panel's glass is always regular; a tinted label turns to clear glass as it grows.

### Glass context menu — `.liquidGlassContextMenu`

```swift
row.liquidGlassContextMenu {
    Button { pin() } label: { Label("Pin Chat", systemImage: "pin") }
    Divider()
    Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
}
bubble.liquidGlassContextMenu { … } preview: { BubblePreview() }
```

- Same arguments as SwiftUI's `.contextMenu(menuItems:)` / `(menuItems:preview:)`. iOS 26: the system
  context menu. Below it (or under `.liquidGlassRendering(.custom)`): measured against iOS 26's on an
  iPhone 17 Pro simulator —
  - the press is noticed after 0.12 s and the view grows toward 104 % while the finger rests; at 0.5 s
    (haptic) the menu opens: the view (a picture of it) settles at 102 %, lifted with a shadow and 16 pt
    corners, over a lightly blurred, slightly dimmed screen (blur in ~0.14 s);
  - the glass panel (same rows as `LiquidGlassMenu`) sits 17 pt below the view, centred on the finger
    but kept under the view and on screen, and grows out of that point; above the view near the
    bottom; if it fits neither way the view moves up (`LiquidGlassContextMenuLayout`, unit tested);
  - a row runs its action and closes; a tap anywhere else closes; the view settles back into its exact
    resting place before the real view shows again.
- Moving the finger (> 10 pt, e.g. scrolling) or lifting early cancels: a short tap still reaches the
  view. Once the menu opens, the view's own gestures under the finger are cancelled and the view is
  disabled while hidden, so a `Button` underneath never runs on lift (SwiftUI ignores UIKit's touch
  cancelling on iOS 18+).
- Groups: use `Divider()` between them (SwiftUI's `Section` isn't seen below iOS 26). A menu with no rows
  (all items conditional) doesn't open. VoiceOver: a "Show Menu" action opens it.
- The custom preview is drawn in the overlay with colour scheme, layout direction, locale, text size and
  font passed on; environment objects aren't (the default picture needs none).
- Code: the end of `LiquidGlassMenu.swift` (kept there so no project regeneration was needed; move it to
  its own file at the next `tuist generate`). Used by chat messages, chat list rows and notification rows.

### Glass alerts and confirmation dialogs — `.liquidGlassAlert` / `.liquidGlassConfirmationDialog`

```swift
.liquidGlassAlert("Delete Leave Request?", isPresented: $confirming) {
    Button("Cancel", role: .cancel) {}
    Button("Delete", role: .destructive) { delete() }
} message: {
    Text("This can't be undone.")
}

.liquidGlassAlert(Text("Couldn't Clock In"), isPresented: $showsError, presenting: error) { _ in
    Button("OK", role: .cancel) {}
} message: { error in
    Text(verbatim: error.text)
}

.liquidGlassConfirmationDialog("Attach", isPresented: $attaching, titleVisibility: .hidden) {
    Button { attachPhoto() } label: { Label("Photo", systemImage: "photo") }
    Button("Cancel", role: .cancel) {}
}
```

- Same arguments as SwiftUI's `.alert(…)` / `.confirmationDialog(…)` (title as `Text` or a key,
  `presenting:` data, optional message). iOS 26: the system ones. Below it (or under
  `.liquidGlassRendering(.custom)`): drawn in a clear overlay added to the window (like the menu), so
  it covers sheets and tab bars; VoiceOver is kept inside it (`accessibilityViewIsModal`) and focuses
  the title; the escape gesture runs the cancel button.
- **Alert** (measured against iOS 26's own alert on an iPhone 17 Pro simulator, light and dark): a
  320 pt glass card (wider at accessibility text sizes; scrolls when too tall), 35 pt corners, over a
  screen dimmed 20 % (45 % in dark mode). It opens a little larger (1.1×) and settles into place in
  ~0.3 s without a bounce while fading in within ~0.1 s; the dimming takes ~0.28 s. Closing shrinks it
  toward 0.85× and fades it in ~0.2 s. Title and message are leading-aligned, 30 pt from the sides;
  a title with no message is centred in regular weight, as iOS 26 does. Buttons are flat grey capsules
  (48 pt, 16 pt from the card's sides and bottom, 8 pt apart, medium-weight labels; no rim) with the
  kit's press zoom, stretch and light. One or two buttons sit side by side when both labels fit in
  half the row (cancel on the leading side), otherwise stacked (cancel last); three or more are
  stacked. Labels stay on one line: one too long for a full-width button first widens the alert
  (up to 18 pt from the screen's sides), then shrinks to fit (down to half size), as iOS 26 does;
  at accessibility text sizes labels wrap instead. `role: .destructive` is red. No buttons: an OK
  button. `TextField` / `SecureField` in
  `actions` show above the buttons as grey capsules lined up with them, and the first takes the
  keyboard.
- **Confirmation dialog:** rises from the bottom (into the home indicator's area) as a glass card with
  the alert's title and message style and flat grey capsule actions (labels without icons, as on
  iOS 26), and the cancel button in its own glass capsule under it (a Cancel button is added when
  there's none). Tapping outside runs the cancel button's action. iPad: the same, at most 420 pt wide
  and centred. iOS 26 itself shows the dialog as a popover from the button that opened it, with no
  dimming and no Cancel button; the kit keeps the bottom card.
- Any button closes it first (setting the binding to false), then runs its action. If the binding goes
  false from outside, it animates out too; the content stays as it was while it fades (so `presenting:`
  data that's already gone doesn't blank it).
- How the cancel button goes where iOS puts it whatever the order it's written in: the actions are
  drawn in several passes (counting, fields, cancel, others), each showing only its own kind
  (`GlassAlertSlot`). A plain `Text` or other view in `actions` shows in every pass, so use only
  buttons and text fields there.
- The overlay is its own view tree: colour scheme, layout direction, locale, text size and the glass
  renderer are passed on; environment objects and other values aren't (button actions keep what they
  captured). "OK" and "Cancel" come from the app's strings.
- Numbers (widths, insets, springs, dimming) are in `LiquidGlassAlertLook`.
- **Custom content** — `.liquidGlassAlert(isPresented:dismissesOnBackgroundTap:content:actions:)`:
  your own view in place of the title and message (chips, a progress view). SwiftUI's system alert
  shows only text, so this is the glass card on every version (native `glassEffect` on iOS 26), with
  the same buttons, fields and motion. No buttons: none (no OK button), and the escape gesture does
  nothing, so a progress alert stays until the binding goes false. `dismissesOnBackgroundTap: true`
  closes it on a tap outside and runs the cancel button's action.

```swift
.liquidGlassAlert(isPresented: $choosingNote, dismissesOnBackgroundTap: true) {
    NotePicker(selection: $note)
} actions: {
    Button("Cancel", role: .cancel) {}
    Button("Clock In") { clockIn() }
}

.liquidGlassAlert(isPresented: $isSaving) {   // progress, no buttons
    HStack { ProgressView(); Text("Saving…") }
}
```

### Inset glass sheets — `.liquidGlassSheetBackground()`

```swift
.sheet(isPresented: $showsFilters) {
    FiltersView()                                   // lists: .scrollContentBackground(.hidden)
        .presentationDetents([.medium, .large])
        .liquidGlassSheetBackground()
}
```

- iOS 26: the system sheet, even under `.liquidGlassRendering(.custom)` (its floating card keeps its
  own glass under a clear background, so custom glass inside it showed as a second, mismatched card).
  iOS 16.4–25: the system sheet with a clear background
  (`presentationBackground`) and glass drawn inside it. At a partial height the glass floats 8 pt in
  from the screen's sides and bottom, its bottom corners concentric with the screen's; dragged toward
  full height it grows flush and fades to `opaqueColor` (default `systemBackground`) over the last
  120 pt (`LiquidGlassSheetLayout`, unit tested). iOS 16.0–16.3: unchanged. iPad regular width: glass,
  not inset.
- How: a UIKit view behind the content reports the sheet's top in the window whenever the sheet
  resizes; each change eases with a short spring.
- The screen's corner radius is a guess (48 pt on screens with a home indicator): the real value is
  private API.
- Content isn't clipped to the glass: something that ignores the bottom safe area can show in the
  8 pt below it.

### Lens controls — segmented control, switch, slider

```swift
LiquidGlassSegmentedControl(selection: $filter, segments: [
    LiquidGlassSegment(id: Filter.pending, title: "Pending"),
    LiquidGlassSegment(id: Filter.approved, title: "Approved", systemImage: "checkmark")
])

// Your own labels: `isSelected` is nil on iOS 26 (the system picker styles selection)
LiquidGlassSegmentedControl(selection: $tab, ids: tabs) { tab, isSelected in
    Text(tab.title).foregroundStyle(isSelected == true ? .primary : .secondary)
}

Toggle("Clock-in reminders", isOn: $reminders)
    .liquidGlassToggleStyle()                     // onColor: green unless given

LiquidGlassSlider(value: $hours, in: 0...12, step: 0.5)
    .tint(.orange)
```

- iOS 26: the system segmented `Picker`, `.switch` toggle and `Slider` (they have the lens already).
  Below it, all three use one shared lens (`LensGlass`, also the tab bar's): clear, a bright edge band,
  a white rim and a shadow, drawn once into a bitmap with no blur view.
- Segmented control: pressing swells the thumb into a lens wider and taller than the track that
  follows the finger and magnifies the segments under it (the one under it fades, so the lens needs
  no fill), with a tick per segment; letting go selects. VoiceOver: one button per segment.
- Switch: 64 × 28 track, 38 × 24 knob. Pressing turns the knob into a lens 1.45× its size; dragging
  slides it and the track's colour follows; letting go settles past halfway; a tap toggles.
  `LiquidGlassToggleStyle` forces it on every version.
- Slider: a 6 pt track filled with the tint up to the knob; the knob becomes a lens while dragged.
  A drag anywhere moves the value by the finger's movement (not to the finger); `step` snaps, with a
  tick per step. VoiceOver can adjust it.
- Layout maths in `LiquidGlassSegmentLayout`, `LiquidGlassSwitchLayout`, `LiquidGlassSliderLayout`
  (unit tested). The switch and slider lenses don't magnify what's under them.

### Navigation bar — `LiquidGlassNavigationBar` and `.liquidGlassToolbarButton()`

```swift
// Once at launch:
LiquidGlassNavigationBar.applyAppearance()

// Each toolbar button:
.toolbar {
    ToolbarItem(placement: .cancellationAction) {
        Button("Cancel") { dismiss() }
            .liquidGlassToolbarButton()                       // glass capsule
    }
    ToolbarItem(placement: .topBarTrailing) {
        Button { add() } label: { Image(systemName: "plus") }
            .liquidGlassToolbarButton(shape: .circle)         // glass circle
    }
}
```

- iOS 26: nothing changes (the system bar is already like this). Below it, on
  `UINavigationBar.appearance()` (every bar, sheets included):
  - content at the top: no bar background;
  - content scrolled under: a wash of the background colour (white / black), 94 % at the top of the
    screen fading to 0 at the bar's bottom edge, instead of a solid bar with a hairline. UIKit
    switches between the two (scroll-edge vs standard appearance) and cross-fades them;
  - back button: a static glass circle (36 pt) with the chevron, no title. It's an image, so no blur
    or press glow.
- Toolbar buttons: SwiftUI draws them, so UIKit's appearance can't reach them; each gets the glass
  button style with `.liquidGlassToolbarButton(_:shape:)`.
- No backdrop blur under the bar (the wash only): adding views into `UINavigationBar` is fragile, and
  appearances can't hold a fading blur. Adjacent toolbar buttons aren't joined into one capsule.

### Lists — iOS 26's inset grouped list

```swift
List {
    LiquidGlassSection(adjustsRows: false) { profileCard }     // rows with their own insets
    LiquidGlassSection { rows } header: { Text("General") }
    LiquidGlassSection(header: Text("Account")) { rows }
}
.liquidGlassListStyle()
```

- iOS 26: the system `.insetGrouped` list and plain `Section`s.
- Below it: `.insetGrouped` with iOS 26's numbers (`LiquidGlassListLayout`, measured from iOS 26 vs
  iOS 18 screenshots): 16 pt side margin (iOS 17+), 52 pt minimum row height, and in each
  `LiquidGlassSection` a row background with 26 pt corners at the section ends and iOS 26's row spacing:
  16 pt side insets, 0 pt top / bottom insets plus 15 pt padding inside the row (icon rows 44 → 62 pt,
  text rows 52 pt). iOS 18 ignores vertical `listRowInsets` and grows its own default insets around
  padded content, but adds nothing when the vertical insets are 0. The rows are found with
  `_VariadicView` (ForEach and `if` resolved), so each knows if it's first or last.
- The section sets `listRowBackground` on its rows: don't set one yourself inside it (keep a section of
  clear rows a plain `Section`). Rows with their own `listRowInsets` keep them on iOS 26 too, so give
  their section `adjustsRows: false` (corners only).

### Screen modifiers — `safeAreaBar` and the zoom transition

```swift
list.liquidGlassSafeAreaBar(edge: .bottom) { submitBar }       // iOS 26 safeAreaBar; safeAreaInset below
addButton.liquidGlassTransitionSource(id: "new", in: ns)       // where the zoom starts
newScreen.liquidGlassZoomTransition(sourceID: "new", in: ns)   // iOS 18+ zoom; nothing below
```

The transition source on iOS 18–25 marks a clear capsule behind the view instead of the view itself,
because the system clips a source to its frame (that cut zoomed glass buttons square).

### Leading title item — `LiquidGlassLeadingTitle`

```swift
.toolbar { LiquidGlassLeadingTitle { ProfileHeader() } }
.toolbarRole(.editor)
```

iOS 26 puts a `.principal` item at the bar's leading edge under `.toolbarRole(.editor)`; iOS 16–25 keep
it centred. This item is `.principal` on iOS 26 and the leading slot below it, plus an empty principal
item there so the screen's navigation title doesn't show in the middle (the title still names the back
button). Used by the Home dashboard's greeting header.

### `LiquidGlassScrollEdge` — bottom scroll-edge blur

```swift
LiquidGlassScrollEdge(height: LiquidGlassTabBarLayout.barHeight + 28)   // behind the bar
```

A blur and background wash that fade in toward the screen's bottom edge, like iOS 26. On iOS 26 it
draws nothing (keeps its height): the system scroll edge effect does it.

## In the OneHR app

- `App/Sources/MainTabContainer.swift` — the iPhone tabs are a `LiquidGlassTabView` (Home, Tasks,
  Chat, Settings; Services as the search tab): the system tab bar on iOS 26, the glass bar below it.
- There is no `.backport` layer: every feature depends on the kit and calls it directly. The old
  wrappers map as `glassEffect` → `liquidGlassEffect`, `glassSheetBackground` →
  `liquidGlassSheetBackground`, `glassToolbarButton(isIcon: true)` → `liquidGlassToolbarButton(shape:
  .circle)`, `glassButtonStyle` / `glassProminentButtonStyle` → `liquidGlassButtonStyle()` /
  `(.prominent)`, `glassToggleStyle` → `liquidGlassToggleStyle`, `glassAlert` → `liquidGlassAlert`,
  `safeAreaBar` → `liquidGlassSafeAreaBar`, `matchedTransitionSource` / `zoom` →
  `liquidGlassTransitionSource` / `liquidGlassZoomTransition`.
- `.liquidGlassSheetBackground(opaqueColor:)`: applied to every
  app sheet except the photo / file pickers: the partial-height ones (`BottomContentSheet` /
  `.bottomSheet`, `BottomListSheet`, `RoomActionsSheet`, `DatePickerSheet`, `TimePickerWheelSheet`)
  float as glass; their own opaque fills were removed (`RoomActionsSheet` / `BottomListSheet` pass
  their old colour as the full-height colour). The form sheets open at full height, so they look as
  before. New partial-height sheets: add `.liquidGlassSheetBackground()` and don't fill the root.
- Navigation bar: `AppDelegate` calls `LiquidGlassNavigationBar.applyAppearance()`. Toolbar buttons
  use `.liquidGlassToolbarButton(shape: .circle)` / `.liquidGlassToolbarButton()`: circles for the + / bell / filter icons,
  capsules for Cancel / Done / Add / Edit (the form sheets, Leave, Tasks, the PIN prompt, the profile
  sections' `PEditButton`, which lost its own padding). Principal views, the mood emoji and
  `AuthBackButton` keep their own look.
- Menus: Shared's `GlassMenu` wraps `LiquidGlassMenu`; the app's five menus use it (the ⋯ menus on
  the Experience, Emergency, Education and Dependents cards, and the Leave filter in the toolbar).
- Lens controls: `SegmentedPicker` and `SegmentedPickerV1` (9 screens) use
  `LiquidGlassSegmentedControl(selection:ids:label:)` with their `AppText` labels (selected / not
  selected colours below iOS 26; the appearance proxy still styles the iOS 26 system picker). Toggles
  use `.liquidGlassToggleStyle(onColor:)` in place of `.tint` (`SettingsToggleRow`, the four
  profile forms, anonymous feedback). The goal weight slider is Shared's `GlassSlider`.
- Alerts: `.liquidGlassAlert(…)` / `.liquidGlassConfirmationDialog(…)`. Switched: session expired (`RootView`), clock-in error (`ClockVerificationView`),
  biometric error, the device sessions confirm and error alerts, switch account (`LockScreenView`) and
  the chat attach dialog (`ComposeBarView`). The `CustomAlert` package alerts (`simpleAlert`,
  unsaved changes, loading alert, Attendance / AttachmentView) are unchanged.
- `.liquidGlassButtonStyle()` / `(.prominent)` (date and time sheets, form submit bar, action bar) and `BottomSheetHeader`'s close button
  (`shape: .circle`). `AppButton` and `AppButton.iconCircle` in glass mode use
  `.buttonStyle(.liquidGlassEffect(…))` (`useGlass: false` keeps the classic fill).
- Lists: every `.insetGrouped` list in the app uses `.liquidGlassListStyle()` + `LiquidGlassSection`
  (Settings and its sub-screens, Profile, the employee dashboard). Sections of clear rows (the
  Biometrics / Contact Support hero, the profile segmented picker, Quick Actions) stay plain `Section`s;
  card and key-value sections (profile card, `KeyValueSectionView`, the timeline, the dashboard cards)
  use `adjustsRows: false`.
- Test page: Settings › Developer › Liquid Glass Test (`LiquidGlassDemoView`, Debug only).
- New source files in this package need `tuist generate --path OneHR --no-open`, with Xcode quit.

## Next

- Alerts: not yet compared with iOS 26 recordings (text alignment, button colours, dimming, springs
  are first guesses in `LiquidGlassAlertLook`); the keyboard with an alert text field and rotation
  while open aren't checked. The `CustomAlert` alerts could move to the glass alert.
- Menus: rotating with a menu open leaves it where the button was. A row whose label is plain `Text`
  has no icon column, so it doesn't line up with `Label` rows (the Leave filter's checkmark row).
- Container: content inside it that should sit *behind* the glass is now in front of it; the merged
  shadow is each shape's shadow combined, not the merged outline's; morph sources are the nearest
  glass, with no way yet to name a different one.
- The app's bar doesn't hide on pushed screens that ask for the tab bar hidden.
- Per-tab accessibility identifiers for UI tests.

### Comparing custom and system glass

Only an iOS 26 simulator? Force the custom renderer to see what iOS 16–25 users get:

```swift
SomeScreen().liquidGlassRendering(.custom)
```

## Trying it

Run the [example app](#example-app). Or open `Package.swift` in Xcode, pick an iOS simulator, and open
`Sources/LiquidGlassKit/Demo/LiquidGlassDemoView.swift`: its previews show every variant in light and
dark mode, with a Custom / System switch. Run the tests with ⌘U (scheme `LiquidGlassKit`).

## Tuning

All the numbers live in `GlassAppearance.resolve(for:colorScheme:increasedContrast:reduceTransparency:)`.

## Known limits

- The partial blur uses a paused `UIViewPropertyAnimator`; it is set up again when the app returns
  from the background.
- Interactive glass uses a simultaneous `DragGesture`. Check that scrolling still works when you put
  interactive glass inside a `ScrollView`.
- Blended glass edges come from a cut blur: corners sharper than the blur get slightly rounded where
  shapes blend.

## Performance (below iOS 26)

The custom glass is built to cost as little as possible on the oldest devices that run it:

- **Static glass for buttons.** Glass buttons (`LiquidGlassButtonStyle`, `LiquidGlassEffectButtonStyle`)
  draw a frosted fill instead of a live blur. Use `LiquidGlass.liveBlur(_:)` to choose either way;
  `.liquidGlassEffect` blurs by default.
- **No masks.** Capsules, circles, rounded rectangles and the inset sheet are rounded by UIKit
  (the blur) or inside their own bitmap (the surface). Only other outlines use a SwiftUI clip.
- **Cached shadows.** Shadows are drawn once per corner radius and stretched (`GlassShadowImage`),
  so resizing glass (tab bar minimize, sheet detents, presses) never re-blurs anything. Sheets cast none.
- **Cheap watchers.** The tab bar's scroll watcher searches the view tree only when the screen on show
  changes; the button touch watcher installs once per window.

Measured on the iOS 18.6 simulator (iPhone 16 Pro), before → after:

| | Before | After |
|---|---|---|
| Lock screen keypad: live blurs | 11 | 0 |
| Lock screen keypad: masked layers | 6 | 0 |
| Lock screen keypad: offscreen GPU bitmaps | 22 | 11 |
| Home: masked layers | 2 | 1 (the scroll-edge fade) |
| Tab bar minimize loop: app CPU | 0.85 s | 0.66–0.74 s |
| Tab bar minimize loop: render server CPU | 1.11 s | 0.59–0.70 s |
| Idle app CPU per 10 s | 0.06 s | 0.01 s |
