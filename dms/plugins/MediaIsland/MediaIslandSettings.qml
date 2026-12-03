import QtQuick
import qs.Common
import qs.Widgets
import qs.Services
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "mediaIsland"        // must match the "id" in plugin.json

    // ---- saving / loading (works with the PluginSettings helpers, falls back to PluginService) ----
    function saveVal(key, v) {
        if (typeof root.saveValue === "function") root.saveValue(key, v)
        else if (typeof PluginService !== "undefined") PluginService.savePluginData(pluginId, key, v)
    }
    function loadVal(key, def) {
        var v
        if (typeof root.loadValue === "function") v = root.loadValue(key, def)
        else if (typeof PluginService !== "undefined") v = PluginService.loadPluginData(pluginId, key, def)
        return (v === undefined || v === null) ? def : v
    }

    // ---- small round "reset to default" button ----
    component ResetButton: Rectangle {
        id: rb
        signal clicked()
        property bool active: true
        width: 32; height: 32; radius: 16
        color: ma.containsMouse && active ? Qt.alpha(Theme.primary, 0.25) : Qt.alpha(Theme.primary, 0.1)
        opacity: active ? 1 : 0.35
        StyledText {
            anchors.centerIn: parent
            text: "↺"
            color: Theme.primary
            font.pixelSize: 18
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            enabled: rb.active
            cursorShape: Qt.PointingHandCursor
            onClicked: rb.clicked()
        }
    }

    // ---- slider setting with a reset button ----
    component SliderRow: Rectangle {
        id: sr
        property string settingKey
        property string label
        property string description
        property real defaultValue: 0
        property real minimum: 0
        property real maximum: 100
        property string unit: ""
        property real value: defaultValue
        readonly property real ratio: maximum > minimum ? (value - minimum) / (maximum - minimum) : 0

        width: parent ? parent.width : 400
        height: col.implicitHeight + 24
        radius: 14
        color: Qt.alpha(Theme.surfaceContainerHigh, 0.6)

        Component.onCompleted: value = Number(root.loadVal(settingKey, defaultValue))

        function setValue(v) {
            v = Math.round(Math.max(minimum, Math.min(maximum, v)))
            if (v === value) return
            value = v
            root.saveVal(settingKey, v)
        }

        Column {
            id: col
            x: 14; y: 12
            width: parent.width - 28
            spacing: 6
            Row {
                width: parent.width
                spacing: 8
                Column {
                    width: parent.width - 40
                    spacing: 2
                    StyledText {
                        width: parent.width
                        text: sr.label
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                    }
                    StyledText {
                        width: parent.width
                        text: sr.description
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }
                ResetButton {
                    anchors.verticalCenter: parent.verticalCenter
                    active: sr.value !== sr.defaultValue
                    onClicked: sr.setValue(sr.defaultValue)
                }
            }
            Row {
                width: parent.width
                spacing: 12
                Item {
                    id: track
                    width: parent.width - 64
                    height: 28
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 6; radius: 3
                        color: Qt.alpha(Theme.surfaceText, 0.15)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width * sr.ratio; height: 6; radius: 3
                        color: Theme.primary
                    }
                    Rectangle {
                        width: 18; height: 18; radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: (track.width - width) * sr.ratio
                        color: Theme.primary
                    }
                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        function pick(mx) {
                            sr.setValue(sr.minimum + Math.max(0, Math.min(1, mx / width)) * (sr.maximum - sr.minimum))
                        }
                        onPressed: mouse => pick(mouse.x)
                        onPositionChanged: mouse => { if (pressed) pick(mouse.x) }
                    }
                }
                StyledText {
                    width: 52
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(sr.value) + (sr.unit !== "" ? " " + sr.unit : "")
                    color: Theme.primary
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                }
            }
        }
    }

    // ---- on/off setting with a reset button ----
    component ToggleRow: Rectangle {
        id: tr
        property string settingKey
        property string label
        property string description
        property bool defaultValue: true
        property bool value: defaultValue

        width: parent ? parent.width : 400
        height: Math.max(tcol.implicitHeight, 36) + 24
        radius: 14
        color: Qt.alpha(Theme.surfaceContainerHigh, 0.6)

        Component.onCompleted: value = root.loadVal(settingKey, defaultValue) !== false

        function setValue(v) {
            if (v === value) return
            value = v
            root.saveVal(settingKey, v)
        }

        Row {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 28
            spacing: 8
            Column {
                id: tcol
                width: parent.width - 32 - 56 - 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: parent.width
                    text: tr.label
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    wrapMode: Text.WordWrap
                }
                StyledText {
                    width: parent.width
                    text: tr.description
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.WordWrap
                }
            }
            Rectangle {
                id: sw
                width: 52; height: 30; radius: 15
                anchors.verticalCenter: parent.verticalCenter
                color: tr.value ? Theme.primary : Qt.alpha(Theme.surfaceText, 0.2)
                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    x: tr.value ? sw.width - width - 4 : 4
                    color: tr.value ? Theme.onPrimary : Theme.surfaceText
                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tr.setValue(!tr.value)
                }
            }
            ResetButton {
                anchors.verticalCenter: parent.verticalCenter
                active: tr.value !== tr.defaultValue
                onClicked: tr.setValue(tr.defaultValue)
            }
        }
    }

    StyledText {
        width: parent.width
        text: "Glass Island"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        text: "Changes apply instantly. Use ↺ next to a setting to restore its default."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    // ---------------- size ----------------
    StyledText { width: parent.width; text: "Size"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.primary }
    SliderRow {
        settingKey: "compactScale"; label: "Compact island size"
        description: "Size of the small pill shown when you are not hovering."
        defaultValue: 100; minimum: 70; maximum: 160; unit: "%"
    }
    SliderRow {
        settingKey: "expandScale"; label: "Expanded (hover) size"
        description: "Size of the full player that opens on hover."
        defaultValue: 100; minimum: 70; maximum: 140; unit: "%"
    }

    // ---------------- animation ----------------
    StyledText { width: parent.width; text: "Animation"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.primary }
    SliderRow {
        settingKey: "expandSpeed"; label: "Expand / collapse speed"
        description: "How fast the island grows and shrinks."
        defaultValue: 100; minimum: 40; maximum: 220; unit: "%"
    }
    SliderRow {
        settingKey: "bounciness"; label: "Bounciness"
        description: "Higher = springier, lower = calmer."
        defaultValue: 100; minimum: 40; maximum: 250; unit: "%"
    }
    SliderRow {
        settingKey: "fadeMs"; label: "Fade in / out time"
        description: "How long the island takes to appear or hide."
        defaultValue: 150; minimum: 0; maximum: 600; unit: "ms"
    }
    SliderRow {
        settingKey: "hideDelayMs"; label: "Hide delay"
        description: "Grace period after the media closes before the island hides."
        defaultValue: 250; minimum: 0; maximum: 2000; unit: "ms"
    }
    SliderRow {
        settingKey: "wavePeriodMs"; label: "Progress wave period"
        description: "Time for the wave to travel one length (lower = faster)."
        defaultValue: 900; minimum: 300; maximum: 3000; unit: "ms"
    }
    SliderRow {
        settingKey: "waveAmp"; label: "Progress wave height"
        description: "0 gives a straight line even while playing."
        defaultValue: 3; minimum: 0; maximum: 8; unit: "px"
    }
    ToggleRow {
        settingKey: "spinCookie"; label: "Spin cover art"
        description: "Rotate the cookie-shaped cover while playing."
        defaultValue: true
    }
    SliderRow {
        settingKey: "cookieSpinSec"; label: "Cover rotation time"
        description: "Seconds for one full turn (lower = faster)."
        defaultValue: 16; minimum: 4; maximum: 40; unit: "s"
    }

    // ---------------- bubble (no background) ----------------
    StyledText { width: parent.width; text: "Bubble (no background)"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.primary }
    StyledText {
        width: parent.width
        text: "The soft colour bubbles that float in the hover view when the media has no cover art."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
    SliderRow {
        settingKey: "bubbleCount"; label: "Number of bubbles"
        description: "How many bubbles float around (3 is the original look)."
        defaultValue: 3; minimum: 1; maximum: 12; unit: ""
    }
    SliderRow {
        settingKey: "bubbleScale"; label: "Bubble size"
        description: "How big the floating bubbles are."
        defaultValue: 100; minimum: 30; maximum: 200; unit: "%"
    }
    SliderRow {
        settingKey: "bubbleSpeed"; label: "Bubble speed"
        description: "How fast the bubbles drift around."
        defaultValue: 100; minimum: 20; maximum: 300; unit: "%"
    }
    SliderRow {
        settingKey: "bubbleOpacity"; label: "Bubble opacity"
        description: "0 hides the bubbles, higher makes them stronger."
        defaultValue: 100; minimum: 0; maximum: 180; unit: "%"
    }
    SliderRow {
        settingKey: "bubbleBlur"; label: "Bubble softness"
        description: "How much the bubbles blur into each other (0 = sharp edges)."
        defaultValue: 100; minimum: 0; maximum: 100; unit: "%"
    }
    ToggleRow {
        settingKey: "bubbleSheen"; label: "Glass shine"
        description: "The light highlight along the top of the hover view."
        defaultValue: true
    }

    // ---------------- behaviour ----------------
    StyledText { width: parent.width; text: "Behaviour"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.primary }
    ToggleRow {
        settingKey: "hideForOsd"; label: "Step aside for popups (OSD)"
        description: "Hide the island while any DMS on-screen display is showing (volume, brightness, caps lock...)."
        defaultValue: true
    }
    SliderRow {
        settingKey: "osdPollMs"; label: "Popup check interval"
        description: "How often to look for a DMS popup (volume, brightness, caps lock...). Lower = the island steps aside faster, higher = lighter on CPU."
        defaultValue: 100; minimum: 50; maximum: 1500; unit: "ms"
    }
}
