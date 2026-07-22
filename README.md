# ReturnRun Watch Portfolio

ReturnRun is a SwiftUI Apple Watch guided-run app prototype for return-to-running and 5K race-readiness plans.

This is a public portfolio version. It demonstrates Apple Watch interaction design, HealthKit-ready workout flow, run-plan modeling, route summaries, haptic/audio coaching, and watch-first UI decisions without publishing personal training data or private device state.

The current build is intentionally focused:

- 8-week 5K return-to-running plan
- 24 selectable guided runs, 3 per week
- Pre-run breath work
- Warm-up walk
- Run/walk intervals
- Continuous easy runs
- Light pickup and race-rhythm sessions
- Race-day 5K guidance
- Optional easy jog/walk block
- Cooldown walk
- Post-run breath work
- Haptic cues at transitions
- Audible coaching at run start, segment transitions, pause/resume, and completion
- Persisted voice guidance toggle from the start and run screens
- Screen-filling watch layout with reduced outer padding and larger active-run timer
- Swipe-up active-run panels for coaching, heart rate, full live metrics, and interactive route map
- HealthKit-ready workout session manager
- Heart-rate display when HealthKit permission is granted
- Timer-only fallback if HealthKit permission is unavailable or denied
- Dismissible completion screen using Done, swipe up, or left-to-right swipe
- Completion summary with recorded route preview, distance, time, and average pace
- Tap-to-open interactive route map with a heart-rate intensity heat overlay
- On-device completion logs for each run plan
- Personal record designations per plan for first finish, distance, pace, and duration PRs

## What This Demonstrates

- watchOS app structure with SwiftUI views and state management
- Guided run plans with run/walk intervals, breath work, cooldowns, and race-prep sessions
- HealthKit-ready workout session management
- Timer-only fallback behavior when HealthKit is unavailable or denied
- Haptic and voice-guidance transitions
- Route summary concepts with MapKit and heart-rate intensity overlays
- Local completion logs and per-plan personal-record indicators

## Current Tooling Note

The project was generated with XcodeGen and includes an Xcode project at `ReturnRunWatch.xcodeproj`.

The project currently builds for the watchOS simulator with:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild \
  -project ReturnRunWatch.xcodeproj \
  -target ReturnRunWatch \
  -sdk watchsimulator \
  -destination 'generic/platform=watchOS Simulator' \
  build
```

The app has been exercised in the watchOS simulator through the Health Access prompt. Simulator privacy tooling does not support pre-granting HealthKit, so Health authorization and workout saving still need interactive/device validation.

## App Icon

The Watch app icon lives in `ReturnRunWatchApp/Resources/Assets.xcassets/AppIcon.appiconset`.

The source artwork copy is kept at `docs/branding/ReturnRun-app-icon-source.jpg`.

## Recommended Xcode Setup

1. Open `ReturnRunWatch.xcodeproj` in Xcode.
2. Select the `ReturnRunWatch` target and set the signing team if Xcode asks.
3. Confirm capabilities:
   - HealthKit
   - Workout Processing / Background Modes for workout sessions
4. Confirm these usage strings in the watch app `Info.plist`:
   - `NSHealthShareUsageDescription`: `ReturnRun reads heart rate during guided runs.`
   - `NSHealthUpdateUsageDescription`: `ReturnRun saves guided run workouts to Health.`
   - `NSLocationWhenInUseUsageDescription`: `ReturnRun records your route during guided outdoor runs.`
5. Confirm `WKWatchOnly` is enabled for the Watch-only app.
6. Run on Apple Watch Ultra.

## 5K Guided Plan

Total target: 8 weeks, 3 runs per week

1. Weeks 1-3: run/walk progression from 1-minute jogs to 2-minute runs.
2. Week 4: bridge into 20-22 minute continuous easy jogs.
3. Weeks 5-6: build to 30-32 minutes and introduce light steady work.
4. Week 7: race rehearsal with 35-40 minutes easy or relaxed 5K.
5. Week 8: taper, sharpen lightly, and race a 5K.

The app uses time, effort cues, haptics, and audible segment instructions during the run, then uses GPS to summarize the recorded route, distance, time, and average pace when the run completes. Tapping the route preview opens an interactive MapKit route view with pan/zoom and a color-coded heart-rate intensity overlay. Each completion is stored locally on the Watch by run plan, and the app marks first finishes plus distance, pace, and duration PRs against prior completions for that same plan.

## App Store Readiness Checklist

- Set a local signing team in Xcode before running on a physical device.
- Confirm HealthKit permissions on-device.
- Confirm timer-only fallback after denied/unavailable HealthKit permission.
- Test timers, plan selection, pause/resume, stop, and haptics on Apple Watch Ultra.
- Confirm audible coaching plays at start, segment transitions, pause/resume, and completion, and that the speaker toggle persists.
- Confirm the start, active-run, and completion screens use the full Apple Watch display without clipping around rounded edges.
- Confirm active-run swipe panels advance from coaching to HR, metrics, and pinch-to-zoom route map; swipe down should move back.
- Confirm the Run Complete screen exits with Done, swipe up, and left-to-right swipe.
- Confirm the Run Complete route preview, distance, time, and pace populate during outdoor GPS runs.
- Confirm tapping the route preview opens the interactive heart-rate heat map and supports pinch-to-zoom.
- Confirm completed runs appear under the selected plan's Completion Logs and PR labels appear only when a plan-level record is set.
- Confirm workouts save correctly to Health.
- Add display name, privacy nutrition labels, screenshots, and App Store copy.
- Set production bundle IDs, signing team, version, build number, and deployment target in Xcode.
- Archive from Xcode and upload through App Store Connect.
- Add plan editing only after the fixed 8-week plan works reliably.
