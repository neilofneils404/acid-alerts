import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui as Ui

// This fixture requires a disposable Wayland compositor. It maps test windows
// with synthetic demo alerts only; never point it at a user's active desktop.
ShellRoot {
  id: test
  property bool permitsService: false
  property int ticks: 0
  property bool failed: false
  property string initialStamp: ""
  property var service: null
  property var widget: null
  property var denied: null
  Component.onCompleted: {
    var svc = Qt.createComponent("file:///work/plugin/Service.qml")
    var barComponent = Qt.createComponent("file:///work/plugin/BarWidget.qml")
    test.require(svc.status === Component.Ready, svc.errorString())
    test.require(barComponent.status === Component.Ready, barComponent.errorString())
    test.service = svc.createObject(stockHost, { settings: ({demo: true}) })
    test.service.configure({demo: true})
    test.widget = barComponent.createObject(stockHost, { bar: test.stockBar, settings: ({demo: true}), x: 20, height: 36 })
    test.denied = barComponent.createObject(replacementHost, { bar: test.replacementBar, settings: ({demo: true, hideWhenClear: true}), x: 20, height: 36 })
    test.widget.width = Qt.binding(function() { return test.widget.implicitWidth })
    test.denied.width = Qt.binding(function() { return test.denied.implicitWidth })
  }

  function require(condition, label) {
    if (!condition) {
      test.failed = true
      console.error("ACID_QML_FAIL " + label)
      Qt.quit()
    }
  }

  property QtObject stockShell: QtObject {
    function serviceFor(id) { return id === "neil.acid-alerts" ? test.service : null }
  }
  property QtObject replacementShell: QtObject {
    function serviceFor(id) { return test.permitsService && id === "neil.acid-alerts" ? test.service : null }
  }
  property QtObject stockBar: Ui.PluginBarApi {
    pluginId: "neil.acid-alerts"
    moduleName: "neil.acid-alerts"
    shell: test.stockShell
    foreground: Commons.Color.foreground
    barForeground: Commons.Color.foreground
    urgent: Commons.Color.urgent
    fontFamily: Commons.Style.font.family
    barSize: 32
    _requestPopout: function(owner) { activePopout = owner; return true }
    _releasePopout: function(owner) { if (activePopout === owner) activePopout = null }
    _targetBelongsToWindow: function(target, win) { return true }
  }
  property QtObject replacementBar: Ui.PluginBarApi {
    pluginId: "neil.acid-alerts"
    moduleName: "neil.acid-alerts"
    shell: test.replacementShell
    foreground: Commons.Color.foreground
    barForeground: Commons.Color.foreground
    urgent: Commons.Color.urgent
    fontFamily: Commons.Style.font.family
    barSize: 32
  }

  PanelWindow {
    screen: Quickshell.screens[0]
    anchors { left: true; right: true; top: true }
    implicitHeight: 36
    color: Commons.Color.background
    Item { id: stockHost; anchors.fill: parent }
  }
  PanelWindow {
    screen: Quickshell.screens.length > 1 ? Quickshell.screens[1] : Quickshell.screens[0]
    anchors { left: true; right: true; top: true }
    implicitHeight: 36
    color: Commons.Color.background
    Item { id: replacementHost; anchors.fill: parent }
  }

  Timer {
    interval: 700
    running: true
    repeat: true
    onTriggered: {
      ++test.ticks
      if (test.ticks === 1) {
        test.require(widget.service === test.service, "stock bar did not get shared service")
        for (var i = 0; i < 12; ++i) denied.resolveService()
        test.require(denied.service === null && denied.barMood === "unavailable", "replacement bar acquired a private service")
        test.require(denied.visible && denied.idleLabel === "NO SERVICE", "unavailable indicator hidden")
        widget.toggle()
        test.require(widget.opened, "panel did not open")
      } else if (test.ticks === 2) {
        test.require(widget.opened, "panel did not remain open")
        test.service.moveDemo(1)
        widget.close()
        test.require(!widget.opened, "panel did not close")
        test.permitsService = true
        denied.retryService()
      } else if (test.ticks === 3) {
        test.require(denied.service === test.service && denied.alertCount === widget.alertCount, "recovery didn't share service")
        widget.open()
        test.require(widget.opened, "reopen failed")
      } else {
        widget.close()
        test.require(!widget.opened, "close after reopen failed")
        if (!test.failed) console.log("ACID_QML_PASS two bars, denied/recovered service, lazy open/close/reopen, demo switch")
        Qt.quit()
      }
    }
  }
}
