import QtQuick
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Every app on one grid. Type to narrow it, arrows to move, Enter to launch.
Item {
  id: root

  property var appLibrary: null
  property var dock: null

  property bool opened: false
  // While an app is dragged out toward the dock, the grid steps aside so the
  // dock shows through, and the app's icon follows the pointer. The grid keeps
  // the pointer for as long as the button is held, and tells the dock where it
  // is.
  property bool dragging: false
  property var dragEntry: null
  property point dragPoint
  // The app waiting on the user to confirm uninstalling it.
  property var uninstallEntry: null
  // The app whose menu is open, and where it opened.
  property var menuEntry: null
  property point menuPoint
  property string filterText: ""
  property int selectedIndex: 0
  property int currentPage: 0
  property bool animatePage: false
  property real wheelAccumY: 0
  property int lastWheelDir: 0
  property double lastWheelEventAt: 0
  property double wheelCooldownUntil: 0
  property var apps: []

  readonly property int iconSize: Math.round(80 * Style.fontScale)
  readonly property int labelHeight: Math.ceil(labelMetrics.height) * 2
  readonly property int cellGutter: Style.spacing.sm
  readonly property int cellPadding: Style.space(18)
  readonly property int cellWidth: Math.round(iconSize * 3.1)
  readonly property int cellHeight: cellPadding * 2 + iconSize + Style.spacing.md + labelHeight
  readonly property int maxColumns: 7
  readonly property int visibleRows: 5
  readonly property int borderWidth: 0
  readonly property int contentMargin: Style.space(48)
  readonly property int inset: contentMargin
  readonly property int headerHeight: Math.max(Style.space(40), Style.font.heading + Style.spacing.controlPaddingY * 2)
  readonly property int headerSpacing: Style.space(56)

  // Fullscreen frosted surface with wide horizontal icon spacing and multi-page support.
  readonly property int cardWidth: panel.width
  readonly property int cardHeight: panel.height
  readonly property int availableWidth: Math.max(cellWidth, panel.width - inset * 2)
  readonly property int columns: Math.max(1, Math.min(maxColumns, Math.floor(availableWidth / cellWidth)))
  readonly property int gridWidth: columns * cellWidth
  readonly property int availableGridHeight: Math.max(
    cellHeight,
    panel.height - inset * 2 - headerHeight - headerSpacing
  )
  readonly property int rowsPerPage: Math.max(1, Math.min(visibleRows, Math.floor(availableGridHeight / cellHeight)))
  readonly property int gridAreaHeight: rowsPerPage * cellHeight
  readonly property int pageSize: Math.max(1, columns * rowsPerPage)
  readonly property int pageCount: Math.max(1, Math.ceil(apps.length / pageSize))
  readonly property int contentBlockHeight: headerHeight + headerSpacing + gridAreaHeight

  function goToPage(page, animate) {
    var clamped = Math.max(0, Math.min(page, root.pageCount - 1))
    root.animatePage = animate !== false
    root.currentPage = clamped
  }

  function stepPage(delta) {
    if (root.pageCount <= 1) return
    var nextPage = Math.max(0, Math.min(root.pageCount - 1, root.currentPage + delta))
    if (nextPage === root.currentPage) return
    root.goToPage(nextPage, true)
    root.selectedIndex = Math.min(root.apps.length - 1, nextPage * root.pageSize)
  }

  function syncPageToSelection(animate) {
    if (root.apps.length === 0) return
    var targetPage = Math.floor(root.selectedIndex / root.pageSize)
    if (targetPage !== root.currentPage) root.goToPage(targetPage, animate)
  }

  function handleWheel(wheel) {
    wheel.accepted = true
    if (root.pageCount <= 1 || root.dragging) return

    var dx = wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : (wheel.angleDelta.x / 8.0)
    var dy = wheel.pixelDelta.y !== 0 ? wheel.pixelDelta.y : (wheel.angleDelta.y / 8.0)
    // Ignore horizontal two-finger swipes completely; only vertical up/down flips pages.
    if (Math.abs(dx) > Math.abs(dy) || dy === 0) return

    var now = Date.now()
    if (now - root.lastWheelEventAt > 180 || dy * root.wheelAccumY < 0) {
      root.wheelAccumY = 0
    }
    root.lastWheelEventAt = now

    if (now < root.wheelCooldownUntil) {
      if (dy * root.lastWheelDir < 0) {
        root.wheelCooldownUntil = 0
      } else {
        return
      }
    }

    root.wheelAccumY += dy
    if (Math.abs(root.wheelAccumY) < 10) return

    var dir = root.wheelAccumY < 0 ? 1 : -1
    root.lastWheelDir = root.wheelAccumY < 0 ? -1 : 1
    root.wheelAccumY = 0
    root.wheelCooldownUntil = now + 280
    root.stepPage(dir)
  }

  function open() {
    root.selectedIndex = 0
    root.wheelAccumY = 0
    root.wheelCooldownUntil = 0
    if (root.appLibrary) root.appLibrary.refreshIcons()
    // The cells from last time are reused when nothing changed, so the grid
    // opens with its icons already drawn.
    if (root.appsStale || root.filterText !== "" || root.apps.length === 0) {
      root.filterText = ""
      root.rebuild()
    } else {
      root.goToPage(0, false)
    }
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    if (root.dragging && root.dock) root.dock.endExternalDrag()
    root.opened = false
    root.uninstallEntry = null
    root.dragging = false
    root.dragEntry = null
    root.menuEntry = null
  }

  function dragTo(entry, point) {
    if (!root.dragging) {
      root.menuEntry = null
      root.dragEntry = entry
      root.dragging = true
    }
    root.dragPoint = point
    if (root.dock) root.dock.moveExternalDrag(panel.screen, point.x, point.y)
  }

  function dropDrag() {
    var entry = root.dragEntry
    if (entry && root.dock) root.dock.dropExternalDrag(panel.screen, root.dragPoint.x, root.dragPoint.y, String(entry.id || ""))
    root.close()
  }

  function requestUninstall(entry) {
    if (!entry) return
    root.menuEntry = null
    uninstallConfirm.selectedIndex = 1
    root.uninstallEntry = entry
  }

  function cancelUninstall() {
    root.uninstallEntry = null
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function confirmUninstall() {
    var entry = root.uninstallEntry
    root.uninstallEntry = null
    // The grid stays open: the app drops out of it once it is gone, and only
    // an uninstall that needs a terminal closes it.
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    if (entry && root.appLibrary) root.appLibrary.remove(entry.id, root.appLibrary.entryName(entry))
  }

  function openMenu(entry, point) {
    root.menuEntry = entry
    root.menuPoint = point
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  // Apps came or went while the grid is open: keep the user where they were.
  // Paged, so the place to keep is the page rather than a scroll offset.
  function refresh() {
    var page = root.currentPage
    root.rebuild()
    root.goToPage(Math.min(page, root.pageCount - 1), false)
  }

  function rebuild() {
    root.appsStale = false
    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []
    root.apps = rows.map(function(row) { return row.entry })
    root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.apps.length - 1))
    root.goToPage(0, false)
  }

  function setFilter(text) {
    root.filterText = text
    root.selectedIndex = 0
    root.rebuild()
  }

  function select(delta) {
    if (root.apps.length === 0) return
    root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, root.selectedIndex + delta))
    root.syncPageToSelection(true)
  }

  function launch(index) {
    var entry = root.apps[index]
    if (!entry || !root.appLibrary) return
    root.close()
    if (root.dock) root.dock.launchEntry(entry)
    else root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
  }

  FontMetrics {
    id: labelMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
  }

  // Apps installed or removed while the grid is closed are picked up when it
  // next opens.
  property bool appsStale: false

  Connections {
    target: root.appLibrary
    function onAppsChanged() {
      if (root.opened) root.refresh()
      else root.appsStale = true
    }
    function onRemovalNeedsTerminal() {
      if (root.opened) root.close()
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-dock-apps"

    BorderSurface {
      id: card
      anchors.fill: parent
      radius: 0
      color: Util.alpha(Commons.Color.menu.background, 0.58)
      borderSpec: Border.none()
      padding: 0
      opacity: root.dragging ? 0 : 1

      Behavior on opacity {
        id: cardFade
        NumberAnimation { duration: Style.duration(cardFade.targetValue > 0 ? 150 : 100); easing.type: Easing.OutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
          if (root.menuEntry) root.menuEntry = null
          else root.close()
        }
        onWheel: function(wheel) { root.handleWheel(wheel) }
      }

      ConfirmDialog {
        id: uninstallConfirm

        anchors.fill: parent
        opened: !!root.uninstallEntry
        z: 10
        message: Commons.I18n.t("common.uninstallConfirm").arg(root.uninstallEntry && root.appLibrary ? root.appLibrary.entryName(root.uninstallEntry) : "")
        confirmText: Commons.I18n.t("common.uninstall")
        background: Commons.Color.menu.background
        foreground: Commons.Color.menu.text
        scrim: Commons.Color.menu.scrim
        selectedBackground: Commons.Color.menu.selectedBackground
        selectedText: Commons.Color.menu.selectedText
        fontFamily: Style.font.menuFamily
        cornerRadius: Style.cornerRadius
        onCanceled: root.cancelUninstall()
        onConfirmed: root.confirmUninstall()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (root.uninstallEntry) {
            if (uninstallConfirm.handleKey(event)) event.accepted = true
            return
          }
          if (event.key === Qt.Key_Delete) {
            root.requestUninstall(root.apps[root.selectedIndex])
          } else if (event.key === Qt.Key_Escape) {
            if (root.menuEntry) root.menuEntry = null
            else if (root.filterText) root.setFilter("")
            else root.close()
          } else if (event.key === Qt.Key_PageUp) {
            root.stepPage(-1)
          } else if (event.key === Qt.Key_PageDown) {
            root.stepPage(1)
          } else if (Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText))
          } else if (Util.readingKey(event) === Qt.Key_Left) {
            root.select(-1)
          } else if (Util.readingKey(event) === Qt.Key_Right) {
            root.select(1)
          } else if (event.key === Qt.Key_Up) {
            root.select(-root.columns)
          } else if (event.key === Qt.Key_Down) {
            root.select(root.columns)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.launch(root.selectedIndex)
          } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
            root.setFilter(root.filterText + event.text)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        id: contentColumn
        width: root.gridWidth
        height: root.contentBlockHeight
        anchors.centerIn: parent
        spacing: 0

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.min(Style.space(480), parent.width - root.cellGutter * 2)
          height: root.headerHeight
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.menu.text, 0.08)

          MouseArea {
            anchors.fill: parent
            onClicked: {
              root.menuEntry = null
              keyCatcher.forceActiveFocus()
            }
          }

          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.spacing.controlPaddingX
            anchors.rightMargin: Style.spacing.controlPaddingX
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.filterText || Commons.I18n.t("dock.searchApps")
            color: Commons.Color.menu.text
            opacity: root.filterText ? 1 : 0.58
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }
        }

        Item {
          width: 1
          height: root.headerSpacing
        }

        Item {
          width: parent.width
          height: root.gridAreaHeight

          MouseArea {
            z: 5
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: function(wheel) { root.handleWheel(wheel) }
          }

          Item {
            id: pager
            anchors.fill: parent
            clip: true

            Item {
              id: pagesTrack
              width: pager.width
              height: pager.height * Math.max(1, root.pageCount)
              y: -root.currentPage * pager.height

              Behavior on y {
                enabled: root.animatePage
                NumberAnimation {
                  duration: Style.duration(200)
                  easing.type: Easing.Bezier
                  easing.bezierCurve: Style.easeOut
                }
              }

              Repeater {
                model: root.apps.length > 0 ? root.pageCount : 0

                delegate: Item {
                  id: pageItem

                  required property int index
                  readonly property int startIndex: index * root.pageSize
                  readonly property int itemCount: Math.max(0, Math.min(root.pageSize, root.apps.length - startIndex))

                  x: 0
                  y: index * pager.height
                  width: pager.width
                  height: pager.height

                  MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: {
                      if (root.menuEntry) root.menuEntry = null
                      else root.close()
                    }
                  }

              Repeater {
                model: pageItem.itemCount

                delegate: Item {
                  id: cell

                  required property int index
                  readonly property int appIndex: pageItem.startIndex + index
                  readonly property var modelData: appIndex < root.apps.length ? root.apps[appIndex] : null
                  readonly property bool selected: appIndex === root.selectedIndex
                  property point pressPoint
                  // A press that wanders is a drag in the making, not a click.
                  property bool moved: false

                  x: (index % root.columns) * root.cellWidth
                  y: Math.floor(index / root.columns) * root.cellHeight
                  width: root.cellWidth
                  height: root.cellHeight

                  Image {
                    id: icon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.cellPadding
                    width: root.iconSize
                    height: root.iconSize
                    sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                    source: cell.modelData && root.appLibrary ? root.appLibrary.iconSource(cell.modelData.icon) : ""
                    fillMode: Image.PreserveAspectFit
                    // Loaded with the cell, from Qt's image cache after the first
                    // open, so icons do not pop in after the grid has appeared.
                    asynchronous: false
                    smooth: true
                    mipmap: true
                  }

                  // The selection marks the app's name, not the whole cell.
                  Rectangle {
                    anchors.centerIn: label
                    width: Math.min(label.width + Style.spacing.md * 2, label.contentWidth + Style.spacing.md * 2)
                    height: label.contentHeight + Style.spacing.xs * 2
                    radius: Style.cornerRadius
                    color: cell.selected ? Commons.Color.menu.selectedBackground : "transparent"
                  }

                  Text {
                    id: label
                    anchors.top: icon.bottom
                    anchors.topMargin: Style.spacing.md
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(Style.space(140), parent.width - (root.cellGutter + Style.spacing.md) * 2)
                    textFormat: Text.PlainText
                    text: cell.modelData && root.appLibrary ? root.appLibrary.entryName(cell.modelData) : ""
                    color: cell.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                    font.family: Style.font.menuFamily
                    font.pixelSize: Style.font.body
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignTop
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                  }

                  MouseArea {
                    id: hitArea
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: icon.y - Style.space(4)
                    width: Math.max(root.iconSize + Style.space(12), Math.min(label.width, label.contentWidth) + Style.spacing.md * 2)
                    height: (label.y + label.contentHeight) - icon.y + Style.space(10)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    // The grid would otherwise take a dragging press for a scroll.
                    preventStealing: true
                    onContainsMouseChanged: if (containsMouse && !root.dragging && !root.menuEntry && cell.modelData) root.selectedIndex = cell.appIndex
                    onPressed: function(event) {
                      cell.moved = false
                      cell.pressPoint = Qt.point(event.x, event.y)
                    }
                    onPositionChanged: function(event) {
                      if (!(pressedButtons & Qt.LeftButton) || !cell.modelData) return
                      if (!cell.moved && Math.hypot(event.x - cell.pressPoint.x, event.y - cell.pressPoint.y) > Style.space(4)) cell.moved = true
                      if (cell.moved) root.dragTo(cell.modelData, hitArea.mapToItem(panel.contentItem, event.x, event.y))
                    }
                    onReleased: function(event) {
                      if (root.dragging && event.button === Qt.LeftButton) root.dropDrag()
                    }
                    onCanceled: if (root.dragging) root.close()
                    onClicked: function(event) {
                      if (cell.moved || !cell.modelData) return
                      root.selectedIndex = cell.appIndex
                      if (event.button === Qt.RightButton) {
                        root.openMenu(cell.modelData, hitArea.mapToItem(panel.contentItem, event.x, event.y))
                        return
                      }
                      if (root.menuEntry) {
                        root.menuEntry = null
                        return
                      }
                      root.launch(cell.appIndex)
                    }
                  }
                }
              }
              }
              }
            }
          }

          Text {
            anchors.centerIn: parent
            visible: root.apps.length === 0
            textFormat: Text.PlainText
            text: Commons.I18n.t("dock.noAppsMatch").arg(root.filterText)
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.title
          }
        }
      }

      Column {
        anchors.right: parent.right
        anchors.rightMargin: Style.space(40)
        y: contentColumn.y + root.headerHeight + root.headerSpacing + (root.gridAreaHeight - height) / 2
        width: Style.space(16)
        spacing: Style.space(10)
        opacity: root.pageCount > 1 && root.apps.length > 0 ? 1 : 0

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
        }

        Repeater {
          model: root.pageCount

          delegate: Rectangle {
            id: dot

            required property int index
            readonly property bool active: index === root.currentPage

            anchors.horizontalCenter: parent.horizontalCenter
            width: Style.space(8)
            height: active ? Style.space(22) : Style.space(8)
            radius: width / 2
            color: active ? Commons.Color.menu.text : Util.alpha(Commons.Color.menu.text, 0.3)

            Behavior on height {
              NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
            }
            Behavior on color {
              ColorAnimation { duration: Style.duration(150) }
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -Style.space(4)
              cursorShape: Qt.PointingHandCursor
              enabled: root.pageCount > 1
              onClicked: {
                root.menuEntry = null
                root.goToPage(dot.index, true)
                root.selectedIndex = Math.min(root.apps.length - 1, dot.index * root.pageSize)
              }
            }
          }
        }
      }
    }
    // The dragged app's icon, under the pointer.
    Image {
      visible: root.dragging && !!root.dragEntry
      x: root.dragPoint.x - width / 2
      y: root.dragPoint.y - height / 2
      width: root.iconSize
      height: root.iconSize
      sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
      source: root.dragEntry && root.appLibrary ? root.appLibrary.iconSource(root.dragEntry.icon) : ""
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
    }

    // Right-click on an app: open it, or keep it in the dock or take it out.
    BorderSurface {
      id: menu
      objectName: "appGridMenu"

      readonly property var entry: root.menuEntry
      readonly property bool pinned: !!entry && !!root.dock && root.dock.isPinned(String(entry.id || ""))

      visible: !!entry && !root.dragging
      width: Math.max(Style.space(160), menuColumn.implicitWidth) + padding * 2
      height: menuColumn.implicitHeight + padding * 2
      // Opens along the reading direction from the pointer.
      x: LayoutMirroring.enabled
        ? Math.max(Style.gapsOut, root.menuPoint.x - width)
        : Math.min(root.menuPoint.x, panel.width - width - Style.gapsOut)
      y: Math.min(root.menuPoint.y, panel.height - height - Style.gapsOut)
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
      padding: Style.spacing.sm

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
      }

      Column {
        id: menuColumn
        x: menu.contentLeftInset
        y: menu.contentTopInset
        width: menu.width - menu.contentLeftInset - menu.contentRightInset

        MenuRow {
          text: Commons.I18n.t("dock.open")
          onTriggered: {
            var entry = menu.entry
            root.close()
            if (entry && root.dock) root.dock.launchEntry(entry)
            else if (entry && root.appLibrary) root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
          }
        }

        MenuRow {
          visible: !!root.dock
          text: menu.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
          onTriggered: {
            if (root.dock && menu.entry) root.dock.setPinned(String(menu.entry.id || ""), !menu.pinned)
            root.menuEntry = null
          }
        }

        MenuRow {
          text: Commons.I18n.t("dock.uninstall")
          onTriggered: root.requestUninstall(menu.entry)
        }
      }
    }
  }

  component MenuRow: Rectangle {
    id: row

    property string text: ""
    signal triggered()

    width: parent ? parent.width : 0
    height: visible ? Style.spacing.popupRowHeight : 0
    radius: Style.cornerRadius
    color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

    Text {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.leftMargin: Style.spacing.controlPaddingX
      textFormat: Text.PlainText
      text: row.text
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.triggered()
    }
  }
}
