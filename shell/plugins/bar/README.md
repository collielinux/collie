# Collie bar

This is the Quickshell implementation of the Collie status bar. It is
shipped as a first-party plugin of [`collie-shell`](../../README.md), the
long-running shell host. The bar is mounted at startup and lives inside
the shell for its whole session.

- `manifest.json` declares the plugin (`id: collie.bar`, `kind: bar`) and points at `Bar.qml` as the entry point.
- `Bar.qml` is Collie-owned bar engine code, loaded by the collie-shell host. Users should not edit it directly.
- `widgets/` holds simple first-party bar widgets with sibling manifests.
- Feature plugins such as `../panels/audio/`, `../panels/network/`, `../panels/power/`, and `../agents/` provide richer popup bar plugins.
- The bar receives its config from the host shell as a `barConfig` property; the host loads it from `~/.config/collie/shell.json` (or `config/collie/shell.json` when the user has no file).
- `collie bar position` updates only the user shell.json file.

## Customizing

The bar config lives under the `bar:` key of [`~/.config/collie/shell.json`](../../../docs/collie-shell.md#shelljson). Out of the box the shell uses [`config/collie/shell.json`](../../../config/collie/shell.json). Once you customize anything via the bar gestures, `collie bar ...`, or by editing shell.json directly, your file is canonical — there is no deep-merge.

The bar is configured directly on the bar itself: drag empty bar space (or click-and-hold) to move the bar to another screen edge, double-left-click empty center-bar space to cycle the bar background from clear to glassy to opaque, and drag widgets to reorder them. `collie bar size` scales the whole bar, text and icons included (`normal`, `large` or `extra-large`). The `collie bar position`, `collie bar background`, `collie bar move`, and `collie bar set` commands do the same from scripts. Enable or disable widgets with `collie plugin enable` and `collie plugin disable` (widget ids come from `collie plugin list`).

Example `shell.json` (bar subtree only shown):

```json
{
  "version": 1,
  "bar": {
    "position": "top",
    "background": "opaque",
    "layout": {
      "left": [
        { "id": "collie.menu" },
        { "id": "collie.spacer", "size": 12 },
        { "id": "collie.workspaces" }
      ],
      "centerBegin": [
        { "id": "collie.media" }
      ],
      "center": [
        { "id": "collie.clock", "format": "HH:mm" }
      ],
      "centerEnd": [],
      "right": [
        { "id": "collie.audio" },
        { "id": "collie.power" }
      ]
    }
  }
}
```

`center` is a box in the middle of the bar whose modules are centered as one group on the exact horizontal/vertical center. `centerBegin` and `centerEnd` hang off the box's two edges and move out as it grows; with the box empty they meet in the middle of the bar.

## Module catalogue

### First-party interactive widgets

| Name | What it does | Interactions |
|---|---|---|
| `collie.menu` | Collie menu launcher | left = menu · right = terminal |
| `collie.workspaces` | Niri workspaces as squares: filled with the accent for the active one, filled dimly for one with windows, an outline for an empty one. At least five show | left = focus workspace · scroll = workspace up/down |
| `collie.clock` | Date/time label + popup with a month grid, ISO week numbers, and month stepping | left = popup · right = cycle label format · middle = timezone selector |
| `collie.media` | MPRIS now-playing — scrolling track + artist, cover-art popup | left = play/pause · middle = next · scroll = prev/next · right = popup |
| `collie.indicators` | Manual state indicators | left = indicator action |
| `collie.system-update` | Available update indicator | left = update |
| `collie.tray` | System tray | hover = reveal drawer · right on chevron = manage |
| `collie.weather` | Weather icon + popup with forecast | left = popup · right = full notification |
| `collie.microphone` | Mic icon + scroll volume | left = mute toggle · middle = audio panel · scroll = source volume |

| `collie.control-center` | One icon for Wi-Fi, Bluetooth, display and volume; hosts those four panels and opens them, so their hotkeys work without their own icons | left = popup · right = mute · scroll = volume |
| `collie.audio` | Volume icon + popup with master slider, output-device picker, per-app mixer | left = popup · right = mute · middle = popup · scroll = volume |
| `collie.network` | Wi-Fi/Ethernet icon + popup with Wi-Fi scan, signal, connect, IP and speed readings, a QR code to join from, DNS provider selection, and a Tailscale switch once it is installed | left = popup |
| `collie.tailscale` | Tailscale status, connection switcher, machine browser, and copy actions | left = popup · right = toggle · middle = refresh |
| `collie.agents` | Icon and used percentage of the current limit for each signed-in AI provider (the plain agent icon without one) + popup with limits, pace, today, last week, and all-time model breakdown | left = panel · right = launch agent · middle = next subscription |
| `collie.power` | Battery/AC icon + popup with battery stats, power profiles, and a stay-awake switch | left = popup · right = toggle percentage |
| `collie.bluetooth` | Bluetooth icon + popup with device list, connect/disconnect, battery | left = popup · right = toggle radio |
| `collie.monitor` | Brightness and laptop display controls | left = popup |

The `collie.indicators` widget loads individual bar indicators from `indicators/`. Omit `items` (or set it to an empty array) to show all indicators in the default order, or set `items` to a subset such as `["Dnd", "Reminder", "NightLight"]`. Indicators show only while they are on. Set `revealOnHover` to `true` to reveal the inactive ones while the pointer is over the widget, or `alwaysShow` to keep them visible. Multiple `collie.indicators` instances are allowed, so different sections can show different subsets.

## Orientation

All widgets work in `top`, `bottom`, `left`, and `right` positions. Popups anchor on the side opposite the bar edge, sliding into the workspace. Vertical bars use 28px width; widgets that show text fall back to compact icon-only forms (e.g. `media` hides its scrolling label).

## Icon geometry

Use `BarIconButton` from `qs.Ui` for bar icons. It fits the visible glyph bounds to `Style.bar.iconSize` and centers them on both axes. It preserves each glyph's aspect ratio. Set `labelText` for an adjacent text label, such as the battery percentage.

The `[bar]` section of a theme's `shell.toml` supplies the shared dimensions. `icon-size` sets the visual target, with a default of 12 logical pixels. `icon-canvas` sets the canvas, with a default of 16 logical pixels. `icon-slot` and `status-slot` set the button extent. These dimensions follow the font scale unless `scale-with-font` is false, and `bar.size` in shell.json scales them too. Size a widget's own text with `Style.bar.body` and its gaps with `Style.barSpace(px)` so they follow.

Custom `iconComponent` content also fits the shared target. Its source dimensions can be 15px or another size. The bar measures its glyph, image, or vector bounds and applies one scale without changing its aspect ratio. A source `iconSize` override does not change the rendered target. Image padding remains part of an application's tray asset.

Custom text bounds include text alignment and padding. The bar applies each shape's fill mode and alignment to `Shape.boundingRect`. Canvas and shader icons use their item bounds. Set their item size to match their artwork.

`WidgetButton` also uses the shared renderer for a single icon glyph. This covers custom command widgets and existing plugins that use `WidgetButton` with a different `fontSize`. Text labels retain their text size. Custom widgets must use `WidgetButton` or `BarIconButton` for this icon contract.

## Custom user modules

The schema accepts arbitrary module ids that you provide. Set `type` to `command` for shell-driven output or `qml` for a custom QML widget. Both still go under `bar.layout.<section>` in `shell.json`.

Command module:

```json
{
  "version": 1,
  "bar": {
    "layout": {
      "right": [
        { "id": "collie.tray" },
        { "id": "vpn", "type": "command", "exec": "~/.config/collie/bar/scripts/vpn-status", "interval": 5, "tooltip": "VPN", "onClick": "nm-connection-editor" },
        { "id": "collie.audio" }
      ]
    }
  }
}
```

The command may print plain text or Waybar-style JSON, for example:

```json
{"text":"󰌆","tooltip":"Work VPN","class":"active"}
```

QML module:

```json
{
  "version": 1,
  "bar": {
    "layout": {
      "right": [
        { "id": "gpu", "type": "qml" },
        { "id": "collie.audio" }
      ]
    }
  }
}
```

Then create `~/.config/collie/bar/modules/gpu.qml`. If you want to store it elsewhere, add a `source` path.

Custom QML modules should be an `Item` with `implicitWidth` and `implicitHeight`. They may optionally define these properties, which the bar fills after loading:

```qml
import QtQuick
import qs.Commons

Item {
  property var bar
  property string moduleName
  property var settings

  implicitWidth: 28
  implicitHeight: bar ? bar.barSize : 26

  Text {
    anchors.centerIn: parent
    text: "GPU"
    color: bar ? bar.foreground : "white"
    font.family: bar ? bar.fontFamily : "monospace"
    font.pixelSize: Style.bar.body
  }

  MouseArea {
    anchors.fill: parent
    onClicked: if (bar) bar.run("collie-launch-or-focus-tui btop")
  }
}
```

## Bar properties available to widgets

Widgets receive `bar` (the shell root), `moduleName` (string), and `settings` (object) injected at load time. A widget that declares `fixedEdge` also gets the edge of it that stays put when it grows: `"start"` (left, or top on a vertical bar), `"end"`, or `"center"` when it grows both ways, following the section it sits in. When the center box holds more than one widget, its first gets `"end"` and its last `"start"`, like `centerBegin`'s and `centerEnd`'s. A widget that grows, like the tray's drawer or the indicator peek, can lay its content out against that edge so it doesn't shift. A widget moved to another section keeps running, and its `fixedEdge` and `settings` change in place, so bind to them rather than reading them once. The bar exposes:

- `bar.foreground`, `bar.background`, `bar.urgent` — theme colors (live-updated)
- `bar.fontFamily` — current monospace family
- `bar.position` — `"top" | "bottom" | "left" | "right"`
- `bar.vertical` — boolean shortcut
- `bar.barSize` — 26 horizontal / 28 vertical
- `bar.run(command)` — fire-and-forget bash exec (quote arguments with `Util.shellQuote` from `qs.Commons`)
- `bar.showTooltip(target, text)` / `bar.hideTooltip(target)` — shared tooltip popup
- `bar.requestPopout(owner)` / `bar.releasePopout(owner)` — one-popup-at-a-time coordinator

First-party bar widgets are manifest-backed just like third-party widgets.
Simple widgets carry sibling manifests such as `widgets/Workspaces.manifest.json`;
richer popup plugins live in feature directories such as `../panels/audio/`,
`../panels/network/`, and `../agents/`; and feature plugins such as
`collie.menu` and `collie.media` declare their bar-widget entry points in their own
`manifest.json`. Bar layout ids are namespaced, e.g. `collie.audio`,
`collie.network`, and `collie.clock`.

A widget can answer for other panels by exposing `hostedPanels`, an object of widget id to panel item. The bar then opens those ids from hotkeys, summons and Tab as if they were placed, and marks the host as open. A hosted panel can host others in turn. A widget placed on the bar itself wins over a hosted one. `collie.control-center` works this way.

Third-party widgets ship as separate plugins under `~/.config/collie/plugins/<plugin-id>/` with their own `manifest.json` declaring `kinds: ["bar-widget"]` and a `barWidget` entry point. See the [shell reference](../../../docs/collie-shell.md#plugin-manifest) for the manifest schema. Rescan, enable, and place third-party plugins with `collie-shell shell rescanPlugins`, `collie plugin enable`, and `collie bar move`.
