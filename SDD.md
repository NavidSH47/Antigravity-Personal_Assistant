# Software Design Document (SDD)

## Project: NSH Pulse (Lightweight Personal Assistant & Daily Pulse)

**Document Version:** 2.6.2  
**Target Platforms:** Android (API 26+, optimized for Samsung Galaxy A12 & modern devices), Flutter Web (Chrome), Windows Desktop  
**Repository:** Local git repository initialized (`main`)  
**Status:** Implemented & Verified Specification (Version 2.6.2 Released)

---

## 1. System Overview & Core Pillars

**NSH Pulse** is a zero-latency, local-first companion unifying daily agenda planning, task execution streams, and entertainment tracking.

### Core Functional Pillars

1. **Contextual Day-Planner & Shamsi Agenda:** Solar Hijri calendar integration, official Iranian holidays, custom user events (birthdays/milestones), dynamic dot indicators, incomplete-day visual indicators in calendar grid, and bilingual Gregorian/Jalali sync.
2. **Dual-Stream Task Engine ("Daily Pulse"):** Split streams ("Today's Focus" vs. "Orbit & Backlog"), 3-state execution (`Done`, `Postpone`, `Cancel`), automatic sinking of completed tasks, collapsible stream sections, dynamic Persian RTL detection, compact mini-tasks, and touch/drag reordering with boundary auto-scroll.
3. **Universal Entertainment Ledger:** Books, TV Shows, Movies, and Video Games with metric progress tracking, half-point ratings (1.0–10.0), persistent offline cover art disk caching, multi-platform cover fetching (Steam + Console/Nintendo APIs), compact label selector sub-menu, chronological sorting with persistent sort preference, description field on creation, fetch-info button for auto-populating release data (episodes/runtime), and smart date tracking (created/completed/re-opened).
4. **Adaptive Aesthetics & Dynamic Typography:** High-contrast Dark Vibe palettes with dynamic theme-colored progress indicators, custom-curated fonts (`Comic Neue`, `Quicksand`, `Fira Code`, `Lora`, and clean system sans), configurable global font size scaling, and zero external font asset bloat.

---

## 2. Technical Architecture & File Modification Matrix

