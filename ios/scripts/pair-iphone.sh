#!/bin/zsh
set -euo pipefail
umask 077

if [[ $# -ne 2 ]]; then
  print -u2 'Usage: pair-iphone.sh <device-UDID> <https-server-url>'
  exit 2
fi

project_dir=${0:A:h:h:h}
local_dir="$project_dir/.local"
token_file="$local_dir/iphone-device-token.txt"
pairing_file="$local_dir/site-context-pairing.json"
mkdir -p "$local_dir"

STUDIO_SERVER_URL="$2" STUDIO_TOKEN_FILE="$token_file" STUDIO_PAIRING_FILE="$pairing_file" python3 - <<'PY'
import json
import os
import secrets
from pathlib import Path
from urllib.parse import urlparse

url = os.environ['STUDIO_SERVER_URL'].rstrip('/')
parsed = urlparse(url)
if parsed.scheme != 'https' or not parsed.netloc:
    raise SystemExit('An HTTPS server URL is required.')
token_file = Path(os.environ['STUDIO_TOKEN_FILE'])
if not token_file.exists():
    token_file.write_text(secrets.token_urlsafe(48) + '\n')
    token_file.chmod(0o600)
token = token_file.read_text().strip()
pairing_file = Path(os.environ['STUDIO_PAIRING_FILE'])
pairing_file.write_text(json.dumps({'serverURL': url, 'token': token}) + '\n')
pairing_file.chmod(0o600)
PY

xcrun devicectl device copy to \
  --device "$1" \
  --source "$pairing_file" \
  --destination Documents/site-context-pairing.json \
  --domain-type appDataContainer \
  --domain-identifier studio.kaniks.sitecontext.iphone
xcrun devicectl device process launch --device "$1" --terminate-existing studio.kaniks.sitecontext.iphone
print 'iPhone paired and app opened. The token was not printed or added to Git.'
