#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
python3 "$ROOT/scripts/prepare-environment.py" --target android
API_PORT=$(python3 - "$ROOT/.env" "$ROOT/scripts" <<'PY'
import sys
from pathlib import Path
from urllib.parse import urlsplit
sys.path.insert(0,sys.argv[2])
from importlib import import_module
config=import_module('prepare-environment').read_env(Path(sys.argv[1]))
u=urlsplit(config.get('API_BASE_URL',''))
if u.scheme!='http' or not u.hostname:
    sys.exit('Le lancement USB attend une API locale HTTP dans express/.env.')
print(u.port or 80)
PY
)
ADB="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}/platform-tools/adb"
if [[ ! -x "$ADB" ]]; then ADB=$(command -v adb); fi
"$ADB" -d reverse "tcp:$API_PORT" "tcp:$API_PORT"
if [[ "${1:-}" == --prepare-only ]]; then exit 0; fi
DEVICE=$("$ADB" -d get-serialno)
cd "$ROOT"
exec flutter run -d "$DEVICE" --dart-define-from-file=.env --dart-define="API_BASE_URL=http://localhost:$API_PORT/api/v1" "$@"