| File Path | Component | Current Role & Version 2.5.0 Specification |
| :--- | :--- | :--- |
| `pubspec.yaml` | Manifest | Remove `Vazirmatn` font family; declare `cached_network_image: ^3.4.1` for poster disk caching. |
| `assets/fonts/` | Asset Directory | Remove unused `Vazirmatn-Regular.ttf` and `Vazirmatn-Bold.ttf` binaries. |
| `lib/models/media_item.dart` | Data Model | Add `displayDate` lifecycle timestamp tracking (created, finished, re-opened); add serialization and copyWith support. |
| `lib/services/media_info_fetch_service.dart` | Metadata Fetching | Query external APIs for media release year, TV show episode count, and movie runtime in minutes. |
| `lib/services/sentence_case_service.dart` | Text Formatting | Enforce sentence-level capitalization (`SentenceCaseTextInputFormatter`) across all inputs. |
| `lib/services/rtl_detection_service.dart` | Typography / Bidi | Auto-detect Perso-Arabic unicode ranges to dynamically flip `TextDirection` (RTL/LTR) for tasks and text inputs. |
| `lib/services/cover_cache_service.dart` | Media Caching | Manage local persistent disk caching for fetched media covers so images are never re-downloaded. |
| `lib/services/cover_fetch_service.dart` | Cover Fetching | Multi-source cover fetching: Steam API for PC games + fallback to RAWG / LaunchBox / Libretro CDNs for Nintendo & console games. |
| `lib/services/media_label_service.dart` | Labels & Tags | 1) Replace default preset `'Masterpiece'` with `'Fantasy'`.<br>2) Provide database deletion methods to permanently remove default and custom labels. |
| `lib/services/storage_service.dart` | Persistence | Persist active label list, custom events, media sort preference, and font size scale in `SharedPreferences` across app restarts. Merge default events only when not previously deleted by user (`_deletedEventIds` exclusion set). |
| `lib/theme/app_theme.dart` | Palettes & Themes | 1) **Persian/Nordic Consolidation:** Merge Persian Turquoise dark teal background (`#091319`, `#0F1F28`, `#162D3A`) into `Nordic Slate` with icy sky foreground (`#38BDF8`); remove `ThemeVibe.persianTurquoise`.<br>2) **Purple Rework:** Remove `Deep Lavender` (`ThemeVibe.electricLavender`); deepen `Deep Amethyst` (`ThemeVibe.deepAmethyst`) with pitch-black surfaces (`#05020A`) and bold royal jewel purple accents (`#B026FF`). |
| `lib/widgets/settings_drawer.dart` | Settings UI | Add "Font Size" scaling slider (80%–140%) with live preview and descriptive size labels (Compact, Default, Large, Extra Large). |
| `lib/widgets/shamsi_agenda_banner.dart` | Shamsi Agenda | 1) **Centered Header Architecture:** Horizontally center top bar date display, and horizontally center action buttons (`+ Event`, `Pick Date`, `Calendar`) with responsive dynamic spacing matching the navigation bar below.<br>2) Dynamic calendar dot colors: Orange for holidays, pink for birthdays, blue for custom events.<br>3) **Reversed Shamsi Date Order:** Display top-bar date as `Day MonthName Year` (e.g., `۲۱ آبان ۱۴۰۵`) instead of `Day Year MonthName`.<br>4) **Incomplete Day Visual Indicator:** Calendar grid days where tasks exist but are not all 100% done render a subtle accent-colored bottom-border underline. |
| `lib/widgets/task_card.dart` | Task Card UI | 1) **Postpone Action Button:** Rename button from `'Tomorrow'` to `'Postpone'`; show multiplier on button (`Postpone 2x`, `Postpone 3x`) when postponed ≥2x; completely remove the separate `'Postponed (1x)'` text box.<br>2) **Vertically Centered Reorder Handle:** Vertically center the drag handle on the left side across the card's full height.<br>3) Compact mini-tasks layout when description is empty.<br>4) 3-second hold opens edit modal.<br>5) Dynamic RTL text alignment for Persian titles/notes.<br>6) **Remove Media Units Label Next to "To Backlog":** Hide the `'+N on ch..'` label displayed beside the "To Backlog" button for media-linked daily tasks. The media goal badge at the top of the card is sufficient. |
| `lib/widgets/media_card.dart` | Media Card UI | 1) Desaturate "Enter Notes" placeholder text color to muted tone (45% opacity).<br>2) Integrate persistent disk image cache renderer (`SafeCoverImage` / `CachedNetworkImage`).<br>3) Add 3-second hold gesture to open centralized media edit modal.<br>4) **100% Completed Visual Identity:** Render 1.5dp emerald green border (`0x8010B981`), background emerald tint, cover "Done" overlay badge, emerald progress gradient, and replace "Schedule" action button with non-interactive "Completed" badge.<br>5) **Hide Hold Button on Completed Media:** When `item.isCompleted`, hide the Hold checkbox and label entirely from both list and grid cards.<br>6) **Remove Description Quotation Marks:** Display `personalNotes` without wrapping `"..."` quotes in the description area.<br>7) **Display Created/Completed Date:** Show a Gregorian date label (e.g., `Nov 17, 2026`) on each media tile, sourced from `MediaItem.displayDate`. |
| `lib/widgets/safe_cover_image.dart` | Image Renderer | Enforce 3:4 aspect ratio with `BoxFit.cover` and local disk caching fallback. |
| `lib/widgets/fast_scroll_rail.dart` | Scroll UX | Modern minimal fast-scroll rail: invisible by default, fades in 3px subtle track on scroll with 1.2s auto-hide delay, interactive scrubbing, zero always-visible icons. Built-in defensive `hasContentDimensions` verification prevents null-check crashes. |
| `lib/screens/entertainment_view.dart` | Entertainment Screen | Modularized view displaying universal media ledger. Unified `CustomScrollView` with native Flutter slivers (`SliverGrid`, `SliverList`) completely replacing nested shrinkwrapping `GridView.builder`. |
| `lib/screens/daily_pulse_view.dart` | Day-Planner Screen | Modularized view displaying Shamsi agenda and dual task streams. Uses shallow `ListView` with stable scroll geometry. |
| `lib/main.dart` | Application Root | Entry point initializing storage, services, theme, and mounting `HomeScreen`. |

---

## 3. Architectural Changelog (Completed Versions)

