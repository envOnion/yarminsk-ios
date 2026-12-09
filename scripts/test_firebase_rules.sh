#!/usr/bin/env bash
set -euo pipefail
task_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$task_root"
firebase emulators:exec --only database --project demo-yarminsk-rules \
  --config firebase.json 'npm --prefix Tests/FirebaseRules test'
