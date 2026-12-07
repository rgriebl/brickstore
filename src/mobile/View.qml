// Copyright (C) 2004-2026 Robert Griebl
// SPDX-License-Identifier: GPL-3.0-only

pragma ComponentBehavior: Bound

import Mobile
import Qt.labs.qmlmodels
import BrickStore as BS
import BrickLink as BL
import Scanner as Scanner

Page {
    id: root
    padding: 0
    title: document?.fileName.length ? document.fileName : (document?.title.length ? document.title : qsTr("Untitled"))

    required property BS.Document document

    property var goHomeFunction

    // Looks up an item by its id, trying the most common item-types first.
    function findItemById(itemId : string) {
        const id = itemId.trim()
        if (id.length) {
            for (const typeId of ["P", "S", "M", "G", "B", "C", "I", "O"]) {
                const item = BL.BrickLink.item(typeId, id)
                if (!item.isNull)
                    return item
            }
        }
        return BL.BrickLink.item("P", "")   // null item
    }

    // Adds a new row for the item and selects it. If no (valid) color is given, the first valid
    // color of the item is used. New rows default to the used condition. With extendSelection
    // set, the new row is added to the current selection instead of replacing it.
    function addItemRow(newItem, color, extendSelection) {
        let newColor = (color && !color.isNull) ? color : BL.BrickLink.color(0)
        if ((!color || color.isNull) && newItem.itemType.hasColors) {
            let knownColors = newItem.knownColors
            if (knownColors.length > 0)
                newColor = knownColors[0]
        }

        let lotIndex = root.document.lots.add(newItem, newColor, BL.BrickLink.Condition.Used)
        // lots.add() returns an index that is independent of sorting and filtering, but the table
        // needs the row as it is shown in the view (-1 if the new lot is filtered out)
        let row = root.document.lots.visibleIndexOf(lotIndex)
        if (row !== -1) {
            table.selectionModel.select(table.model.index(row, 0),
                                        ItemSelectionModel.Rows
                                        | (extendSelection ? ItemSelectionModel.Select
                                                           : ItemSelectionModel.ClearAndSelect))
            // the table doesn't know about the new row until its next layout pass, so scrolling
            // right away would do nothing when the view is already full
            table.forceLayout()
            table.positionViewAtRow(row, TableView.Contain)
            Qt.callLater(function() { table.positionViewAtRow(row, TableView.Contain) })
        }
    }

    DialogLoader {
        id: infoDialog
        autoUnload: false

        Component {
            id: infoDialogComponent
            SelectionInfoDialog { documentActions: true }
        }
        sourceComponent: infoDialogComponent

        onOpened: {
            item.statistics = root.document.statistics()
            item.selection = root.document.selectedLots
        }
    }

    // actions from the long-press menu of the lists in the info dialog
    Connections {
        target: infoDialog.item

        function onAddItemRequested(newItem, color) {
            infoDialog.item.close()
            root.addItemRow(newItem, color)
        }
        function onPartOutRequested(partOutItem) {
            partOutDialog.partOutItem = partOutItem
            partOutDialog.open()
        }
    }

    DialogLoader {
        id: partOutDialog

        property var partOutItem: BL.BrickLink.noItem

        Component {
            id: partOutComponent

            AutoSizingDialog {
                id: partOutRoot
                title: qsTr("Part out")
                keepPaddingInSmallMode: true
                standardButtons: DialogButtonBox.Cancel | DialogButtonBox.Ok

                property alias quantity: partOutWidget.quantity
                property alias condition: partOutWidget.condition
                property alias extraParts: partOutWidget.extraParts
                property alias partOutTraits: partOutWidget.partOutTraits

                ImportInventoryWidget {
                    id: partOutWidget
                    anchors.fill: parent
                    padding: 0
                    currentItem: partOutDialog.partOutItem
                }
            }
        }

        sourceComponent: partOutComponent
        onAccepted: {
            infoDialog.item?.close()
            BS.BrickStore.importPartInventory(partOutItem, BL.BrickLink.noColor,
                                              item.quantity, item.condition,
                                              item.extraParts, item.partOutTraits)
        }
    }

    focus: true

    header: HeaderBar {
        title: root.title

        leftItem: ToolButton {
            icon.name: "application-menu"
            onClicked: viewMenu.open()

            AutoSizingMenu {
                id: viewMenu
                x: parent.width / 2
                y: parent.height / 2
                transformOrigin: Menu.TopLeft
                modal: true
                cascade: false

                ActionMenuItem { actionName: "go_home"; onClicked: root.goHomeFunction() }
                ActionMenuItem { actionName: "document_save" }
                ActionMenuItem { actionName: "document_save_as" }
                AutoSizingMenu {
                    title: BS.ActionManager.quickAction("document_export").text
                    modal: true
                    cascade: false
                    ActionMenuItem { autoHide: false; actionName: "document_export_bl_xml" }
                    ActionMenuItem { autoHide: false; actionName: "document_export_bl_xml_clip" }
                    ActionMenuItem { autoHide: false; actionName: "document_export_bl_update_clip" }
                    ActionMenuItem { autoHide: false; actionName: "document_export_bl_wantedlist_clip" }
                }
                ActionMenuItem {
                    // workaround for Qt bug: the overlay doesn't get removed in Qt 6.6+
                    onClicked: { viewMenu.modal = false }
                    actionName: "document_close"
                }
                ActionMenuSeparator {
                    visible: undoId.visible || redoId.visible
                }
                ActionMenuItem { id: undoId; actionName: "edit_undo" }
                ActionMenuItem { id: redoId; actionName: "edit_redo" }
            }
        }
        rightItem: RowLayout {
            ToolButton {
                icon.name: "help-about"
                onClicked: if (root.document) infoDialog.open()
            }
            ToolButton {
                icon.name: "vcs-added"
                onClicked: if (root.document) addItemByIdDialog.open()
            }
            ToolButton {
                action: BS.ActionManager.quickAction("edit_additems")
                display: AbstractButton.IconOnly
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        HorizontalHeaderView {
            id: header
            syncView: table
            clip: true
            // GridHeader sets sortStatus from Component.onCompleted, which does not run again for a
            // reused delegate. There is only one row of headers, so reuse would gain nothing anyway.
            reuseItems: false
            //interactive: false

            property bool sorted: root.document?.sorted ?? false
            property var sortColumns: root.document?.sortColumns

            Loader {
                id: headerMenu
                function open(field : int) {
                    if (!_menu)
                        asynchronous = false
                    if (_menu) {
                        _menu.field = field
                        _menu.open()
                    }
                }
                Component.onCompleted: { setSource("ViewHeaderMenu.qml", { "document": root.document }) }
                asynchronous: true
                onLoaded: { _menu = item }
                property ViewHeaderMenu _menu: null
            }

            delegate: GridHeader { document: root.document }

            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
                function mapPoint(point) {
                    point = header.contentItem.mapFromItem(target, point)
                    let cell = header.cellAtPosition(point)
                    let lx = cell.x < 0 ? -1 : root.document.logicalColumn(cell.x)
                    return { row: cell.y, column: lx }
                }

                onTapped: function(eventPoint) {
                    let m = mapPoint(eventPoint.position)
                    if (m.column >= 0)
                        headerMenu.open(m.column)
                }
            }
        }

        TableView {
            id: table
            ScrollBar.horizontal: ScrollBar { id: hbar; minimumSize: 0.07; active: vbar.active }
            ScrollBar.vertical: ScrollBar { id: vbar; minimumSize: 0.07; active: hbar.active }

            boundsBehavior: Flickable.StopAtBounds

            Layout.fillHeight: true
            Layout.fillWidth: true

            columnSpacing: 0
            rowSpacing: 0
            clip: true
            reuseItems: true

            FontMetrics { id: fontMetrics; font: root.font }
            property int cellHeight: fontMetrics.height * 2 * BS.Config.rowHeightPercent / 100 + 8
            onCellHeightChanged: forceLayout()

            columnWidthProvider: (c) => table.model.headerData(c, Qt.Horizontal, Qt.CheckStateRole)
                                 ? 0 : table.model.headerData(c, Qt.Horizontal, Qt.SizeHintRole)
            rowHeightProvider: () => cellHeight

            model: root.document
            selectionModel: root.document?.selectionModel ?? null

            Loader {
                id: editMenu
                function open(field : int) {
                    if (!_menu)
                        asynchronous = false
                    if (_menu) {
                        _menu.field = field
                        _menu.open()
                    }
                }

                property ViewEditMenu _menu: null
                asynchronous: true
                onLoaded: { _menu = item }
                Component.onCompleted: { setSource("ViewEditMenu.qml", { "document": root.document }) }
            }

            pointerNavigationEnabled: false

            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
                function mapPoint(point) {
                    point = table.contentItem.mapFromItem(target, point)
                    let cell = table.cellAtPosition(point)
                    let lx = cell.x < 0 ? -1 : root.document.logicalColumn(cell.x)
                    return { row: cell.y, column: lx }
                }

                function toggleRowSelection(m) {
                    if (m.row >= 0 && m.column >= 0) {
                        table.selectionModel.setCurrentIndex(table.model.index(m.row, m.column),
                                                             ItemSelectionModel.Rows | ItemSelectionModel.Toggle)
                    }
                }

                onTapped: function(eventPoint) {
                    let m = mapPoint(eventPoint.position)
                    toggleRowSelection(m)
                }
                onLongPressed: function() {
                    let m = mapPoint(point.position)
                    if (!table.selectionModel.hasSelection)
                        toggleRowSelection(m)
                    editMenu.open(m.column)
                }
            }

            GatedConnections {
                realTarget: root.document
                function onColumnLayoutChanged() { Qt.callLater(table.forceLayout) }
            }

            delegate: DelegateChooser {
                id: chooser
                role: "documentField"

                component StandardGridCell: GridCell {
                    required property var edit
                    required property var nullValue
                    text: (nullValue !== undefined && edit === nullValue) ? '-' : display
                }

                DelegateChoice { roleValue: BS.Document.Condition
                    StandardGridCell {
                        property bool isNew: edit === BL.BrickLink.Condition.New
                        tint: isNew ? "transparent" : Qt.rgba(.5, .5, .5, .5)
                    }
                }

                DelegateChoice { roleValue: BS.Document.Status
                    GridCell {
                        id: statusCell
                        required property var edit
                        required property var lot
                        property BL.Lot bllot: BL.BrickLink.lot(lot)
                        property string tagText: bllot.counterPart
                                                 ? qsTr("CP")
                                                 : bllot.alternateId
                                                   ? bllot.alternateId
                                                   : ''
                        property bool tagBold: bllot.alternate
                        property color tagColor: bllot.alternateId
                                                 ? BS.Utility.shadeColor(1 + bllot.alternateId, .5)
                                                 : Qt.rgba(.5, .5, .5, .3)

                        Label { }
                        CornerTag {
                            visible: statusCell.tagText !== ''
                            text: statusCell.tagText
                            bold: statusCell.tagBold
                            color: statusCell.tagColor
                        }
                        ToolButton {
                            anchors.fill: parent
                            enabled: false
                            icon.color: "transparent"
                            icon.name: statusCell.edit === BL.BrickLink.Status.Exclude
                                       ? "vcs-removed" : (statusCell.edit === BL.BrickLink.Status.Include
                                                       ? "vcs-normal" : "vcs-added")
                        }
                    }
                }

                DelegateChoice { roleValue: BS.Document.Picture
                    GridCell {
                        id: picCell
                        required property var lot
                        property BL.Lot bllot: BL.BrickLink.lot(picCell.lot)
                        // a data role cannot carry a picture, so ask the cache for it directly
                        property BL.Picture pic: BL.BrickLink.picture(picCell.bllot.item,
                                                                     picCell.bllot.color)
                        background: PictureImage {
                            color: "white"
                            picture: picCell.pic
                            useFallback: true
                        }
                    }
                }

                DelegateChoice { roleValue: BS.Document.Color
                    GridCell {
                        id: colorCell
                        required property var edit
                        ColorSampleImage {
                            id: colorImage
                            anchors {
                                left: colorCell.left
                                leftMargin: colorCell.leftPadding
                                top: colorCell.top
                                bottom: colorCell.bottom
                            }
                            width: colorCell.font.pixelSize * 2
                            color: BL.BrickLink.color(colorCell.edit)
                        }
                        textLeftPadding: colorImage.width + 4
                        text: display
                    }
                }

                DelegateChoice { roleValue: BS.Document.Retain
                    GridCell {
                        id: retainCell
                        required property var edit
                        CheckBox {
                            anchors.centerIn: parent
                            enabled: false
                            checked: retainCell.edit
                        }
                    }
                }

                DelegateChoice { roleValue: BS.Document.Stockroom
                    GridCell {
                        id: stockroomCell
                        required property var edit
                        text: edit === BL.BrickLink.Stockroom.A
                              ? 'A' : (edit === BL.BrickLink.Stockroom.B
                                ? 'B' : (edit === BL.BrickLink.Stockroom.C
                                  ? 'C' : ''))
                        CheckBox {
                            anchors.centerIn: parent
                            enabled: false
                            checked: false
                            visible: stockroomCell.edit === BL.BrickLink.Stockroom.None
                        }
                    }
                }

                DelegateChoice { roleValue: BS.Document.PriceDiff
                    StandardGridCell {
                        tint: edit < 0 ? Qt.rgba(1, 0, 0, 0.3)
                                       : edit > 0 ? Qt.rgba(0, 1, 0, 0.3) : "transparent"
                    }
                }

                DelegateChoice { roleValue: BS.Document.Total
                    StandardGridCell {
                        tint: Qt.rgba(1, 1, 0, .1)
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierP1
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .12)
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierP2
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .24)
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierP3
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .36)
                    }
                }
                DelegateChoice { roleValue: BS.Document.Quantity
                    StandardGridCell {
                        tint: edit < 0 ? Qt.rgba(1, 0, 0, .4)
                                       : edit === 0 ? Qt.rgba(1, 1, 0, .4) : "transparent"
                    }
                }
                DelegateChoice { roleValue: BS.Document.QuantityDiff
                    StandardGridCell {
                        tint: edit < 0 ? Qt.rgba(1, 0, 0, 0.3)
                                       : edit > 0 ? Qt.rgba(0, 1, 0, 0.3) : "transparent"
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierQ1
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .12)
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierQ2
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .24)
                    }
                }
                DelegateChoice { roleValue: BS.Document.TierQ3
                    StandardGridCell {
                        tint: Qt.rgba(.5, .5, .5, .36)
                    }
                }
                DelegateChoice { roleValue: BS.Document.Category
                    GridCell {
                        required property int decoration // the cateogry id
                        tint: BS.Utility.shadeColor(decoration, 0.2)
                        text: display
                    }
                }
                DelegateChoice { roleValue: BS.Document.ItemType
                    GridCell {
                        required property int decoration // the itemtype id
                        tint: BS.Utility.shadeColor(decoration, 0.1)
                        text: display
                    }
                }
                DelegateChoice { roleValue: BS.Document.Marker
                    GridCell {
                        required property color decoration // the marker color
                        text: display
                        tint: decoration.valid ? decoration : "transparent"
                    }
                }

                DelegateChoice { StandardGridCell { } }
            }
        }
    }

    Loader {
        id: blockDialog
        active: false
        source: "ProgressDialog.qml"
        Binding {
            target: blockDialog.item
            property: "text"
            value: root.document?.blockingOperationTitle
        }
        Binding {
            target: blockDialog.item
            property: "cancelable"
            value: root.document?.blockingOperationCancelable
        }
        GatedConnections {
            realTarget: root.document
            function onBlockingOperationProgress(done : int, total : int) {
                blockDialog.item.total = total
                blockDialog.item.done = done
            }
            function onBlockingOperationActiveChanged(blockingActive : bool) {
                // a direct binding doesn't close the dialog correctly and leaves the Overlay active
                blockDialog.active = blockingActive
            }
        }
        GatedConnections {
            realTarget: blockDialog.item
            function onRequestCancel() { root.document.cancelBlockingOperation() }
        }
        onLoaded: { item.open() }
    }

    DialogLoader {
        id: setToPGDialog
        source: "SetToPriceGuideDialog.qml"
        onAccepted: root.document.setPriceToGuide(item.time, item.price, item.forceUpdate,
                                                   item.useOutdatedCache)
    }

    DialogLoader {
        id: editItemIdDialog

        // The item-type of the (first) selected lot is kept when changing the item id
        property string itemTypeId: root.document.selectedLots.length
                                    ? root.document.selectedLots[0].itemType.id : "P"
        property string currentItemId: root.document.selectedLots.length
                                       ? root.document.selectedLots[0].itemId : ""

        Component {
            id: editItemId

            InputDialog {
                id: itemIdInput
                title: qsTr("Set item")
                text: qsTr("Item ID")

                readonly property bool isValid: textValue.trim().length > 0
                    && !BL.BrickLink.item(editItemIdDialog.itemTypeId, textValue.trim()).isNull

                onIsValidChanged: updateOk()
                Component.onCompleted: {
                    textValue = editItemIdDialog.currentItemId
                    updateOk()
                }
                function updateOk() {
                    let ok = standardButton(Dialog.Ok)
                    if (ok)
                        ok.enabled = isValid
                }
            }
        }

        sourceComponent: editItemId
        onAccepted: root.document.setItemId(item.textValue.trim())
    }

    DialogLoader {
        id: selectColorDialog
        source: "SelectColor.qml"

        onOpened: {
            let rows = table.selectionModel.selectedRows()
            if (root.document.selectedLots.length) {
                let lot = root.document.selectedLots[0]
                item.setItemAndColor(lot.item, lot.color)
            }
        }
        onAccepted: root.document.setColor(item.color)
    }

    DialogLoader {
        id: adjustPriceDialog

        Component {
            id: adjustPrice

            IncDecPricesDialog {
                showTiers: !root.document.columnModel.isColumnHidden(BS.Document.TierQ1)
                text: qsTr("Increase or decrease the prices of the selected items by")
                currencyCode: root.document.currencyCode
            }
        }

        sourceComponent: adjustPrice
        onAccepted: root.document.priceAdjust(item.fixed, item.value, item.applyToTiers)
    }

    DialogLoader {
        id: adjustCostDialog

        Component {
            id: adjustCost

            IncDecPricesDialog {
                showTiers: false
                text: qsTr("Increase or decrease the costs of the selected items by")
                currencyCode: root.document.currencyCode
            }
        }

        sourceComponent: adjustCost
        onAccepted: root.document.costAdjust(item.fixed, item.value)
    }

    DialogLoader {
        id: addItemsDialog

        Component {
            id: addItems

            ItemScannerDialog {
                document: root.document
                title: qsTr("Add Items")
            }
        }
        sourceComponent: addItems
        onClosed: {
            const scannedItems = item.currentItems
            for (let i = 0; i < scannedItems.length; ++i)
                root.addItemRow(scannedItems[i], item.colorFor(scannedItems[i]), i > 0)
        }
    }

    DialogLoader {
        id: addItemByIdDialog

        Component {
            id: addItemById

            InputDialog {
                id: addItemIdInput
                title: qsTr("Add item")
                text: qsTr("Item ID")

                readonly property bool isValid: !root.findItemById(textValue).isNull

                onIsValidChanged: updateOk()
                Component.onCompleted: updateOk()
                function updateOk() {
                    let ok = standardButton(Dialog.Ok)
                    if (ok)
                        ok.enabled = isValid
                }
            }
        }

        sourceComponent: addItemById
        onAccepted: {
            let newItem = root.findItemById(item.textValue)
            if (!newItem.isNull)
                root.addItemRow(newItem)
        }
    }

    property QtObject connectionContext: null
    property bool active: document && (document.document === BS.ActionManager.activeDocument)

    onActiveChanged: {
        if (active) {
            connectionContext = BS.ActionManager.connectQuickActionTable
            ({
                 "edit_price_to_priceguide": () => { setToPGDialog.open() },
                 "edit_item": () => { editItemIdDialog.open() },
                 "edit_color": () => { selectColorDialog.open() },
                 "edit_price_inc_dec": () => { adjustPriceDialog.open() },
                 "edit_cost_inc_dec": () => { adjustCostDialog.open() },
                 "edit_additems": () => {
                     Scanner.Core.checkSystemPermissions(this, function(granted) {
                         if (granted) {
                             addItemsDialog.open()
                         }
                     })
                 },
             })
        } else {
            BS.ActionManager.disconnectQuickActionTable(connectionContext)
            connectionContext = null
        }
    }
}
