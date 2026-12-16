# Seedkeep iOS memory

- Simulators on the owner's Mac are shared with other agent sessions (several run
  XcodeBuildMCP). One of them can shut down "Seedkeep iPhone" mid-run; the gate then
  ends with "Testing was canceled" / `** TEST INTERRUPTED **`. Our scripts never shut
  a simulator down. Rerun; if it repeats, ask the owner to pause simulator work elsewhere.
- `scripts/a11y-audit.sh` fails intermittently in the dark-axxxl configuration from its
  own navigation, not app findings: a hang at Seed detail's planting panel, or
  `apiKeys: no safe row drag start below the navigation bar`. To rerun only that
  configuration, run the script's xcodebuild command with
  `-only-testing:SeedkeepUITests/AccessibilityAuditTests/testDarkAccessibilityXXXL`.
- dark-axxxl took 586-669 s in December 2026 against the audit's 900 s per-test
  allowance (437 s in October). Rising toward a real timeout.
- `GardenJournalFlowTests.supersededEnvironmentEraser(.differentAccount)` fails about
  once in six full macOS suite runs (restored account's binding and journal cleared)
  but passed 120 isolated runs. A race, not yet diagnosed; predates build 57.
- With Swift Testing, `xcodebuild -test-iterations N` logs only
  `started (repetition N)` per case and one final pass/fail line for the test.
