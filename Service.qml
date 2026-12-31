import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "Model.js" as Model
import "Demo.js" as Demo

// One poller for every bar. The bar builds a widget per monitor, so fetching,
// the seen-file, and notifications live here once; panels only present it.
Item {
  id: root
  visible: false

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Injected by the shell host. Settings are pushed by the bar widget.
  property var shell: null
  property var manifest: null
  property var settings: ({})
  // False until a bar widget hands over its settings, so the first check
  // never runs with default filters or the wrong location.
  property bool configured: false

  property string locationRaw: ""
  property var incomingAlerts: []
  property var alerts: []
  property var seen: ({})
  property int selectedIndex: 0
  property string fetchError: ""
  property bool fetchInFlight: false
  property bool hasSuccessfulFetch: false
  property int fetchGeneration: 0
  property int requestGeneration: -1
  property string responseBody: ""
  property bool responseReady: false
  property bool requestExited: false
  property int requestExitCode: -1
  property bool seenHydrated: false
  property bool firstLoad: true
  readonly property string lastUpdated: root.lastSuccessMs > 0 ? root.formatWhen(root.lastSuccessMs, true) : ""
  property int demoIndex: 0
  property var zoneAtlas: ({})
  property var zoneCache: ({})
  property var zoneQueue: []
  property string zoneFetchUrl: ""
  property bool zoneFetchInFlight: false
  property string zoneResponseBody: ""
  property bool zoneResponseReady: false
  property bool zoneRequestExited: false
  property int zoneRequestExitCode: -1
  property string selectedId: ""
  property bool heldExpired: false
  // NWS rejected the point as outside its coverage. Retrying cannot help
  // until the location changes, so the timer stops asking.
  property bool outsideCoverage: false
  property bool notifyWhenReady: false
  property bool seenRetryDone: false
  property int zoneGeneration: 0
  property int zoneRequestGeneration: -1
  // Zones that failed to load, with the time each may be asked for again.
  property var zoneFailures: ({})
  // Features in the last response that could not be read.
  property int unreadableCount: 0
  property double lastSuccessMs: 0
  property string seenWritten: ""
  property double seenWrittenMs: 0
  property int fetchToken: 0
  property int activeFetchToken: 0
  property bool fetchRetryPending: false
  property int zoneToken: 0
  property int activeZoneToken: 0
  property bool zoneRetryPending: false

  readonly property var location: Model.parseLocation(root.locationRaw, root.settings)
  readonly property bool located: Model.hasCoordinates(location)
  readonly property real mapLat: demoMode ? Demo.CLEVELAND.lat : (located ? Number(location.latitude) : NaN)
  readonly property real mapLon: demoMode ? Demo.CLEVELAND.lon : (located ? Number(location.longitude) : NaN)
  readonly property string locationKey: located
    ? String(location.latitude) + "," + String(location.longitude)
    : ""
  readonly property int alertCount: alerts.length
  readonly property var selected: alertCount === 0 ? null : alerts[Math.max(0, Math.min(selectedIndex, alertCount - 1))]
  readonly property string selectedIcon: selected ? selected.icon : ""
  readonly property bool selectedUrgent: !root.demoMode && Model.leadUrgent(selected)
  // The bar stays on the most dangerous alert. Selection changes the panel only.
  readonly property string barIcon: alertCount > 0 && alerts[0] ? alerts[0].icon : ""
  readonly property bool warningActive: !root.demoMode && alertCount > 0 && Model.leadUrgent(alerts[0])
  readonly property string barMood: {
    if (root.demoMode) return "demo"
    if (!root.located || root.outsideCoverage) return "setup"
    if (root.alertCount > 0) return "alert"
    if (root.fetchError !== "") return "unavailable"
    if (root.filteredOut) return "filtered"
    if (!root.hasSuccessfulFetch) return "checking"
    return "clear"
  }
  readonly property string barText: {
    if (root.alertCount > 0) return ""
    if (root.demoMode) return strings.t("status.demo")
    if (!root.located || root.outsideCoverage) return strings.t("bar.location")
    if (root.fetchError !== "") return strings.t("bar.noData")
    if (root.filteredOut) return strings.tn("bar.hidden", root.incomingAlerts.length).arg(Commons.I18n.formatNumber(root.incomingAlerts.length))
    return ""
  }
  readonly property string barTooltip: {
    if (root.demoMode)
      return strings.t("bar.demoTooltip").arg(root.demoScene ? root.demoScene.title : strings.t("bar.sampleAlerts"))
    if (root.alertCount > 0 && root.fetchError === "") {
      var lead = root.alerts[0]
      return root.alertCount > 1
        ? strings.tn("bar.multiTooltip", root.alertCount).arg(lead ? lead.headline : "").arg(Commons.I18n.formatNumber(root.alertCount))
        : strings.t("bar.tooltip").arg(lead ? lead.headline : "")
    }
    return strings.t("bar.tooltip").arg(root.heroMeta())
  }
  readonly property var mapLayers: Model.mapLayers(alerts, selected ? selected.id : "")
  readonly property var focusRings: {
    var list = root.alerts
    var current = root.selected
    if (!current || !list || !current.rings) return []
    return current.rings
  }
  // Outlines are attached to the alert as zones arrive. Reading `alerts`
  // keeps this caption current.
  readonly property string footprintCaption: {
    var list = root.alerts
    var current = root.selected
    if (!current || !list) return ""
    if (current.geometryKind === "polygon") return strings.t("map.polygon")
    if (current.geometryKind === "zone") {
      var all = Number(current.zoneTotal) || 0
      var have = Number(current.zonesDrawn) || 0
      if (all > have && have > 0) return strings.t("map.partial").arg(Commons.I18n.formatNumber(have)).arg(Commons.I18n.formatNumber(all))
      return strings.t("map.zone")
    }
    return strings.t("map.none")
  }
  readonly property int refreshMs: Model.clampRefreshSeconds(setting("refreshSeconds", 60)) * 1000
  readonly property bool demoMode: Demo.demoEnabled(root.settings)
  readonly property var filter: Model.parseFilter(root.settings)
  readonly property bool filteredOut: !demoMode && !heldExpired && incomingAlerts.length > 0 && alertCount === 0
  readonly property var demoScenes: Demo.scenes(root.zoneAtlas)
  readonly property var demoScene: demoScenes.length === 0
    ? null
    : demoScenes[Math.max(0, Math.min(demoIndex, demoScenes.length - 1))]

  function setting(name, fallback) {
    var value = root.settings ? root.settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function configure(values) {
    root.settings = values || ({})
    if (root.configured) return
    root.configured = true
    Qt.callLater(root.refresh)
  }

  function reloadLocation() {
    locationFile.reload()
  }

  function refresh() {
    if (!root.configured) return
    if (root.demoMode) {
      root.applyDemo()
      return
    }
    if (!root.located) {
      root.alerts = []
      root.fetchError = ""
      return
    }
    if (root.fetchInFlight) return
    if (fetchProc.running) {
      root.fetchRetryPending = true
      return
    }
    root.fetchRetryPending = false
    root.fetchToken += 1
    root.activeFetchToken = root.fetchToken
    fetchProc.requestToken = root.fetchToken
    root.requestGeneration = root.fetchGeneration
    root.responseBody = ""
    root.responseReady = false
    root.requestExited = false
    root.requestExitCode = -1
    fetchProc.command = [
      "curl", "-q", "-sS", "--fail-with-body", "--max-time", "10",
      "--globoff", "--proto", "=https",
      "--max-filesize", String(Model.responseByteLimit()),
      "-A", Model.userAgent(),
      "-H", "Accept: application/geo+json",
      Model.alertsUrl(root.location)
    ]
    root.fetchInFlight = true
    fetchProc.running = true
  }

  // A process that cannot start reports neither an exit nor an end of output,
  // so nothing would ever clear the in-flight flag and polling would stop.
  function abandonFetch() {
    if (!root.fetchInFlight) return
    root.fetchInFlight = false
    root.activeFetchToken = -1
    root.responseBody = ""
    if (fetchProc.running) fetchProc.running = false
    if (root.requestGeneration !== root.fetchGeneration) {
      if (fetchProc.running) root.fetchRetryPending = true
      else Qt.callLater(root.refresh)
      return
    }
    root.fetchError = "NWS check did not finish"
    root.applyVisible()
  }

  function abandonZoneFetch() {
    if (!root.zoneFetchInFlight) return
    root.zoneFetchInFlight = false
    root.activeZoneToken = -1
    root.zoneResponseBody = ""
    if (zoneProc.running) zoneProc.running = false
    if (root.zoneRequestGeneration === root.zoneGeneration)
      root.zoneFailures = Model.noteZoneFailure(root.zoneFailures, root.zoneFetchUrl, Date.now())
    if (zoneProc.running) root.zoneRetryPending = true
    else Qt.callLater(root.pumpZones)
  }

  // Checks can stop landing without any of them failing, such as across a
  // suspend. Say so, and ask again, when the last answer is too old.
  function noteStaleness() {
    if (root.demoMode || !root.located || root.outsideCoverage) return
    if (!root.hasSuccessfulFetch || root.fetchError !== "") return
    if (!Model.isStale(root.lastSuccessMs, Date.now(), root.refreshMs)) return
    root.fetchError = "No recent NWS check"
    root.applyVisible()
    root.refresh()
  }

  // Invalidate results when switching locations or entering/leaving demo mode.
  function resetSource() {
    root.fetchGeneration += 1
    root.zoneGeneration += 1
    root.zoneQueue = []
    root.hasSuccessfulFetch = false
    root.fetchError = ""
    root.heldExpired = false
    root.outsideCoverage = false
    root.unreadableCount = 0
    root.lastSuccessMs = 0
    root.incomingAlerts = []
    root.alerts = []
    root.selectedId = ""
    root.firstLoad = true
    root.notifyWhenReady = false
    root.refresh()
  }

  // stdout and exit callbacks may arrive in either order. Never accept a body
  // from a failed request, or one started for a different location/mode.
  function finishFetch() {
    if (!root.fetchInFlight || !root.requestExited || !root.responseReady) return
    root.fetchInFlight = false
    var body = root.responseBody
    root.responseBody = ""
    if (root.requestGeneration !== root.fetchGeneration) {
      Qt.callLater(root.refresh)
      return
    }
    if (root.requestExitCode !== 0) {
      root.outsideCoverage = root.requestExitCode === 22 && Model.outsideCoverage(body)
      root.fetchError = root.outsideCoverage ? "Outside NWS coverage" : "NWS is unreachable"
      root.applyVisible()
      return
    }
    root.outsideCoverage = false
    root.applyPayload(body)
  }

  function applyDemo() {
    var scene = root.demoScene
    if (!scene) {
      root.alerts = []
      return
    }
    var parsed = Model.parseCollection(JSON.stringify({
      type: "FeatureCollection",
      features: scene.features
    }))
    root.fetchError = ""
    root.unreadableCount = 0
    root.incomingAlerts = parsed.alerts
    root.applyVisible()
    root.firstLoad = false
  }

  function moveDemo(delta) {
    if (!root.demoMode || root.demoScenes.length === 0) return
    var next = root.demoIndex + delta
    var last = root.demoScenes.length - 1
    if (next < 0) next = last
    if (next > last) next = 0
    root.demoIndex = next
    root.applyDemo()
  }

  function applyPayload(raw) {
    var parsed = Model.parseCollection(raw)
    if (parsed.error && parsed.alerts.length === 0) {
      root.fetchError = parsed.error
      root.applyVisible()
      return
    }
    root.fetchError = ""
    root.heldExpired = false
    Model.attachZoneRings(parsed.alerts, root.zoneCache)
    root.unreadableCount = parsed.unreadable || 0
    root.incomingAlerts = parsed.alerts
    root.applyVisible()
    root.hasSuccessfulFetch = true
    root.lastSuccessMs = Date.now()
    if (root.seenHydrated) {
      notifyNewAlerts(root.alerts)
      root.firstLoad = false
      persistSeen(parsed.alerts)
      root.notifyWhenReady = false
    } else {
      root.notifyWhenReady = true
    }
    root.enqueueZones(parsed.alerts)
  }

  // A fetch can finish before the seen-file loads. Hold the notice until then
  // so a warning is not marked seen without ever notifying.
  function releasePendingNotice() {
    if (!root.seenHydrated || !root.notifyWhenReady) return
    root.notifyWhenReady = false
    notifyNewAlerts(root.alerts)
    root.firstLoad = false
    persistSeen(root.incomingAlerts)
  }

  // A later reload must not forget alerts this session already recorded.
  function rememberSeen(raw) {
    var loaded = Model.parseSeen(raw)
    if (root.seen) {
      for (var key in root.seen) {
        if (!Model.own(root.seen, key)) continue
        if (!Model.own(loaded, key) || Model.seenTime(root.seen[key]) > Model.seenTime(loaded[key]))
          loaded[key] = root.seen[key]
      }
    }
    root.seen = loaded
    root.seenHydrated = true
    root.releasePendingNotice()
  }

  function applyVisible() {
    var source = root.incomingAlerts || []
    var hadVisible = !root.demoMode && Model.filterAlerts(source, root.filter).length > 0
    if (root.fetchError !== "" && !root.demoMode) {
      source = Model.unexpired(source, Date.now())
    }
    var next = root.demoMode ? source : Model.filterAlerts(source, root.filter)
    root.heldExpired = root.fetchError !== "" && !root.demoMode && hadVisible && next.length === 0
    var keep = 0
    if (root.selectedId !== "") {
      for (var i = 0; i < next.length; i++) {
        if (next[i] && next[i].id === root.selectedId) {
          keep = i
          break
        }
      }
    }
    if (next.length === 0) keep = 0
    else if (!next[keep] || next[keep].id !== root.selectedId) keep = 0
    root.alerts = next
    root.selectedIndex = keep
    if (next.length > 0) root.selectedId = next[keep].id
  }

  function enqueueZones(nextAlerts) {
    var missing = Model.missingZoneUrls(nextAlerts, root.zoneCache, root.zoneFailures, Date.now())
    if (missing.length === 0) return
    var queue = root.zoneQueue.slice()
    for (var i = 0; i < missing.length; i++) {
      if (queue.indexOf(missing[i]) === -1) queue.push(missing[i])
    }
    root.zoneQueue = queue
    root.pumpZones()
  }

  function pumpZones() {
    if (root.demoMode) return
    if (root.zoneFetchInFlight) return
    if (root.zoneQueue.length === 0) return
    if (zoneProc.running) {
      root.zoneRetryPending = true
      return
    }
    var url = root.zoneQueue[0]
    root.zoneQueue = root.zoneQueue.slice(1)
    root.zoneRetryPending = false
    root.zoneToken += 1
    root.activeZoneToken = root.zoneToken
    zoneProc.requestToken = root.zoneToken
    root.zoneFetchUrl = url
    root.zoneRequestGeneration = root.zoneGeneration
    root.zoneResponseBody = ""
    root.zoneResponseReady = false
    root.zoneRequestExited = false
    root.zoneRequestExitCode = -1
    root.zoneFetchInFlight = true
    zoneProc.command = [
      "curl", "-q", "-fsS", "--max-time", "10",
      "--globoff", "--proto", "=https",
      "--max-filesize", String(Model.zoneByteLimit()),
      "-A", Model.userAgent(),
      "-H", "Accept: application/geo+json",
      url
    ]
    zoneProc.running = true
  }

  // Drain both callbacks before starting another zone, including failed transfers.
  function finishZoneFetch() {
    if (!root.zoneFetchInFlight || !root.zoneRequestExited || !root.zoneResponseReady) return
    root.zoneFetchInFlight = false
    var body = root.zoneResponseBody
    root.zoneResponseBody = ""
    if (root.zoneRequestGeneration !== root.zoneGeneration) {
      Qt.callLater(root.pumpZones)
      return
    }
    if (root.demoMode) return
    if (root.zoneRequestExitCode !== 0 || !root.applyZonePayload(body))
      root.zoneFailures = Model.noteZoneFailure(root.zoneFailures, root.zoneFetchUrl, Date.now())
    Qt.callLater(root.pumpZones)
  }

  // False when the response held no outline to draw.
  function applyZonePayload(raw) {
    var rings = Model.parseZoneDocument(raw)
    if (rings.length === 0) return false
    var nextCache = {}
    for (var key in root.zoneCache) nextCache[key] = root.zoneCache[key]
    nextCache[root.zoneFetchUrl] = rings
    root.zoneCache = nextCache
    var next = []
    for (var i = 0; i < root.incomingAlerts.length; i++) {
      var item = root.incomingAlerts[i]
      if (!item || typeof item !== "object") {
        next.push(item)
        continue
      }
      var copy = {}
      for (var field in item) {
        if (Model.own(item, field)) copy[field] = item[field]
      }
      next.push(copy)
    }
    Model.attachZoneRings(next, root.zoneCache)
    root.incomingAlerts = next
    root.applyVisible()
    return true
  }

  function notifyNewAlerts(nextAlerts) {
    if (!root.seenHydrated || root.demoMode) return
    for (var i = 0; i < nextAlerts.length; i++) {
      var alert = nextAlerts[i]
      if (!Model.shouldNotify(alert, root.seen, root.firstLoad)) continue
      sendNotice(alert)
    }
  }

  function persistSeen(nextAlerts) {
    var now = Date.now()
    root.seen = Model.mergeSeen(root.seen, nextAlerts, now, 172800000)
    // Every check refreshes the times. Write when an alert came or went, and
    // otherwise hourly, which is often enough for the two-day expiry.
    var signature = Model.seenSignature(root.seen)
    if (signature === root.seenWritten && now - root.seenWrittenMs < 3600000) return
    root.seenWritten = signature
    root.seenWrittenMs = now
    seenFile.setText(Model.serializeSeen(root.seen) + "\n")
  }

  function sendNotice(alert) {
    var urgency = Model.noticeUrgency(alert)
    Quickshell.execDetached([
      "omarchy-notification-send",
      "--app-name", "Acid Alerts",
      "-u", urgency,
      "-g", alert.icon || "󰀦",
      Model.safeSharedText(alert.event, 160),
      Model.safeSharedText(alert.headline, 600),
      "--exec", "omarchy-shell", "shell", "summon", "neil.acid-alerts", "{}"
    ])
  }

  function selectIndex(index) {
    if (index < 0 || index > root.alertCount - 1) return
    root.selectedIndex = index
    if (root.alerts[index]) root.selectedId = root.alerts[index].id
  }

  function moveSelection(delta) {
    if (root.alertCount === 0) return
    var next = root.selectedIndex + delta
    if (next < 0) next = 0
    if (next > root.alertCount - 1) next = root.alertCount - 1
    root.selectIndex(next)
  }

  function formatWhen(iso, includeDate) {
    if (!iso) return ""
    var date = new Date(iso)
    if (isNaN(date.getTime())) return ""
    var sameDay = !includeDate && date.toDateString() === (new Date()).toDateString()
    var locale = Qt.locale(Commons.I18n.formatLocale)
    return sameDay ? date.toLocaleTimeString(locale, Locale.ShortFormat) : date.toLocaleString(locale, Locale.ShortFormat)
  }

  // `ends` is when the hazard is expected to end. `expires` is when this
  // message must be replaced. They are often different times.
  function whenLine(alert) {
    if (!alert) return ""
    var ends = root.formatWhen(alert.ends)
    var expires = root.formatWhen(alert.expires)
    if (ends !== "" && expires !== "" && ends !== expires)
      return strings.t("when.endsAndExpires").arg(ends).arg(expires)
    if (ends !== "") return strings.t("when.ends").arg(ends)
    if (expires !== "") return strings.t("when.expires").arg(expires)
    return ""
  }

  function responseLabel() {
    if (!root.selected) return ""
    var response = String(root.selected.response || "")
    if (response === "" || response === "None" || response === "Unknown") return ""
    return response.toUpperCase()
  }

  function statusHeading() {
    if (!root.demoMode && !root.located) return strings.t("status.setLocation")
    if (!root.demoMode && root.outsideCoverage) return strings.t("status.outsideCoverage")
    if (root.selected) return root.selected.event.toUpperCase()
    if (root.demoMode) return strings.t("status.demo")
    if (root.fetchError !== "") return strings.t("status.unavailable")
    if (!root.hasSuccessfulFetch) return strings.t("status.checking")
    if (root.fetchInFlight) return strings.t("status.updating")
    return strings.t("status.noMatch")
  }

  function errorLabel() {
    // Server-supplied diagnostics remain literal, never translation keys.
    var keys = {
      "NWS check did not finish": "error.didNotFinish",
      "No recent NWS check": "error.noRecent",
      "Outside NWS coverage": "error.outside",
      "NWS is unreachable": "error.unreachable",
      "NWS response exceeds size limit": "error.size",
      "empty NWS response": "error.empty",
      "unreadable NWS payload": "error.payload",
      "unexpected NWS payload": "error.unexpected",
      "unreadable NWS alert": "error.alert"
    }
    return Object.prototype.hasOwnProperty.call(keys, root.fetchError) ? strings.t(keys[root.fetchError]) : root.fetchError
  }

  function heroMeta() {
    if (root.demoMode && root.demoScene)
      return strings.t("meta.demo").arg(root.demoScene.title)
    if (!root.located) return strings.t("meta.setLocation")
    if (root.outsideCoverage)
      return strings.t("meta.outsideCoverage")
    if (root.fetchError !== "") {
      if (root.heldExpired)
        return strings.t("meta.expired").arg(root.errorLabel())
      if (root.hasSuccessfulFetch && root.alertCount > 0)
        return strings.t("meta.lastKnown").arg(root.errorLabel())
      return strings.t("meta.unknown").arg(root.errorLabel())
    }
    if (!root.hasSuccessfulFetch) return strings.t("meta.waiting").arg(locationLabel())
    // A routine refresh must not replace what the panel already knows.
    var unread = root.unreadableNote() !== "" ? " · " + root.unreadableNote() : ""
    if (root.filteredOut) return strings.t("meta.hidden").arg(Commons.I18n.formatNumber(root.incomingAlerts.length)).arg(locationLabel()) + unread
    if (root.alertCount === 0) {
      if (root.fetchInFlight) return strings.t("meta.checking").arg(locationLabel())
      return strings.t("meta.noMatch").arg(locationLabel()) + unread
    }
    var bits = []
    if (root.alertCount > 1)
      bits.push(strings.tn("meta.otherAlerts", root.alertCount - 1).arg(Commons.I18n.formatNumber(root.alertCount - 1)))
    if (root.selected) {
      bits.push(root.selected.severity.toUpperCase())
      if (root.selected.certainty && root.selected.certainty !== "Unknown")
        bits.push(root.selected.certainty.toUpperCase())
      var when = root.whenLine(root.selected)
      if (when !== "") bits.push(when)
    }
    return bits.join(" · ")
  }

  function unreadableNote() {
    if (root.unreadableCount <= 0 || root.demoMode) return ""
    return strings.tn("meta.unreadable", root.unreadableCount).arg(Commons.I18n.formatNumber(root.unreadableCount))
  }

  function footerText() {
    if (root.demoMode) {
      var n = root.demoScenes.length
      var here = n === 0 ? 0 : root.demoIndex + 1
      return strings.t("footer.demo").arg(Commons.I18n.formatNumber(here)).arg(Commons.I18n.formatNumber(n))
    }
    if (root.located)
      return (root.lastUpdated !== "" ? strings.t("footer.checked").arg(locationLabel()).arg(root.lastUpdated) : strings.t("footer.location").arg(locationLabel()))
        + (root.unreadableNote() !== "" ? " · " + root.unreadableNote() : "")
    return strings.t("footer.noLocation")
  }

  function locationLabel() {
    if (root.location && root.location.name) return root.location.name
    if (root.located) return strings.t("meta.coordinates").arg(Commons.I18n.formatNumber(root.location.latitude, 2)).arg(Commons.I18n.formatNumber(root.location.longitude, 2))
    return strings.t("meta.yourArea")
  }

  onLocationKeyChanged: root.resetSource()
  onDemoModeChanged: root.resetSource()
  onSettingsChanged: root.applyVisible()
  onZoneAtlasChanged: if (root.demoMode) root.applyDemo()

  FileView {
    id: locationFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy/settings/weather.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.locationRaw = text()
    onLoadFailed: root.locationRaw = ""
  }

  FileView {
    id: zonesFile
    path: decodeURIComponent(Qt.resolvedUrl("demo/zones.json").toString().replace(/^file:\/\//, ""))
    watchChanges: false
    printErrors: false
    onLoaded: root.zoneAtlas = Model.parseZoneAtlas(text())
    onLoadFailed: root.zoneAtlas = ({})
  }

  FileView {
    id: seenFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy/acid-alerts.json"
    watchChanges: false
    printErrors: false
    onLoaded: root.rememberSeen(text())
    onLoadFailed: {
      if (root.seenHydrated || !root.seenRetryDone) return
      root.seen = {}
      root.seenHydrated = true
      root.releasePendingNotice()
    }
  }

  Timer {
    interval: 1500
    running: true
    repeat: false
    onTriggered: {
      locationFile.reload()
      zonesFile.reload()
      // The state file is often unreadable for a moment at startup. Give up
      // only after this retry, so an early failure cannot notify as if the
      // seen-file were empty.
      root.seenRetryDone = true
      if (!root.seenHydrated) seenFile.reload()
    }
  }

  Timer {
    interval: root.refreshMs
    running: root.configured
    repeat: true
    onTriggered: if (!root.outsideCoverage) root.refresh()
  }

  // curl gives up after 10 seconds. Anything still in flight after 15 never
  // started or will never report back.
  Timer {
    interval: 15000
    running: root.fetchInFlight
    repeat: false
    onTriggered: root.abandonFetch()
  }

  Timer {
    interval: 15000
    running: root.zoneFetchInFlight
    repeat: false
    onTriggered: root.abandonZoneFetch()
  }

  Timer {
    interval: 10000
    running: root.configured && root.hasSuccessfulFetch && !root.demoMode
    repeat: true
    onTriggered: root.noteStaleness()
  }

  // Expiration must not wait for another (possibly very infrequent) poll.
  Timer {
    interval: 1000
    running: !root.demoMode && root.fetchError !== "" && root.alertCount > 0
    repeat: true
    onTriggered: root.applyVisible()
  }

  Process {
    id: zoneProc
    property int requestToken: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (zoneProc.requestToken !== root.activeZoneToken) return
        root.zoneResponseBody = text
        root.zoneResponseReady = true
        root.finishZoneFetch()
      }
    }
    onExited: function(exitCode) {
      if (zoneProc.requestToken !== root.activeZoneToken) {
        if (root.zoneRetryPending) {
          root.zoneRetryPending = false
          Qt.callLater(root.pumpZones)
        }
        return
      }
      root.zoneRequestExitCode = exitCode
      root.zoneRequestExited = true
      root.finishZoneFetch()
    }
  }

  Process {
    id: fetchProc
    property int requestToken: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (fetchProc.requestToken !== root.activeFetchToken) return
        root.responseBody = text
        root.responseReady = true
        root.finishFetch()
      }
    }
    onExited: function(exitCode) {
      if (fetchProc.requestToken !== root.activeFetchToken) {
        if (root.fetchRetryPending) {
          root.fetchRetryPending = false
          Qt.callLater(root.refresh)
        }
        return
      }
      root.requestExitCode = exitCode
      root.requestExited = true
      root.finishFetch()
    }
  }

  Component.onCompleted: {
    locationFile.reload()
    seenFile.reload()
    zonesFile.reload()
  }
}
