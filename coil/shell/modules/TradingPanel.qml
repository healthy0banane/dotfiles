import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Trading bot dashboard (SUPER+T): account, equity curve, positions, the bot's
// latest decisions and recent orders. Reads services/Trading.qml.
Overlay {
    id: root
    panel: "trading"
    cardWidth: Math.min(1180, (screen ? screen.width : 1600) * 0.66)
    cardHeight: Math.min(760, (screen ? screen.height : 1000) * 0.8)
    dim: 0.5

    readonly property var d: Trading.data
    readonly property color up: Theme.ok
    readonly property color down: Theme.danger
    function signColor(v) { return v > 0 ? up : v < 0 ? down : Theme.subtext; }
    function ago(iso) {
        if (!iso) return "";
        const s = (Date.now() - Date.parse(iso)) / 1000;
        return s < 90 ? "just now" : s < 5400 ? Math.round(s / 60) + " min ago" : Math.round(s / 3600) + " h ago";
    }

    onShownChanged: { Trading.watching = shown; if (shown) Trading.refresh(); }

    component Stat: Rectangle {
        id: st
        property string label: ""
        property string value: ""
        property string sub: ""
        property color tint: Theme.text
        Layout.fillWidth: true
        implicitHeight: 78
        radius: Theme.radius
        color: Theme.surface
        border.color: Theme.border
        Column {
            anchors.left: parent.left; anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Txt { text: st.label; color: Theme.subtext; font.pixelSize: 11 }
            Txt { text: st.value; color: st.tint; font.pixelSize: 20; font.bold: true }
            Txt { text: st.sub; color: Theme.muted; font.pixelSize: 10; visible: text !== "" }
        }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property color tint: Theme.text
        signal clicked()
        implicitWidth: bt.implicitWidth + 24
        implicitHeight: 30
        radius: 15
        color: bma.containsMouse ? Theme.overlay : Theme.surface
        border.color: Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; color: b.tint; font.pixelSize: 12 }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        // ── header ────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt { text: "▲"; font.family: Theme.symbols; font.pixelSize: 24; color: Theme.accent }
            Column {
                Txt { text: "trading bot"; font.pixelSize: 18; font.bold: true }
                Txt {
                    text: !Trading.available ? "no bot found in " + Trading.dir.replace(Quickshell.env("HOME"), "~")
                        : Trading.loading && !Trading.ok ? "loading…"
                        : (root.d.clock && root.d.clock.open ? "market open" : "market closed") + " · updated " + root.ago(root.d.updated)
                    color: Theme.subtext; font.pixelSize: 11
                }
            }
            Rectangle {
                visible: Trading.ok
                implicitWidth: mt.implicitWidth + 16; implicitHeight: 22; radius: 11
                color: Trading.live ? Theme.danger : Qt.alpha(Theme.info, 0.2)
                Txt { id: mt; anchors.centerIn: parent; text: Trading.live ? "LIVE MONEY" : "PAPER"; font.pixelSize: 10; font.bold: true
                      color: Trading.live ? Theme.base : Theme.info }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 6
                Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
                            color: root.d.service ? Theme.ok : Theme.muted }
                Txt { text: root.d.service ? "automatic: on" : "automatic: off"; color: Theme.subtext; font.pixelSize: 12 }
            }
            Btn { text: root.d.service ? "pause" : "start"; onClicked: Trading.service(root.d.service ? "stop" : "start") }
            Btn { text: Trading.loading ? "…" : "↻"; onClicked: Trading.refresh() }
        }

        // problems first
        Rectangle {
            Layout.fillWidth: true
            visible: !!root.d.error || Trading.halted
            implicitHeight: errTxt.implicitHeight + 20
            radius: 10
            color: Qt.alpha(Theme.danger, 0.12)
            border.color: Qt.alpha(Theme.danger, 0.5)
            Txt {
                id: errTxt
                anchors.fill: parent; anchors.margins: 10
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                color: Theme.danger; font.pixelSize: 12
                text: Trading.halted ? "HALTED: " + root.d.halted + ". Nothing will be bought until you resume."
                                     : "Can't reach the bot or Alpaca: " + (root.d.error || "")
            }
        }

        // ── stats ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Stat { label: "equity"; value: Trading.ok ? Trading.money(Trading.equity) : "—"
                   sub: Trading.ok ? "cash " + Trading.money(root.d.account.cash) : "" }
            Stat { label: "today"; value: Trading.ok ? Trading.money(Trading.dayPl, true) : "—"
                   sub: Trading.ok ? Trading.pct(Trading.dayPct, true) : ""; tint: root.signColor(Trading.dayPl) }
            Stat { label: "last 3 months"; value: Trading.ok ? Trading.pct(Trading.totalPct, true) : "—"
                   sub: Trading.ok ? "from " + Trading.money(Trading.startEquity) : ""; tint: root.signColor(Trading.totalPct) }
            Stat {
                label: "drawdown"
                value: Trading.ok ? Trading.pct(-root.d.drawdown) : "—"
                sub: root.d.limits ? "kill switch at −" + Math.round(root.d.limits.max_drawdown_pct * 100) + "%" : ""
                tint: !Trading.ok ? Theme.text : root.d.drawdown > root.d.limits.max_drawdown_pct * 0.66 ? Theme.danger
                    : root.d.drawdown > root.d.limits.max_drawdown_pct * 0.33 ? Theme.warn : Theme.text
            }
            Stat {
                label: "backtest (per year)"
                value: root.d.backtest ? Trading.pct(root.d.backtest.cagr, true) : "—"
                sub: root.d.backtest ? "SPY " + Trading.pct(root.d.backtest.benchmark_cagr, true) + " · worst " + Trading.pct(root.d.backtest.max_drawdown) : ""
            }
        }

        // ── equity chart ──────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 200
            radius: Theme.radius
            color: Theme.mantle
            border.color: Theme.border
            Canvas {
                id: chart
                anchors.fill: parent
                anchors.margins: 14
                property var pts: Trading.history
                onPtsChanged: requestPaint()
                property color line: Trading.totalPct >= 0 ? root.up : root.down
                onLineChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const p = pts;
                    if (!p || p.length < 2) return;
                    let lo = Infinity, hi = -Infinity;
                    for (const [, e] of p) { lo = Math.min(lo, e); hi = Math.max(hi, e); }
                    const pad = Math.max((hi - lo) * 0.15, hi * 0.002);
                    lo -= pad; hi += pad;
                    const X = i => i / (p.length - 1) * width;
                    const Y = e => height - (e - lo) / (hi - lo) * height;
                    // starting level
                    ctx.strokeStyle = Qt.alpha(Theme.subtext, 0.35);
                    ctx.setLineDash([4, 4]);
                    ctx.beginPath(); ctx.moveTo(0, Y(p[0][1])); ctx.lineTo(width, Y(p[0][1])); ctx.stroke();
                    ctx.setLineDash([]);
                    // area + line
                    const g = ctx.createLinearGradient(0, 0, 0, height);
                    g.addColorStop(0, Qt.alpha(line, 0.35));
                    g.addColorStop(1, Qt.alpha(line, 0.0));
                    ctx.beginPath();
                    ctx.moveTo(X(0), Y(p[0][1]));
                    for (let i = 1; i < p.length; i++) ctx.lineTo(X(i), Y(p[i][1]));
                    ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath();
                    ctx.fillStyle = g; ctx.fill();
                    ctx.beginPath();
                    ctx.moveTo(X(0), Y(p[0][1]));
                    for (let i = 1; i < p.length; i++) ctx.lineTo(X(i), Y(p[i][1]));
                    ctx.strokeStyle = line; ctx.lineWidth = 2; ctx.stroke();
                }
            }
            Txt { anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 12
                  text: "equity · last 3 months"; color: Theme.subtext; font.pixelSize: 11 }
            Txt {
                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                visible: Trading.history.length > 1
                text: {
                    const h = Trading.history;
                    if (h.length < 2) return "";
                    const e = h.map(x => x[1]);
                    return "high " + Trading.money(Math.max(...e)) + "   low " + Trading.money(Math.min(...e));
                }
                color: Theme.muted; font.pixelSize: 10
            }
            Txt { anchors.centerIn: parent; visible: Trading.history.length < 2; text: "no history yet"; color: Theme.muted }
        }

        // ── positions | decisions ────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 6
                Txt { text: "positions"; font.bold: true; color: Theme.subtext; font.pixelSize: 12 }
                RowLayout {
                    Layout.fillWidth: true
                    visible: (root.d.positions || []).length > 0
                    Repeater {
                        model: [["symbol", 70], ["qty", 50], ["avg", 70], ["price", 70], ["value", 90], ["P/L", 0]]
                        Txt { required property var modelData; text: modelData[0]; color: Theme.muted; font.pixelSize: 10
                              Layout.preferredWidth: modelData[1]; Layout.fillWidth: modelData[1] === 0
                              horizontalAlignment: modelData[0] === "symbol" ? Text.AlignLeft : Text.AlignRight }
                    }
                }
                ListView {
                    id: posList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.d.positions || []
                    delegate: RowLayout {
                        required property var modelData
                        width: posList.width
                        height: 28
                        Txt { text: modelData.symbol; font.bold: true; Layout.preferredWidth: 70 }
                        Txt { text: modelData.qty.toFixed(0); Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight; font.pixelSize: 12 }
                        Txt { text: modelData.avg.toFixed(2); Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: Theme.subtext }
                        Txt { text: modelData.price.toFixed(2); Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.pixelSize: 12 }
                        Txt { text: Trading.money(modelData.value); Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight; font.pixelSize: 12 }
                        Txt { text: Trading.money(modelData.pl, true) + "  " + Trading.pct(modelData.pl_pct, true); Layout.fillWidth: true
                              horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: root.signColor(modelData.pl) }
                    }
                    Txt { anchors.centerIn: parent; visible: !(root.d.positions || []).length
                          text: "no positions: the bot is in cash"; color: Theme.muted }
                }
            }

            Rectangle { Layout.fillHeight: true; width: 1; color: Theme.border }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 6
                Txt {
                    text: "latest decision" + (root.d.report && root.d.report.session ? " · session " + root.d.report.session : "")
                    font.bold: true; color: Theme.subtext; font.pixelSize: 12
                }
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: dec.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: dec
                        width: parent.width
                        spacing: 4
                        Txt { visible: !root.d.report; text: "the bot hasn't made a decision yet"; color: Theme.muted }
                        Repeater {
                            model: root.d.report ? root.d.report.alerts || [] : []
                            Txt { required property string modelData; width: dec.width; text: "⚠ " + modelData; color: Theme.warn
                                  font.pixelSize: 12; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                        }
                        Repeater {
                            model: root.d.report ? root.d.report.orders || [] : []
                            Txt { required property var modelData; width: dec.width; font.pixelSize: 12
                                  text: (modelData.side === "buy" ? "▲ buy " : "▼ sell ") + modelData.qty + " " + modelData.symbol
                                        + " at the open · " + modelData.reason + " · " + modelData.result
                                  color: modelData.side === "buy" ? root.up : root.down }
                        }
                        Repeater {
                            model: root.d.report ? root.d.report.rejected || [] : []
                            Txt { required property var modelData; width: dec.width; font.pixelSize: 11; color: Theme.muted
                                  text: "✕ " + modelData.side + " " + modelData.qty + " " + modelData.symbol + ": " + modelData.why
                                  wrapMode: Text.WordWrap; elide: Text.ElideNone }
                        }
                        Repeater {
                            model: root.d.report ? root.d.report.notes || [] : []
                            Txt { required property string modelData; width: dec.width; text: modelData; color: Theme.subtext
                                  font.pixelSize: 12; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                        }

                        Txt { text: "recent orders"; font.bold: true; color: Theme.subtext; font.pixelSize: 12; topPadding: 10
                              visible: (root.d.orders || []).length > 0 }
                        Repeater {
                            model: (root.d.orders || []).slice(0, 10)
                            RowLayout {
                                required property var modelData
                                width: dec.width
                                Txt { text: modelData.submitted ? modelData.submitted.slice(5, 10) : ""; color: Theme.muted; font.pixelSize: 11; Layout.preferredWidth: 46 }
                                Txt { text: modelData.side; color: modelData.side === "buy" ? root.up : root.down; font.pixelSize: 12; Layout.preferredWidth: 34 }
                                Txt { text: modelData.qty.toFixed(0) + " " + modelData.symbol; font.pixelSize: 12; Layout.fillWidth: true }
                                Txt { text: modelData.price ? "@ " + modelData.price.toFixed(2) : ""; font.pixelSize: 12; color: Theme.subtext }
                                Txt { text: modelData.status.replace("_", " "); font.pixelSize: 11; Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight
                                      color: modelData.status === "filled" ? root.up : modelData.status.indexOf("cancel") >= 0 || modelData.status === "rejected" ? root.down : Theme.subtext }
                            }
                        }
                    }
                }
            }
        }

        // ── footer ────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Btn { text: Trading.halted ? "resume trading" : "halt (stop buying)"; tint: Trading.halted ? Theme.ok : Theme.warn
                  onClicked: Trading.cli(Trading.halted ? ["resume"] : ["halt", "from the coil dashboard"]) }
            Btn { text: "open reports"; onClicked: { Panels.close(); Quickshell.execDetached(["xdg-open", Trading.dir + "/reports"]); } }
            Btn { text: (Trading.badge ? "hide" : "show") + " bar badge"; onClicked: Trading.toggleBadge() }
            Item { Layout.fillWidth: true }
            Txt { text: "past results do not predict future returns"; color: Theme.muted; font.pixelSize: 10 }
        }
    }
}
