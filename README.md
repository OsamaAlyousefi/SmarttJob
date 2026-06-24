# SmartJob

A Flutter job-search app: browse jobs, track applications, and build/enhance
CVs with AI. AI calls fan out across multiple providers with automatic
fallback (Cerebras → Gemini → OpenRouter), so a single provider outage or
rate limit doesn't break the app.

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel)
- A Supabase project (for auth/data)
- At least one AI provider API key (see below)

### Setup
```bash
# 1. Install dependencies
flutter pub get

# 2. Create your .env from the template and fill in real values
cp .env.example .env
#   then edit .env with your own keys — it is gitignored and must NOT be committed

# 3. Run the app
flutter run            # add -d chrome for web, -d windows for desktop, etc.
```

### Environment variables
All keys live in `.env` (never committed). See [.env.example](.env.example)
for the full list. Where to get each:

| Variable | Purpose | Where to get it |
| --- | --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Backend (auth/data) | Supabase dashboard → Project Settings → API |
| `GEMINI_API_KEY` | AI (multimodal CV parsing) | https://aistudio.google.com/apikey |
| `CEREBRAS_API_KEY` | AI (fast, large free tier) | https://cloud.cerebras.ai |
| `OPENROUTER_API_KEY` | AI (many models) | https://openrouter.ai/keys |
| `ADZUNA_APP_ID`, `ADZUNA_APP_KEY` | Job search | https://developer.adzuna.com |
| `JOOBLE_API_KEY` | Job search | https://jooble.org/api/about |

### AI provider configuration
By default the AI service tries **Cerebras → Gemini → OpenRouter**. Optional
overrides in `.env`:
- `AI_PROVIDER=openrouter` — try OpenRouter **first** (uses `OPENROUTER_MODEL`).
- `OPENROUTER_MODEL=deepseek/deepseek-v4-flash` — model to lead the OpenRouter
  chain; falls back to the built-in free-tier models if it fails. (Note:
  DeepSeek v4 Flash is a reasoning model — fine for normal generations.)
- `OPENROUTER_SITE_URL` — sent as the `HTTP-Referer` header to OpenRouter.

Empty/unset values are simply skipped — the app degrades gracefully to
whatever providers are configured.

---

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
