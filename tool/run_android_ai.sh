#!/bin/bash
# Keep the Firebase CLI configuration outside the repository. Only the
# ReWear Android debug credential is passed to the private debug build.
set -eu
cd "$(dirname "$0")/.."
umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/rewear-ai.XXXXXXXX")"
trap 'unlink "$work/debug.json" 2>/dev/null || true; rmdir "$work"' EXIT
python3 - "$work/debug.json" <<'PY'
import json
import sys
import uuid
from pathlib import Path

app_id = "1:683475882539:android:8817f719e5ce0853cc106e"
path = Path.home() / ".config/configstore/firebase-appcheck.json"
try:
    token = uuid.UUID(json.loads(path.read_text())["tokens"][app_id])
except (KeyError, OSError, ValueError):
    sys.exit("Lipsește tokenul local Firebase App Check pentru ReWear Android.")
Path(sys.argv[1]).write_text(json.dumps({"REWEAR_ANDROID_DEBUG": str(token)}))
PY
flutter run --debug --dart-define-from-file="$work/debug.json"
