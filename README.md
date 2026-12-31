<p align="center">
  <img src="docs/media/hero.png" alt="Acid Alerts — Weather alerts. Within reach. National Weather Service alerts in your Omarchy desktop bar. Actual UI shown with demo data." width="1280" />
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#see-it-in-action">See it in action</a> ·
  <a href="#make-it-yours">Settings</a> ·
  <a href="#weather-safety">Weather safety</a>
</p>

# Acid Alerts

**A little more weather awareness, right where you work.**

Acid Alerts brings [National Weather Service](https://www.weather.gov/) alerts to [Omarchy](https://omarchy.org). A small pixel diamond lives in your bar; when a matching alert is active, the bar shows the event. Click to see its affected area and instructions.

- **Local by default.** Uses your Omarchy weather location, with an optional location override.
- **Warnings first.** Warnings are enabled out of the box. Add watches, advisories, or specific weather families to suit your needs.
- **See the affected area.** Displays NWS storm polygons or county / zone outlines, including alerts that cover more than one polygon. When several alerts overlap, the map frames the one you select and the others stay in the list.
- **At home on your desktop.** Follows your Omarchy theme, with keyboard controls and desktop notifications for newly detected qualifying alerts.

For locations covered by NWS in the **United States and its territories**. Elsewhere, the panel reads **OUTSIDE NWS COVERAGE** and stops checking until the location changes. This is an alert viewer, not a forecast or radar app.

> **Keep more than one way to receive warnings.** Acid Alerts depends on your desktop, internet connection, and periodic NWS checks. Use it alongside Wireless Emergency Alerts, NOAA Weather Radio, and local emergency guidance.

## Install

Requires an Omarchy installation with shell plugin support, curl 8.4.0 or newer, and a configured weather location.

```sh
omarchy plugin add https://github.com/neilofneils404/acid-alerts.git --enable
```

Acid Alerts uses the location set by `omarchy-weather-location`. Open the diamond in your bar to review your filters. The default refresh interval is **60 seconds**.

One shell-owned background service checks NWS and sends notifications for all of your monitors. If you update from 1.1.0 or earlier, run `omarchy restart shell` once so the shell loads it.

Use Omarchy's built-in bar. A replacement bar may withhold the service API from third-party widgets. In that case Acid Alerts shows **NO SERVICE**, not a clear-weather mark, and will retry when clicked. It does not create a separate poller or send duplicate desktop notices.

## See it in action

<p align="center">
  <img src="docs/media/alert-gallery.png" alt="Actual Acid Alerts demo panels: a tornado warning with a storm polygon, an ice storm warning with a county or zone outline, and a winter storm watch for Cuyahoga and Lorain counties." width="1280" />
</p>

**Actual plugin UI, demo data.** These are illustrative Cleveland / Cuyahoga County scenarios from the built-in gallery, not live NWS alerts. The alert text and storm polygon in demo mode are examples; county / zone outlines come from the bundled zone data. Colors follow the active Omarchy theme.

View full-size panels: [Tornado warning](docs/media/tornado.png) · [Ice storm warning](docs/media/ice-storm.png) · [Winter storm watch](docs/media/winter-watch.png)

In live mode, the plugin requests active NWS alerts for your location and applies your filters. Storm-based products can show the polygon issued by the forecast office; county- and zone-based products use NWS boundary outlines. Outlines load one zone at a time, up to 24 per alert; when an alert names more zones than are drawn, the caption says so, such as **24 of 40 zones drawn**. If more than one alert is active, the bar names the most dangerous one and shows the count. Open the panel to move through the rest. The map frames the selected alert, so a storm polygon stays readable when a watch covers the whole county. Filters collapse while an alert is open to leave more room for the instruction and the full NWS description.

<p align="center">
  <img src="docs/media/multiple-alerts.png" alt="Cleveland demo with a tornado warning, winter storm watch, and flood advisory; the map frames the selected warning" width="420" />
</p>

<details>
<summary>Explore the demo gallery</summary>

Set `"demo": true` on the Acid Alerts widget entry in `~/.config/omarchy/shell.json`. Open the panel and use `[` / `]` to cycle through scenarios. The footer labels demo mode, and demo alerts do not send notifications.

**Set `"demo": false` or remove the key to return to live alerts.** Demo mode displays sample scenarios instead of monitoring live alerts.

</details>

## Make it yours

<p align="center">
  <img src="docs/media/bar-filtered.png" alt="Acid Alerts bar showing one alert hidden by the selected filters" width="125" />
</p>

<p align="center">
  <img src="docs/media/no-matching-alerts.png" alt="Live Acid Alerts panel after a successful NWS check: no matching alerts, warning filters, weather-family choices, and last-checked time" width="420" />
</p>

A successful Cleveland check with one alert hidden by the selected filters. This is a captured example, not a current weather report.

Change alert filters in the panel, or edit the Acid Alerts widget entry in `~/.config/omarchy/shell.json`. Panel toggles save to the same settings.

| Setting | Default | What it does |
| --- | --- | --- |
| `showWarnings` | `true` | Show warning products, including flash flood, flood, and severe weather statements that follow a warning, and civil emergencies such as Evacuation Immediate. |
| `showWatches` | `false` | Include watches. |
| `showAdvisories` | `false` | Include advisories and other lower-tier products. |
| `families` | `[]` | Include all weather families, or limit to the selected families below. |
| `refreshSeconds` | `60` | Seconds between checks; minimum `30`, maximum `3600` in the settings UI (`86400` for manual configuration). |
| `latitude` / `longitude` / `name` | Omarchy weather location | Override the plugin location without changing your weather settings. Both coordinates are needed; a blank or missing one leaves the weather location in use. |
| `hideWhenClear` | `false` | Hide the bar mark after a successful check with nothing to show. Unavailable data, hidden alerts, and demo mode stay visible. |
| `demo` | `false` | Show sample alerts instead of live data. The bar labels these `DEMO`. |

Available families: `tornado`, `thunderstorm`, `flashflood`, `flood`, `winter`, `wind`, `cold`, `heat`, `fire`, `tropical`, `fog`, `other`.

For tornado warnings only, keep **Warnings** on, leave **Watches** and **Advisories** off, and select the **Tornado** family. Filtering narrows what you see and which newly detected alerts can notify you.

On a side bar, Acid Alerts uses the event icon and a count for multiple alerts. An eye-off icon marks filtered alerts, `!` means unavailable data, and `?` means a location is needed. Demo alerts retain a `DEMO` label. Hover or open the panel for full details.

### Controls

| Action | Control |
| --- | --- |
| Open or close the panel | Left click |
| Refresh | Middle click, or `r` with the panel open |
| Close | `Escape` |
| Show or hide filters during an alert | `f` |
| Select among active alerts | `↑` / `↓` |
| Previous or next demo scene | `[` / `]` in demo mode |

### Uninstall

```sh
omarchy plugin remove neil.acid-alerts
```

## Weather safety

Acid Alerts is an independent desktop plugin that displays official NWS data in live mode. It is not an official NWS product, and it cannot guarantee delivery of every alert. Network outages, a sleeping computer, filters, and polling delays can prevent or delay an alert. On first load, only previously unseen Severe or Extreme warning products with Immediate urgency can notify. On subsequent checks, unseen Severe or Extreme alerts, or Moderate alerts with Immediate urgency, can notify if they match your filters. NWS updates to an alert that was already seen stay quiet unless the event changes, such as a watch upgraded to a warning, or the severity, urgency, or damage threat rises, such as a tornado warning raised to a tornado emergency.

The panel shows **ALERTS UNAVAILABLE** when a check fails and there is nothing current to show. The bar reads **NO DATA** in that case, rather than the idle diamond. Previously loaded alerts remain visible, with a last-known-data notice, until each message's expiration time. Expiration is checked every second while cached alerts are shown during an outage. After expiration they leave the bar, and the panel says the previous alerts have expired. **NO MATCHING ALERTS** means a successful check found nothing matching your filters. If alerts are in but hidden, the bar shows the hidden count, such as **2 HIDDEN**, instead of looking clear.

A check that has not finished after 15 seconds is abandoned and counted as failed. If no check has succeeded for three refresh intervals, for example after the computer wakes from sleep, the bar reads **NO DATA** until one does. If part of an NWS response cannot be read, the readable alerts are shown and the panel footer says how many were left out.

Test, exercise, and cancelled products are ignored. Notification decisions use NWS severity and urgency fields; a warning with Immediate urgency can notify on startup even if it was issued before the plugin started.

**An empty panel is not a guarantee of safe weather.** Keep Wireless Emergency Alerts enabled, have access to NOAA Weather Radio, and follow instructions from your local weather office and emergency officials.

## Contributing

Bug reports, clearer documentation, and improvements to alert handling are welcome. [Open an issue](https://github.com/neilofneils404/acid-alerts/issues) with your Omarchy version, what happened, and what you expected. Remove precise location details from logs or screenshots before sharing them.

NWS alert transfers are capped at 1 MiB and zone outlines at 4 MiB, including responses without a Content-Length header (requires curl 8.4.0+). Failed or truncated transfers are discarded before parsing; the parsers also check the UTF-8 byte limit. Failed zone responses are not cached, and a zone that fails is asked for again after 5 minutes, doubling up to 6 hours. Curl runs with its default config disabled so local curl options cannot override these bounds, accepts only HTTPS, and fetches only `api.weather.gov` zone paths. The alert request sends your location rounded to four decimal places.

The model, panel state, and local HTTP transfer regression tests run with Node.js and curl:

```sh
node tests/test-model.js
node tests/test-panel-state.js
node tests/test-response-limits.js
```

`scripts/lint-qml.sh` checks the QML with Qt 6 `qmllint`. Both run in CI, which also checks that a release tag matches the version in `manifest.json`.

Brand assets, editable SVG sources, and rendering instructions are documented in [branding/README.md](branding/README.md).

[MIT licensed](LICENSE). Live alert text and geographic data are supplied by the [NWS API](https://www.weather.gov/documentation/services-web-api).

### Omarchy runtime checks

Version 1.3.1 fixes ambiguous theme color references with Qt 6.12. On an
Omarchy development desktop, run `python scripts/smoke-qml.py` to load the
real widget and demo panel in a hidden, isolated Quickshell instance. It fails
on undefined colors and other runtime binding errors; no live alerts are fetched.
Version 1.3.1 was tested on Omarchy 4.5.0-3 / Qt 6.12.0.

The unreleased modernization candidate has been checked with native Quickshell on
Omarchy 4.6.3-1 / Qt 6.12.1 and the pinned Omarchy development revision
`3ea055a040c9dc3ebec37f5dd8cba709b38cd486`. The smoke test covers a shared
service, a denied replacement-bar service, retry, lazy panel content, and a
live locale change. `tests/isolated-wayland.qml` is a separate interaction
fixture for a disposable Wayland compositor (not a live desktop): two bars,
synthetic demo alerts, and open/close/reopen. The NWS request and alert ranking
tests remain separate; no actual notices or network requests are sent by the
QML fixtures.

The plugin's English translation catalog is in `i18n/en.json`; missing language
strings fall back to English. NWS event names and issued alert text are shown
as received, while display numbers and dates follow Omarchy's live locale.
Network-origin text remains plain text in the panel and is additionally bounded
and neutralized before it reaches shared shell text sinks.
