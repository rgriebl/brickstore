// Copyright (C) 2004-2026 Robert Griebl
// SPDX-License-Identifier: GPL-3.0-only

import Mobile
import QtQuick.Window


Dialog {
    id: root
    modal: true
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Overlay.overlay ? Overlay.overlay.width * ((Style.smallSize || root.forceFullscreen) ? 1 : relativeWidth) : 0
    height: Overlay.overlay ? Overlay.overlay.height * ((Style.smallSize || root.forceFullscreen) ? 1 : relativeHeight) : 0

    property bool forceFullscreen: false

    property real relativeWidth: .75
    property real relativeHeight: .75

    property bool keepPaddingInSmallMode: false

    focus: true

    property int defaultTopPadding: 0
    property int defaultLeftPadding: 0
    property int defaultRightPadding: 0
    property int defaultBottomPadding: 0
    property int defaultFooterLeftPadding: 0
    property int defaultFooterRightPadding: 0
    property Item defaultHeader: null
    // false, if the footer has no effect on the layout (the default footer is a DialogButtonBox,
    // which hides itself if the dialog has no buttons)
    property bool footerHasPadding: false
    property real defaultBackgroundRadius: 0

    property Item smallHeader: HeaderBar {
        width: root.width
        visible: root.header === this
        title: root.title

        leftPadding: SafeArea.margins.left
        rightPadding: SafeArea.margins.right

        leftItem: ToolButton {
            icon.name: "go-previous"
            onClicked: root.close()
        }
    }

    GatedConnections {
        realTarget: Style
        function onSmallSizeChanged() {
            root.switchSmallStyle()
        }
    }

    GatedConnections {
        realTarget: root.SafeArea
        function onMarginsChanged() {
            root.switchSmallStyle()
        }
    }
    Component.onCompleted: {
        if (header && ('textFormat' in header))
            header.textFormat = Text.RichText
        defaultBackgroundRadius = (background && ('radius' in background)) ? background.radius : -1
        switchSmallStyle()
    }
    function switchSmallStyle() {
        if (Style.smallSize || root.forceFullscreen) {
            if (!defaultHeader) {
                footerHasPadding = !!footer && !(('count' in footer) && (footer.count === 0))
                defaultHeader = header
                defaultTopPadding = topPadding
                defaultLeftPadding = leftPadding
                defaultRightPadding = rightPadding
                if (root.footerHasPadding) {
                    defaultFooterLeftPadding = footer.leftPadding
                    defaultFooterRightPadding = footer.rightPadding
                    defaultBottomPadding = footer.bottomPadding
                } else {
                    defaultBottomPadding = bottomPadding
                }
            }
            header = smallHeader
            if (keepPaddingInSmallMode) {
                topPadding = defaultTopPadding / 2
                leftPadding = defaultLeftPadding / 2 + SafeArea.margins.left
                rightPadding = defaultRightPadding / 2 + SafeArea.margins.right
                if (root.footerHasPadding) {
                    footer.leftPadding = SafeArea.margins.left
                    footer.rightPadding = SafeArea.margins.right
                    footer.bottomPadding = SafeArea.margins.bottom
                } else {
                    bottomPadding = defaultBottomPadding / 2 + SafeArea.margins.bottom
                }
            } else {
                topPadding = 0
                leftPadding = SafeArea.margins.left
                rightPadding = SafeArea.margins.right
                if (root.footerHasPadding) {
                    footer.leftPadding = SafeArea.margins.left
                    footer.rightPadding = SafeArea.margins.right
                    footer.bottomPadding = SafeArea.margins.bottom
                } else {
                    bottomPadding = SafeArea.margins.bottom
                }
            }
            if (defaultBackgroundRadius >= 0) {
                background.radius = 0
            }
        } else {
            if (defaultHeader) {
                header = defaultHeader
                topPadding = defaultTopPadding
                leftPadding = defaultLeftPadding
                rightPadding = defaultRightPadding

                if (root.footerHasPadding) {
                    footer.leftPadding = defaultFooterLeftPadding
                    footer.rightPadding = defaultFooterRightPadding
                    footer.bottomPadding = defaultBottomPadding
                } else {
                    bottomPadding = defaultBottomPadding
                }
            }
            if (defaultBackgroundRadius >= 0) {
                background.radius = defaultBackgroundRadius
            }
        }
    }
}
