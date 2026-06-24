# SmartJob Redesign — Integration Guide

## File Structure

```
lib/
├── data/
│   └── mock_data.dart              ← Test data (replace with real repos later)
├── navigation/
│   └── app_router.dart             ← Routes + AppShell with bottom nav
├── presentation/
│   ├── screens/
│   │   ├── login_screen.dart       ← NEW dark split-layout login
│   │   ├── home_screen.dart        ← Job feed + JobCard + SortToggle
│   │   ├── job_detail_screen.dart  ← Job detail with apply CTA
│   │   ├── applications_screen.dart← Application tracker
│   │   ├── cv_builder_screen.dart  ← CV sections + progress ring
│   │   └── profile_screen.dart     ← Profile + settings rows
│   └── shared/
│       └── widgets/
│           ├── smart_job_ui.dart           ← Barrel export (import this)
│           ├── smart_job_field_input.dart   ← Text input with icon
│           ├── smart_job_primary_button.dart← Midnight primary button
│           ├── smart_job_outline_button.dart← Outlined button
│           ├── smart_job_text_button.dart   ← Text-only button
│           ├── smart_job_info_chip.dart     ← Small info chip
│           ├── smart_job_skill_tag.dart     ← Pill skill tag
│           ├── smart_job_save_button.dart   ← Bookmark toggle
│           ├── smart_job_match_indicator.dart← Score ring + skills
│           └── smart_job_status_pill.dart   ← Status badge
```

## How to Integrate

### Step 1: Copy widget files
Copy the `shared/widgets/` files into your project. Update the barrel
export (`smart_job_ui.dart`) to also re-export your EXISTING widgets
(SmartJobBackground, SmartJobPanel, SmartJobAvatar, etc.) by uncommenting
the lines at the top.

### Step 2: Copy screen files
Replace your existing screens with the new ones from `screens/`.

### Step 3: Wire navigation
In your `main.dart`, use the router:

```dart
import 'package:smart_job/navigation/app_router.dart';

MaterialApp(
  initialRoute: Routes.login,
  onGenerateRoute: onGenerateRoute,
);
```

### Step 4: Test with mock data
The screens use MockData by default. Once working, swap in your real
Supabase/Hive repositories.

## Fixes Applied (vs Claude Design output)
- ✅ Login: New dark split-layout (wide = side-by-side, narrow = stacked)
- ✅ SmartJobSaveButton: Saved = filled Icons.bookmark_rounded + sand color
- ✅ Border radii: All buttons/inputs → 22px per design tokens
- ✅ SmartJobMatchIndicator: Accepts double (0.0–1.0) + fromPercent() factory

## Not Included
- `cv_enhance_screen.dart` — This is a very large file (~600 lines).
  Copy it from the Claude Design conversation output. The code in the
  conversation is correct and ready to use.
