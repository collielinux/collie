#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

run_node_test <<'JS'
const fit = requireFromRoot('shell/services/WindowFitModel.js')

const tiled = (id, column, row = 1, workspaceId = 1) =>
  ({ id, workspaceId, floating: false, layout: { pos_in_scrolling_layout: [column, row] } })
const dialog = { id: 9, workspaceId: 1, floating: true, layout: { pos_in_scrolling_layout: null } }

// What a change from <before> to <after> resizes on a screen this wide.
const change = (before, after, screenWidth = 1920) =>
  fit.resizes(fit.columnsByWorkspace(after), fit.counts(fit.columnsByWorkspace(before)), { 1: screenWidth, 2: screenWidth })
    .map(resize => [resize.id, parseFloat(resize.width)])

assertDeepEqual(change([], [tiled(1, 1)]), [[1, 100]], 'a lone window takes the whole screen')
assertDeepEqual(change([tiled(1, 1)], [tiled(1, 1), tiled(2, 2)]), [[1, 50], [2, 50]], 'two windows take half each')
assertDeepEqual(change([tiled(1, 1), tiled(2, 2)], [tiled(2, 1)]), [[2, 100]], 'the window left behind takes the screen back')
assertDeepEqual(change([tiled(1, 1), tiled(2, 2)], [tiled(2, 1), tiled(1, 2)]), [], 'swapping windows keeps widths set by hand')
assertDeepEqual(change([tiled(1, 1)], [tiled(1, 1), dialog]), [], 'a floating window changes nothing')
assertDeepEqual(change([tiled(1, 1), tiled(2, 2)], [tiled(1, 1), tiled(2, 1, 2)]), [[1, 100]], 'windows stacked in one column count once')
assertDeepEqual(change([tiled(1, 1)], [tiled(1, 1), tiled(5, 1, 1, 2)]), [[5, 100]], 'other workspaces are left alone')
assertDeepEqual(
  change([], [1, 2, 3, 4].map(n => tiled(n, n)), 1366).map(([, width]) => Math.round(width)),
  [33, 33, 33, 33],
  'a small screen scrolls rather than squeezing in a fourth column'
)

const sized = (width, focused) => [1, 2, 3].map(n =>
  ({ ...tiled(n, n), focused: n === focused, layout: { ...tiled(n, n).layout, tile_size: [width, 1000] } }))
assertDeepEqual(fit.reveal([1, 2, 3], sized(947, 3), 1920), null, 'windows still wider than the screen are not scrolled to')
assertDeepEqual(fit.reveal([1, 2, 3], sized(629, 3), 1920), [1, 3, 3], 'windows that fit are all brought into view, keeping the focus')
assertDeepEqual(fit.reveal([1, 2, 3], sized(629, 0), 1920), [], 'a workspace without the focus is not switched to')
JS
