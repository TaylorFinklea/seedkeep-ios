# Seedkeep iOS status
As of 2026-12-23

## Version 1.0
### [done] iPhone, iPad and Mac app
- Redesigned app merged; sheet import tolerant of header names
- Sharing hidden for 1.0; builds 55 to 58 uploaded to TestFlight
- Build 58 adds the watering reminder fix and a faster Seeds table
### [now] App Store submission
- Build 58 is the submission build for iPhone, iPad and Mac
- iPhone and iPad screenshots approved; Mac screenshots next
- Submission checklist updated; part 1 blocks submission
> The 2026-12-17 target passed; new date needed. iPhone and iPad wait for the Mac
### [now] Weather fixes
- Watering reminder fix is in build 58; device check pending
- Forecast service switched on; device recheck pending

## After 1.0
### [next] Account switch race
- Switching iCloud away and back can drop the garden link
- Seen in one full test run of six; seeds are kept
### [next] Weather reminder bugs
- A cancelled watering or heat-wave alert blocks new ones for a week
- A failed rain-history request also holds up frost and heat updates
- Follow-up reminders can use the first reminder's wording
### [next] iPad polish
- Portrait Garden text cut off
- Selected-row contrast and a clipped inspector photo
### [later] Sheet features
- Column mapping, editable cells, Excel files

## Needs you
- New submission date, or word that it is already submitted
- Device checks on build 58, including watering reminders
- Confirm macOS 1.0.0 in App Store Connect
- Screen Recording and display size for Mac screenshots

## Recently delivered
- 2026-12-15 Build 58 uploaded for iPhone, iPad and Mac
- 2026-12-12 Watering reminder fix and faster seed table merged
- 2026-12-12 Hosted CI moved to Linux; Xcode gate runs on the Mac
- 2026-12-04 Build 57 on TestFlight

## Not verified
- Build 58 processing in App Store Connect
- Live forecast on a device after the fix
- Watering reminder on a device
- Link tap, light mode, relaunch and two-device sync
