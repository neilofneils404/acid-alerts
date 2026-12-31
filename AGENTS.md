# Acid Alerts development

- Consult the installed Omarchy plugin skill and [upstream shell contract](https://github.com/omacom/omarchy/blob/quattro/docs/omarchy-shell.md) before changes. Preserve the plugin ID, user settings and distinctive features. Never edit package-owned Omarchy files.
- Use scoped plugin APIs, shared service/event-driven state, native UI components, lazy panel content and theme/spacing/motion tokens. Avoid duplicating background work per monitor.
- Use an English translation catalog, live locale-aware text and plain-text display; treat network, IPC and file data as untrusted. Bound inputs and use argv, not interpolated shell commands.
- Keep one NWS service. Do not treat missing service/data as an all-clear. Use fixture data for notices.
- Run `omarchy plugin validate .` and all existing regression tests: `node tests/test-model.js; node tests/test-panel-state.js; node tests/test-response-limits.js; sh scripts/lint-qml.sh`. Add coverage rather than weakening tests.
- Verify the exact source using real Quickshell against installed stable and a pinned development revision; test changed behavior in an isolated one/two-output fixture when feasible. Record limits, keep live hardware/settings untouched unless authorized, and only update release claims after verification.
