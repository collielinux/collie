#!/bin/bash

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

COLLIE_PATH="$ROOT" /usr/bin/python - <<'PY'
import importlib.util
import os
from unittest.mock import patch, Mock
import json
import subprocess

# Script-directory imports must not shadow Python's standard typing module.
subprocess.run(["/usr/bin/python", "-c", "import sys; sys.path.insert(0, sys.argv[1]); import typing; from gi.repository import Gio; assert hasattr(typing, 'TYPE_CHECKING')", os.environ["COLLIE_PATH"] + "/default/input-methods"], check=True)

spec = importlib.util.spec_from_file_location("indicator", os.environ["COLLIE_PATH"] + "/default/input-methods/indicator.py")
indicator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(indicator)

with patch.object(indicator, "call", side_effect=[
  ("Default",),
  ("us", [("keyboard-us", ""), ("mozc", ""), ("mozc", "")]),
  ("mozc", "Mozc", "", "fcitx_mozc", "あ", "ja", "mozc", True, "", {}),
]):
  state = indicator.snapshot(None)
  assert state == {"methods": ["keyboard-us", "mozc"], "current": "mozc", "name": "Mozc", "label": "あ", "language": "ja"}
print("ok - live state deduplicates modes and reads language independently of the engine label")

def check_cycle(current, methods, expected):
  assert indicator.cycle_choice({"current": current, "methods": methods}, [])[0] == expected

check_cycle("keyboard-us", ["keyboard-us", "mozc"], "mozc")
check_cycle("mozc", ["keyboard-us", "mozc"], "keyboard-us")
check_cycle("mozc", ["keyboard-us", "mozc", "hangul"], "hangul")
check_cycle("hangul", ["keyboard-us", "mozc", "hangul"], "keyboard-us")
check_cycle("keyboard-us", ["keyboard-us"], None)
check_cycle("removed", ["keyboard-us", "mozc"], None)
check_cycle("", [], None)
print("ok - input cycling covers Latin, multiple engines, single modes, and stale contexts")

entries = [("keyboard-us", "English", "", "input-keyboard", "en", "en", True),
           ("pinyin", "Pinyin", "", "fcitx-pinyin", "拼", "zh_CN", True)]
live = {"methods": ["keyboard-us", "pinyin"], "current": "", "name": "", "label": "", "language": ""}
selected = []
def fake_call(bus, method, args=None):
  if method == "AvailableInputMethods":
    return (entries,)
  if method == "SetCurrentIM":
    selected.append(args.unpack()[0])
    live["current"] = selected[-1]
    return ()
  raise AssertionError(method)

with patch.object(indicator, "keyboard_layouts", return_value=([], 0)), patch.object(indicator, "snapshot", side_effect=lambda bus: dict(live)), patch.object(indicator, "call", side_effect=fake_call):
  reader = indicator.Indicator(None)
  assert reader.refresh()["current"] == "keyboard-us"
  reader.select_next()
  assert reader.refresh()["current"] == "pinyin"
  assert reader.pending == "pinyin" and selected == []
  reader.select_next()
  assert reader.pending == "keyboard-us"
  reader.select_next()
  live["current"] = "keyboard-us"
  assert reader.refresh()["current"] == "pinyin"
  assert reader.pending == "" and selected == ["pinyin"]
  live["current"] = ""
  reader.select_next()
  live["methods"] = ["pinyin"]
  reader.refresh()
  assert reader.pending == ""
print("ok - desktop clicks update the label, cycle pending choices, and apply once a text context exists")

with patch.object(indicator, "keyboard_layouts", return_value=([], 0)), patch.object(indicator, "snapshot", return_value={"methods": ["keyboard-us", "keyboard-fr"], "current": "keyboard-us"}), patch.object(indicator, "call") as call:
  indicator.Indicator(None).select_next()
  assert call.call_args_list[0].args[2].unpack() == ("keyboard-fr",)
print("ok - the shortcut cycles Fcitx keyboard methods without requiring a bar widget")

assert indicator.layout_switches(["us", "fr"], 0) == [["niri", "msg", "action", "switch-layout", "1"]]
assert indicator.layout_switches(["us", "fr"], 1) == [["niri", "msg", "action", "switch-layout", "0"]]
assert indicator.layout_switches(["us", "fr"], 0, index=1) == [["niri", "msg", "action", "switch-layout", "1"]]
assert indicator.layout_switches(["us"], 0) == []
assert indicator.layout_switches([], 0) == []
print("ok - layout switching asks Niri for the next, previous, or named layout index")

def reader_cycle(state, layouts, current_index):
  with patch.object(indicator, "keyboard_layouts", return_value=(layouts, current_index)), patch.object(indicator, "snapshot", return_value=dict(state)), patch.object(indicator, "call") as call, patch.object(indicator.subprocess, "run") as process:
    indicator.Indicator(None).select_next()
  return call, [command.args[0] for command in process.call_args_list]