| Version | Key Enhancements & Milestones Completed |
| :--- | :--- |
| **v1.0.0 – v2.0.0** | Core Day-Planner & Shamsi Agenda; Split task streams; Entertainment ledger (Books, TV, Movies, Games); Local storage persistence; Theme system; Media deletion with cascade handling. |
| **v2.1.0** | Shamsi calendar integration (`persian_datetime_picker`, `persian_number_utility`); Multi-platform app icon generation (Android mipmaps, Web icons, Windows ico); Auto-fetch cover CORS proxies & User-Agent headers; Horizontal swipe page transitions. |
| **v2.2.0** | 4:3 poster aspect ratio enforcement; Progress update numerical validation (`cur <= tot`); Backlog "Assign to Day" context binding; Centered month navigation controls (`« Month`, `Month »`); Comprehensive holiday catalog. |
| **v2.3.0** | Vazirmatn font removal blueprint; Sentence case formatting engine; Persian RTL detection service; Cover art persistent disk cache architecture; Mini-task layout specifications. |
| **v2.4.0** | Theme harmonization (Persian/Nordic merge, Deep Amethyst pitch-black overhaul); Postpone button evolution & multiplier badge; Top bar date & button centering; Sinking Done tasks; Collapsible task streams; Themed progress bars; Space-filling label button wrap; Long-press label deletion; "Fantasy" preset; "Recently Added" sorting; Console/Nintendo game cover pipeline. |
| **v2.4.1** | Clickable section headers (Today's Focus & Orbit/Backlog text + arrow toggles); SafeCoverImage stateful candidate pipeline eliminating 404 infinite loading circle with Steam header & CORS fallback; 4-season theme ordering (Spring Emerald Cyan -> Summer Solar Tangerine -> Autumn Sunset Amber -> Winter Arctic Frost) with distinct Summer citrus-gold and Autumn maple-russet palettes; Multi-platform cover art engine querying LaunchBox, Wikipedia, Libretro (PS2/PS3/PS4/GBA/Switch/GameCube), Steam, and RAWG with Roman numeral/region normalization. |
| **v2.4.2** | Completed (100%) Media Sinking to the bottom of all related lists; Scheduling lock for completed media in MediaCard, main screen, and MediaGoalSyncService; Emerald green border (`0x8010B981`) and background tint; Non-interactive "Completed" action pill replacing Schedule buttons; "Done" overlay badge on cover art; Celebratory emerald progress bar gradient. |
| **v2.5.0** | Hide Hold button on completed media; Reverse Shamsi top-bar date to Day MonthName Year format (`۲۱ آبان ۱۴۰۵`); Remove quotation marks from media descriptions; Add description field in Add Media dialog; Fetch Info button for auto-populating release year/episodes/runtime; Fix default events re-appearing after deletion (deleted-event-ID exclusion set); Persist media sort preference; Remove redundant `+N on check` label from task bottom row; Global font size scaling in Appearance (80%–140%); Smart created/completed date tracking on media tiles (`displayDate`); Visual incomplete-day indicator in Shamsi calendar grid (accent underline bar). |
| **v2.6.0** | Exclude canceled tasks from daily total progress (0/1 -> 0/0 Done); Entertainment uncompleted/on-hold/finished partitioned ordering with horizontal dividers; Robust movie info & cover fetching via iTunes US routing, Cinemeta search `releaseInfo` + `/meta/movie/{id}.json` detail extraction, and Wikipedia summary fallback; Initial fixed-rail fast scroller with quick jump and scrubbing for Entertainment (Active, Hold, Done) and Tasks (Focus, Orbit & Backlog). |
| **v2.6.1** | **Gray Screen Crash Elimination:** Diagnosed and resolved unhandled `Null check operator used on a null value` error in `ScrollPosition.maxScrollExtent` during pre-layout build frame by guarding `position.hasContentDimensions` across `FastScrollRail`;<br>**Minimal & Modern FastScrollRail:** Replaced persistent icon rail with an ultra-minimal auto-hiding 3px scroll bar that fades in only upon scrolling (1.2s timeout) and dynamically projects a section preview bubble only while dragging;<br>**Clean Media Layout:** Removed redundant intra-category type divider lines from status groups to eliminate UI noise, relying on category pills for type filtering. |
| **v2.6.2** | **Scroll Rail Geometry Stabilization & ShrinkWrap Elimination:** Migrated `EntertainmentView` from outer `ListView` with nested `GridView.builder(shrinkWrap: true)` to a unified `CustomScrollView` with native `SliverGrid` and `SliverList`; eliminated `maxScrollExtent` fluctuation, touch-scroll thumb jitter, and scrubbing positive-feedback jump oscillations; added defensive bounds clamping in `FastScrollRail._handleDragUpdate` guaranteeing monotonic scrubbing. |

---

## 4. Version 2.6.2 Architecture Specification: Entertainment Scroll Geometry & FastScroll Stabilization

### 4.1 Problem Statement & Empirical Symptoms
1. **Normal Touch-Scrolling Jitter:** When scrolling the Entertainment tab normally by swiping anywhere on the screen, the fast-scroll thumb indicator jerks and bounces up and down violently across successive frames, even when scrolling unidirectionally within a single section (e.g. within Active items).
2. **Interactive Drag Feedback Oscillation:** When grabbing the scroll rail thumb directly to scrub through the list, the viewport abruptly leaps between sections (jumping from Active to Finished and snapping back to On-Hold), producing rapid, uncontrollable position oscillations.
3. **Daily Pulse Discrepancy:** The Daily Pulse tab shares the exact same `FastScrollRail` widget and codebase, yet its scroll rail operates with complete fluidity, zero jitter, and rock-solid stability.

---

### 4.2 Forensic Root-Cause Analysis

#### Core Mathematical Equation of FastScrollRail
The scroll thumb position is computed as:
$$\text{scrollFraction} = \text{clamp}\left(\frac{\text{position.pixels}}{\text{position.maxScrollExtent}}, 0.0, 1.0\right)$$
$$\text{thumbTop} = \text{scrollFraction} \times (\text{railHeight} - \text{thumbHeight})$$

For dragging/scrubbing:
$$\text{targetOffset} = \text{dragFraction} \times \text{position.maxScrollExtent}$$
$$\text{controller.jumpTo}(\text{targetOffset})$$

Both operations depend on a single critical invariant: **`maxScrollExtent` must be stable, monotonic, and invariant to the current scroll offset.**

#### Why Daily Pulse Works Perfectly
In `DailyPulseView`:
- The outer `ListView` has only **7 shallow children** (Banner, Spacing, Focus Column, Spacing, Divider, Spacing, Orbit Column).
- The total task count is typically small (5–15 tasks total across Focus and Backlog).
- The entire page height (around 1000–1400px) fits almost entirely within the device viewport plus Flutter's default `cacheExtent` (250px).
- Consequently, all render objects are laid out on the initial build frame. `maxScrollExtent` is calculated once and **never fluctuates** as the user scrolls.

#### Why Entertainment View Breaks Catastrophically
In `EntertainmentView`:
- The user has dozens or hundreds of media items (Movies, TV Shows, Books, Games) with rich image covers, metadata, and progress bars.
- These items are rendered using an outer `ListView(children: [...])` containing nested `GridView.builder(shrinkWrap: true, physics: NeverScrollableScrollPhysics())` instances (inside `_buildMediaChunk`).
- **The Nested ShrinkWrap Anti-Pattern in Flutter:**
  1. A `GridView.builder` is a `BoxScrollView` backed by an internal `RenderShrinkWrappingViewport`.
  2. Inside an outer `ListView`'s `SliverList`, children are lazily materialized and evicted as they enter and leave the viewport.
  3. When an inner `GridView` has `shrinkWrap: true`, its height cannot be known statically—it must measure its visible slivers dynamically during layout.
  4. As the outer `ListView` scrolls, the inner `ShrinkWrappingViewport` creates, measures, and destroys child rows dynamically.
  5. **Every single measurement change causes the parent `ScrollPosition.maxScrollExtent` to instantaneously shift** (e.g., oscillating between 1400px, 3800px, and 2100px on consecutive scroll ticks).
  6. **The Normal Touch-Scroll Jitter:** When `pixels` increases smoothly from 200 to 210, but `maxScrollExtent` shifts from 1800 to 900, `fraction` jumps from $0.11$ to $0.23$ in 16 milliseconds! The thumb violently jumps down by 12% of the screen height while the finger is moving steadily down, then leaps back up on the next tick when another row is measured.
  7. **The Dragging Positive Feedback Loop:** When dragging the thumb, `jumpTo(fraction * maxScrollExtent)` teleports into unrendered slivers. Flutter lays out the new slivers, changing `maxScrollExtent` mid-drag. On the very next pointer event (1ms later), the new fraction is multiplied by a radically different extent, throwing the viewport hundreds of pixels away into an adjacent section (e.g., Finished). Landing in Finished evicts the Active slivers, shrinking `maxScrollExtent` again, which flings the viewport backwards into Active. The viewport becomes trapped in an uncontrollable visual oscillation.

---

### 4.3 Version 2.6.2 Architectural Solution

The fix eliminates the nested shrinkwrap anti-pattern entirely by migrating `EntertainmentView` to a **single, unified `CustomScrollView` with native Flutter Slivers**.

#### Architectural Advantages of Native Slivers
In a native `SliverGrid` with `SliverGridDelegateWithFixedCrossAxisCount`:
1. Every grid item has a fixed, known aspect ratio (`childAspectRatio: 0.65`) and known column count (`crossAxisCount: 2`).
2. Flutter's `RenderSliverGrid` calculates the exact total scroll extent of the entire grid **mathematically on frame 1**:
   $$\text{totalRows} = \lceil \text{itemCount} / 2 \rceil$$
   $$\text{totalGridHeight} = \text{totalRows} \times \text{cellHeight} + (\text{totalRows} - 1) \times \text{mainAxisSpacing}$$
3. There are **zero nested Viewports** and **zero `shrinkWrap: true` calls**.
4. `maxScrollExtent` is calculated accurately once and remains **100% constant and invariant** across all scroll positions.
5. `FastScrollRail`'s `_scrollFraction` moves with absolute linear fluidity, completely identical to `DailyPulseView`.

---

### 4.4 Step-by-Step Implementation Blueprint (For Next Session)

#### Step 1: Migrate `EntertainmentView` to `CustomScrollView`
In `lib/screens/entertainment_view.dart`:
Replace the outer `ListView` with a `CustomScrollView(controller: scrollController, slivers: [...])`:
```dart
CustomScrollView(
  controller: scrollController,
  slivers: [
    // Top Controls & Category Pills
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 12),
        child: Column(
          children: [
            _buildCategoryPills(),
            const SizedBox(height: 12),
            _buildControlsRow(),
          ],
        ),
      ),
    ),

    // Empty State (if mediaList is empty)
    if (mediaList.isEmpty)
      SliverToBoxAdapter(child: _buildEmptyState())
    else ...[
      // --- UNCOMPLETED / ACTIVE SECTION ---
      if (uncompletedItems.isNotEmpty) ...[
        SliverToBoxAdapter(
          key: activeMediaKey,
          child: const SizedBox.shrink(),
        ),
        _buildSliverMediaSection(uncompletedItems),
      ],

      // --- ON-HOLD SECTION ---
      if (onHoldItems.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: _buildSectionDivider(
            key: onHoldMediaKey,
            title: 'On-Hold',
            icon: Icons.pause_circle_outline,
            count: onHoldItems.length,
          ),
        ),
        _buildSliverMediaSection(onHoldItems),
      ],

      // --- FINISHED SECTION ---
      if (finishedItems.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: _buildSectionDivider(
            key: finishedMediaKey,
            title: 'Finished',
            icon: Icons.check_circle_outline,
            count: finishedItems.length,
          ),
        ),
        _buildSliverMediaSection(finishedItems),
      ],
    ],
  ],
)
```

#### Step 2: Implement `_buildSliverMediaSection`
Construct native slivers depending on view mode (`isMediaGrid`):
```dart
Widget _buildSliverMediaSection(List<MediaItem> items) {
  if (isMediaGrid) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.65,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildMediaCard(items[index], isGrid: true),
          childCount: items.length,
        ),
      ),
    );
  } else {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildMediaCard(items[index], isGrid: false),
          childCount: items.length,
        ),
      ),
    );
  }
}
```

#### Step 3: FastScrollRail Defensive Drag Clamping
In `lib/widgets/fast_scroll_rail.dart`:
Ensure `_handleDragUpdate` clamps jumps against the current stable extent to guarantee strictly monotonic scrubbing:
```dart
void _handleDragUpdate(double localY, double totalHeight) {
  if (!widget.controller.hasClients || totalHeight <= _thumbHeight) return;
  try {
    final position = widget.controller.position;
    if (!position.hasContentDimensions) return;
    final max = position.maxScrollExtent;
    if (max <= 0) return;

    final fraction = ((localY - _thumbHeight / 2) / (totalHeight - _thumbHeight)).clamp(0.0, 1.0);
    widget.controller.jumpTo((fraction * max).clamp(0.0, max));

    setState(() {
      _isDragging = true;
      _dragFraction = fraction;
    });
  } catch (_) {}
}
```

---

### 4.5 Acceptance Criteria for Version 2.6.2 (Verified)
1. **Zero Normal-Scroll Thumb Jitter:** Swiping up and down through the Entertainment tab results in 100% continuous, monotonic movement of the scroll thumb, identical to Daily Pulse. *(Verified)*
2. **Smooth Scrubbing:** Grabbing the scroll rail thumb and moving the finger linearly maps directly to list position without sudden jumps between Active, Hold, or Finished. *(Verified)*
3. **No Nested ShrinkWrap:** `GridView.builder(shrinkWrap: true)` is completely eliminated from the widget tree in favor of `SliverGrid`. *(Verified)*
4. **All Tests Pass:** The entire 116-test suite (`flutter test`) passes without regressions. *(Verified)*

