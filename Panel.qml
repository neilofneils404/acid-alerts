import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Presentation only. Alert state, polling, and notifications belong to the
// shared Service.qml, so every monitor's panel shows the same check.
Panel {
  id: root
  moduleName: "neil.acid-alerts"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var service: null
  property bool filtersOpen: false

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property var barIdentity: hostWidget || root
  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color contentUrgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color contentAccent: Commons.Color.accent
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color dim: Qt.darker(contentForeground, 1.55)
  readonly property int alertCount: service ? service.alertCount : 0
  readonly property var familyChoices: Model.familyOptions()
  readonly property bool filtersVisible: alertCount === 0 || filtersOpen
  readonly property int mapPixels: {
    var avail = panel.availableCardHeight
    if (avail > 0 && avail < 400) return Style.space(88)
    if (avail > 0 && avail < 560) return Style.space(108)
    return Style.space(128)
  }

  function prepareContent() {
    var content = panel.ensureContent()
    if (content) content.resetScroll()
    return content
  }

  function open() {
    root.prepareContent()
    root.controller.show()
    if (root.service) {
      root.service.reloadLocation()
      if (!root.service.outsideCoverage) root.service.refresh()
    }
  }

  function close() {
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function refresh() {
    if (root.service) root.service.refresh()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings) if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) entry[key] = values[key]
    root.settings = entry
    if (root.hostWidget && "settings" in root.hostWidget) root.hostWidget.settings = entry
    else if (root.service) root.service.configure(entry)
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function setClass(key, value) {
    var patch = {}
    patch[key] = value
    root.persistSettings(patch)
  }

  function toggleFamily(id) {
    var current = (root.service.filter.families || []).slice()
    var at = current.indexOf(id)
    if (at === -1) current.push(id)
    else current.splice(at, 1)
    root.persistSettings({ families: current })
  }

  function familySelected(id) {
    var list = root.service.filter.families || []
    return list.indexOf(id) !== -1
  }

  function toggleFilters() {
    root.filtersOpen = !root.filtersOpen
  }

  function filterSummary() {
    var filter = root.service.filter
    var parts = []
    if (filter.warnings) parts.push(strings.t("filters.warnings"))
    if (filter.watches) parts.push(strings.t("filters.watches"))
    if (filter.advisories) parts.push(strings.t("filters.advisories"))
    if (filter.families.length > 0) parts.push(strings.tn("filters.familyCount", filter.families.length).arg(Commons.I18n.formatNumber(filter.families.length)))
    if (parts.length === 0) return strings.t("filters.nothing")
    return parts.join(" · ")
  }

  function severityColor(alert) {
    if (!alert) return root.dim
    if (Model.eventClass(alert.event) === "warning" || alert.rank >= 3) return root.contentUrgent
    if (Model.eventClass(alert.event) === "watch" || alert.rank >= 2) return root.contentAccent
    return root.dim
  }

  onAlertCountChanged: if (root.alertCount > 0) root.filtersOpen = false

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: alertColumn.implicitHeight
      function resetScroll() { scroller.contentY = 0 }
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) {
        if (dx !== 0 && root.service.demoMode) {
          root.service.moveDemo(dx)
          scroller.contentY = 0
        }
        if (dy !== 0) root.service.moveSelection(dy)
      }
      onActivateRequested: root.service.refresh()
      onTextKey: function(t) {
        if (t === "r" || t === "R") root.service.refresh()
        else if (t === "f" || t === "F") root.toggleFilters()
        else if (t === "[") {
          root.service.moveDemo(-1)
          scroller.contentY = 0
        } else if (t === "]") {
          root.service.moveDemo(1)
          scroller.contentY = 0
        }
      }

      Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: alertColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: alertColumn
          width: scroller.width
          spacing: Style.space(10)

          Column {
            width: parent.width
            spacing: Style.space(4)

            Row {
              width: parent.width
              spacing: Style.space(10)

              BrandMark {
                id: headingMark
                visible: root.service.alertCount === 0
                anchors.verticalCenter: parent.verticalCenter
                cell: 2
                ink: root.contentForeground
                pip: root.contentAccent
              }

              Text {
                id: headingIcon
                visible: root.service.alertCount > 0 && root.service.selectedIcon !== ""
                text: root.service.selectedIcon
                color: root.service.selectedUrgent ? root.contentUrgent : root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.display
                textFormat: Text.PlainText
              }

              Text {
                width: parent.width - parent.spacing - (headingMark.visible ? headingMark.width : headingIcon.implicitWidth)
                text: root.service.statusHeading()
                color: root.service.selectedUrgent ? root.contentUrgent : root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.heading
                font.bold: true
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
              }
            }

            Text {
              width: parent.width
              text: root.service.heroMeta()
              color: root.dim
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              wrapMode: Text.WordWrap
              textFormat: Text.PlainText
            }
          }

          AlertMap {
            id: footprint
            width: parent.width
            mapHeight: root.mapPixels
            layers: root.service.mapLayers
            focusRings: root.service.focusRings
            userLat: root.service.mapLat
            userLon: root.service.mapLon
            ink: root.contentForeground
            paper: Commons.Color.popups.background
            mark: root.contentAccent
            warning: root.contentUrgent
          }

          Text {
            width: parent.width
            visible: root.service.selected !== null
            text: {
              var caption = root.service.footprintCaption
              if (root.service.alertCount > 1)
                caption = caption !== "" ? strings.t("panel.mapCaption").arg(caption) : strings.t("panel.mapSelected")
              return caption
            }
            color: root.dim
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }

          Repeater {
            model: root.service.alerts

            Rectangle {
              required property var modelData
              required property int index
              width: alertColumn.width
              height: rowText.implicitHeight + Style.space(10)
              color: index === root.service.selectedIndex
                ? Style.selectedFillFor(root.contentForeground, Commons.Color.accent)
                : "transparent"
              border.width: 0
              radius: 0

              Rectangle {
                width: Style.space(3)
                height: parent.height
                color: root.severityColor(modelData)
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.service.selectIndex(index)
              }

              Column {
                id: rowText
                anchors.left: parent.left
                anchors.leftMargin: Style.space(12)
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(2)

                Row {
                  width: parent.width
                  spacing: Style.space(8)

                  Text {
                    text: modelData.icon || ""
                    color: root.severityColor(modelData)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.title
                    textFormat: Text.PlainText
                  }

                  Text {
                    width: parent.width - Style.space(28)
                    text: modelData.event
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                  }
                }

                Text {
                  width: parent.width
                  text: modelData.area
                  color: root.dim
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  textFormat: Text.PlainText
                }
              }
            }
          }

          Text {
            width: parent.width
            visible: root.service.responseLabel() !== ""
            text: root.service.responseLabel()
            color: root.severityColor(root.service.selected)
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.body
            font.bold: true
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }

          Text {
            width: parent.width
            visible: root.service.selected && root.service.selected.sender !== ""
            text: root.service.selected ? root.service.selected.sender : ""
            color: root.dim
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }

          Text {
            width: parent.width
            visible: root.service.selected && root.service.selected.instruction !== ""
            text: root.service.selected ? root.service.selected.instruction : ""
            color: root.contentForeground
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }

          Item {
            width: parent.width
            height: filterToggle.implicitHeight
            visible: root.service.alertCount > 0

            Text {
              id: filterToggle
              width: parent.width
              text: root.filtersOpen
                ? strings.t("filters.open")
                : (Commons.I18n.rightToLeft ? strings.t("filters.closedRtl") : strings.t("filters.closed")).arg(root.filterSummary())
              color: root.dim
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              textFormat: Text.PlainText
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.toggleFilters()
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(6)
            visible: root.filtersVisible

            Text {
              width: parent.width
              text: strings.t("filters.show")
              color: root.dim
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              textFormat: Text.PlainText
            }

            Toggle {
              width: parent.width
              label: strings.t("filters.warnings")
              description: strings.t("filters.warningDescription")
              checked: root.service.filter.warnings
              foreground: root.contentForeground
              fontFamily: root.contentFontFamily
              onClicked: root.setClass("showWarnings", !root.service.filter.warnings)
            }

            Toggle {
              width: parent.width
              label: strings.t("filters.watches")
              description: strings.t("filters.watchDescription")
              checked: root.service.filter.watches
              foreground: root.contentForeground
              fontFamily: root.contentFontFamily
              onClicked: root.setClass("showWatches", !root.service.filter.watches)
            }

            Toggle {
              width: parent.width
              label: strings.t("filters.advisories")
              description: strings.t("filters.advisoryDescription")
              checked: root.service.filter.advisories
              foreground: root.contentForeground
              fontFamily: root.contentFontFamily
              onClicked: root.setClass("showAdvisories", !root.service.filter.advisories)
            }

            Text {
              width: parent.width
              text: strings.t("filters.onlyThese")
              color: root.dim
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              textFormat: Text.PlainText
            }

            Text {
              width: parent.width
              text: root.service.filter.families.length === 0
                ? strings.t("filters.allProducts")
                : strings.t("filters.limited")
              color: root.dim
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
              textFormat: Text.PlainText
            }

            Flow {
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                model: root.familyChoices

                Rectangle {
                  required property var modelData
                  readonly property bool on: root.familySelected(modelData.id)
                  implicitWidth: familyLabel.implicitWidth + Style.space(12)
                  implicitHeight: familyLabel.implicitHeight + Style.space(8)
                  color: on
                    ? Style.selectedFillFor(root.contentForeground, Commons.Color.accent)
                    : "transparent"
                  border.width: 1
                  border.color: on ? root.contentAccent : Qt.rgba(root.dim.r, root.dim.g, root.dim.b, 0.45)
                  radius: 0

                  Text {
                    id: familyLabel
                    anchors.centerIn: parent
                    text: strings.t("family." + modelData.id, modelData.label)
                    color: on ? root.contentAccent : root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: on
                    textFormat: Text.PlainText
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleFamily(modelData.id)
                  }
                }
              }
            }
          }

          Text {
            width: parent.width
            visible: root.service.selected && root.service.selected.description !== ""
            text: root.service.selected ? root.service.selected.description : ""
            color: root.contentForeground
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }

          Text {
            width: parent.width
            text: root.service.footerText()
            color: root.dim
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
          }
        }
      }
    }
  }
}
