// Copyright (C) 2004-2026 Robert Griebl
// SPDX-License-Identifier: GPL-3.0-only

pragma ComponentBehavior: Bound

import Mobile
import BrickStore as BS
import BrickLink as BL


Control {
    id: root

    property BL.Item currentItem: BL.BrickLink.noItem

    // When multiSelect is true, tapping an item toggles it in selectedItems instead of just
    // making it the current item.
    property bool multiSelect: false
    property var selectedItems: []

    signal itemSelected(item : BL.Item)

    function itemKey(item : BL.Item) : string {
        return item.itemType.id + item.id
    }
    function isSelected(item : BL.Item) : bool {
        const key = itemKey(item)
        return selectedItems.some(function(i) { return itemKey(i) === key })
    }
    function toggleSelected(item : BL.Item) {
        const key = itemKey(item)
        if (isSelected(item))
            selectedItems = selectedItems.filter(function(i) { return itemKey(i) !== key })
        else
            selectedItems = selectedItems.concat([item])
    }
    function clearSelection() {
        selectedItems = []
    }

    property alias zoom: zoom.value
    property alias filterText: filter.text
    property alias filterWithoutInventory: itemListModel.filterWithoutInventory
    property alias model: itemListModel

    // show a rendering of the part, if BrickLink has no image (e.g. it cannot be reached)
    property bool useFallbackImages: false

    ColumnLayout {
        anchors.fill: parent

        RowLayout {
            Layout.topMargin: 8
            Layout.leftMargin: 8
            Layout.rightMargin: 8

            TextField {
                id: filter
                Layout.fillWidth: true
                placeholderText: qsTr("Filter")
            }
            SpinBox {
                id: zoom
                from: 50
                to: 500
                value: 100
                stepSize: 25
                textFromValue: function(value, locale) { return value + "%" }
            }
        }
        GridView {
            id: itemList

            Layout.fillWidth: true
            Layout.fillHeight: true

            FontMetrics { id: fm; font: root.font }

            property int labelHeight: fm.height + 8

            clip: true
            cellWidth: zoom.value / 100 * Screen.pixelDensity * 20 // 20mm
            cellHeight: cellWidth * 3 / 4 + labelHeight
            cacheBuffer: cellHeight
            ScrollIndicator.vertical: ScrollIndicator { minimumSize: 0.05 }

            model: BL.ItemModel {
                id: itemListModel
                filterWithoutInventory: false
                filterText: root.filterText

                Component.onCompleted: { sort(1, Qt.AscendingOrder) }
            }

            delegate: MouseArea {
                id: delegate
                width: (GridView.view as GridView).cellWidth
                height: (GridView.view as GridView).cellHeight
                required property string id
                required property string name
                required property var itemPointer
                property BL.Item blitem: BL.BrickLink.item(delegate.itemPointer)
                property BL.Picture pic: BL.BrickLink.picture(delegate.blitem, delegate.blitem.defaultColor)
                property bool highlighted: root.multiSelect ? root.isSelected(delegate.blitem)
                                                            : (root.currentItem === delegate.blitem)

                PictureImage {
                    anchors.fill: parent
                    anchors.bottomMargin: itemList.labelHeight
                    picture: delegate.pic
                    useFallback: root.useFallbackImages
                    Rectangle {
                        visible: delegate.highlighted
                        anchors.fill: parent
                        color: "transparent"
                        border.color: Style.primaryColor
                        border.width: 3
                    }
                }
                Label {
                    leftPadding: 4
                    rightPadding: 4
                    width: parent.width
                    height: itemList.labelHeight
                    anchors.bottom: parent.bottom
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 5
                    clip: true
                    text: delegate.id
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    background: Rectangle {
                        visible: delegate.highlighted
                        color: Style.primaryColor
                    }
                }
                onClicked: {
                    if (root.multiSelect)
                        root.toggleSelected(blitem)
                    root.currentItem = blitem
                    root.itemSelected(blitem)
                }
            }

            PinchHandler {
                target: null

                property real startScale

                grabPermissions: PointerHandler.CanTakeOverFromAnything

                onActiveChanged: {
                    if (active)
                    startScale = zoom.value / 100
                }
                onActiveScaleChanged: {
                    if (active)
                    zoom.value = startScale * activeScale * 100
                }
            }
        }
    }
}
