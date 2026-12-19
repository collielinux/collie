#!/bin/bash

source "$(dirname "$0")/base-test.sh"
source "$ROOT/test/acceptance.d/base-test.sh"

mkdir -p "$(dirname "$0")/fixtures"
niri() {
  if [[ $* == "msg --json windows" ]]; then
    printf '[{"id":1,"app_id":"org.example.App","title":"Example"}]\n'
  elif [[ $* == "msg --json layers" ]]; then
    printf '[{"namespace":"visible-layer"},{"namespace":"parked-layer"}]\n'
  elif [[ $* == "msg --json outputs" ]]; then
    printf '{"DP-1":{"logical":{"x":0,"y":0,"width":1920,"height":1080,"scale":1,"transform":"Normal"}}}\n'
  else
    return 1
  fi
}

window_present 'org\.example\.App' && pass "window_present finds a matching app-id" || fail "window_present finds a matching app-id"
window_absent 'other\\.app' && pass "window_absent accepts a missing window" || fail "window_absent accepts a missing window"
layer_present "visible-layer" && pass "layer_present finds a mapped layer" || fail "layer_present finds a mapped layer"
layer_absent "missing-layer" && pass "layer_absent accepts a missing layer" || fail "layer_absent accepts a missing layer"
