# Seedkeep iOS status
As of 2027-01-01

## Version 1.0
### [done] iPhone, iPad and Mac app
- Redesigned app merged; sheet import tolerant of header names
- Sharing hidden for 1.0; builds 55 to 58 uploaded to TestFlight
- Build 58 adds the watering reminder fix and a faster Seeds table
### [frozen] App Store submission
- Build 58 is the submission build for iPhone, iPad and Mac
- iPhone and iPad images approved. Mac images, submission and release paused
- Submission checklist updated; part 1 blocks submission
> All three platforms ship together when release work resumes
### [now] Weather fixes
- Watering reminder fix is in build 58; device check pending
- Forecast service switched on; device recheck pending

## Growing details
### [done] Edit growing details on existing seeds
- Save ten fields on an existing seed without changing its other details
- The editor was added after build 58

## After 1.0
### [next] Account switch race
- Switching iCloud can drop the garden link but keeps seeds (1 in 6 runs)
### [next] Weather reminder bugs
- A cancelled watering or heat-wave alert blocks new ones for a week
- A failed rain-history request also holds up frost and heat updates
- Follow-up reminders can use the first reminder's wording
### [next] iPad polish
- Clipped portrait Garden text, inspector photo and selected-row contrast
### [later] Sheet features
- Column mapping, editable cells, Excel files

## Needs you
- When release work resumes, check build 58 on devices including watering reminders
- Confirm macOS 1.0.0 in App Store Connect
- Screen Recording and display size for Mac screenshots

## Recently delivered
- 2026-12-28 Verified growing detail edits with synthetic data
- 2026-12-15 Build 58 uploaded for iPhone, iPad and Mac
- 2026-12-12 Watering reminder fix and faster seed table merged
- 2026-12-12 Hosted CI moved to Linux; Xcode gate runs on the Mac

## Not verified
- Editor on devices, Mac layout and live iCloud sync
- Build 58 processing in App Store Connect
- Live forecast and watering reminders on a device
- Link tap, light mode, relaunch and two-device sync