layouts = ["us", "fr"]
state = {"methods": ["keyboard-us", "mozc", "hangul"], "current": "keyboard-us"}
assert indicator.cycle_choice(state, layouts, 0) == ("keyboard-us", 1)
call, commands = reader_cycle(state, layouts, 0)
assert commands and commands[0][-1] == "1"
assert all(item.args[2].unpack() == ("keyboard-us",) for item in call.call_args_list if item.args[1] == "SetCurrentIM")
assert indicator.cycle_choice(state, layouts, 1) == ("mozc", None)
state["current"] = "mozc"
assert indicator.cycle_choice(state, layouts, 0) == ("hangul", None)
state["current"] = "hangul"
assert indicator.cycle_choice(state, layouts, 0) == ("keyboard-us", 0)
call, commands = reader_cycle(state, layouts, 0)
assert call.call_args_list[0].args[2].unpack() == ("keyboard-us",)
assert commands and commands[0][-1] == "0"
print("ok - layouts and composition engines share one cycle and returning to direct input resets the layout")

live = {"methods": ["keyboard-us", "pinyin"], "current": "", "name": "", "label": "", "language": ""}
selected.clear()
def fake_process(command, **kwargs):
  if command[:4] == ["niri", "msg", "--json", "keyboard-layouts"]:
    return subprocess.CompletedProcess(command, 0, stdout=json.dumps({"names": ["us", "dk"], "current_idx": 0}))
  return subprocess.CompletedProcess(command, 0, stdout="")
with patch.object(indicator, "snapshot", side_effect=lambda bus: dict(live)), patch.object(indicator, "call", side_effect=fake_call), patch.object(indicator.subprocess, "run", side_effect=fake_process):
  reader = indicator.Indicator(None)
  reader.last = "removed-engine"
  reader.select_next()
  reader.select_next()
  assert reader.pending == "pinyin" and selected == []
  assert reader.refresh()["current"] == "pinyin"
  live["current"] = "keyboard-us"
  reader.refresh()
  assert selected == ["pinyin"] and reader.pending == ""
  reader.select_next()
  assert selected[-1] == "keyboard-us"
print("ok - mixed-layout bar clicks queue an engine without focus and apply it when a text field gains focus")

callback = {}
def register(source, flags, fn):
  callback["read"] = fn
  return 1
def exercise():
  assert callback["read"](None, None) == indicator.GLib.SOURCE_CONTINUE
  assert callback["read"](None, None) == indicator.GLib.SOURCE_CONTINUE
state = {"methods": ["keyboard-us", "pinyin"], "current": "keyboard-us", "name": "English", "label": "en", "language": "en"}
loop = Mock()
loop.run.side_effect = exercise
with patch.object(indicator.GLib, "MainLoop", return_value=loop), patch.object(indicator.GLib, "io_add_watch", side_effect=register), patch.object(indicator.GLib, "timeout_add", return_value=1), patch.object(indicator.GLib, "source_remove"), patch.object(indicator.os, "read", return_value=b"cycle\n"), patch.object(indicator, "snapshot", return_value=state), patch.object(indicator, "keyboard_layouts", side_effect=[subprocess.CalledProcessError(1, "niri"), (["us", "dk"], 0)]), patch.object(indicator, "call") as call, patch.object(indicator, "follow"), patch("builtins.print"):
  indicator.watch(None)
  assert call.call_args.args[1] == "SetCurrentIM"
print("ok - a failed compositor query leaves the bar click reader alive for the next request")

with patch.object(indicator, "keyboard_layouts", return_value=(["us", "dk"], 0)), patch.object(indicator, "snapshot", side_effect=indicator.GLib.Error("no fcitx")), patch.object(indicator.subprocess, "run", return_value=subprocess.CompletedProcess([], 0)) as process:
  indicator.Indicator(None).select_next()
  assert process.call_args_list[0].args[0] == ["niri", "msg", "action", "switch-layout", "1"]
print("ok - the shortcut reader cycles compositor layouts when Fcitx is unavailable")

state = {"methods": ["keyboard-us", "mozc", "hangul"], "current": "keyboard-us"}
assert indicator.cycle_choice(state, ["us", "dk"], 0) == ("keyboard-us", 1)
assert indicator.cycle_choice(state, ["us", "dk"], 0, -1) == ("hangul", None)
state["current"] = "mozc"
assert indicator.cycle_choice(state, ["us", "dk"], 0, -1) == ("keyboard-us", 1)
assert indicator.cycle_choice({"methods": ["keyboard-us", "mozc", "hangul"], "current": "keyboard-us"}, [], 0, -1) == ("hangul", None)
assert indicator.layout_switches(["us", "dk"], 0, step=-1)[0][-1] == "1"
print("ok - cycling back walks the same choices in reverse")
PY
