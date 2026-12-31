# Changelog

## Unreleased

- Use the shell-owned alert service only; report unavailable service instead of starting private replacement-bar pollers.
- Instantiate KeyboardPanel content only as needed and remove obsolete bar-hover API calls.
- Add an English translation base, live-locale dates and numbers, and markup/option-safe shared labels and notifications.
- Run real Quickshell smoke tests for service recovery and locale changes and add a two-output isolated interaction fixture.

## 1.3.1 — 2026-11-06

- Fix theme colors on Qt 6.12 by qualifying the Omarchy Color singleton.
- Add an isolated native QML smoke check that catches runtime color errors.
- Clarify the settings UI refresh limit.
