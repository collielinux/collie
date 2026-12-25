#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# A locked binding that missed a change once read locked after an unlock, and
# the lock before suspend took that for done, so the machine resumed unlocked.
# The session lock only changes state under a compositor, so nothing offscreen
# can make it disagree with a binding; this reads the source instead, as the
# one guard on a lock that must hold.
run_node_test <<'JS'
const fs = require('fs')
const { displayName } = requireFromRoot('shell/plugins/lock/AccountModel.js')
const serviceQml = fs.readFileSync(path.join(root, 'shell/plugins/lock/Service.qml'), 'utf8')

assert(
  /function currentlyLocked\(\) \{\s*return lockRequested \|\| sessionLock\.locked \|\| sessionLock\.secure\s*\}/.test(serviceQml),
  'the lock state is read from the session lock itself, not a cached binding'
)
assert(
  /function lock\(\): string \{[\s\S]*?if \(!root\.currentlyLocked\(\) && !root\.beginLock\(\)\) return "failed"/.test(serviceQml)
    && /function isLocked\(\): string \{\s*return root\.currentlyLocked\(\)/.test(serviceQml)
    && /locked: root\.currentlyLocked\(\),/.test(serviceQml),
  'lock, isLocked and status decide from the current lock state'
)

const passwd = [
  'root:x:0:0::/root:/bin/bash',
  'rex:x:1000:1000:Rex & Hound,Room 1,,:/home/rex:/bin/bash',
  'rexy:x:1001:1001::/home/rexy:/bin/bash'
].join('\n')
assert(displayName(passwd, 'rex') === 'Rex Rex Hound', 'the lock names an account by its full name alone')
assert(displayName(passwd, 'rexy') === 'rexy', 'an account without a full name goes by its login name')
assert(displayName('', 'rex') === 'rex', 'an account missing from passwd goes by its login name')
JS
