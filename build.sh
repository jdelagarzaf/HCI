#!/bin/sh
# Full site in dist/: shell at /, Flutter app at /app/. Usage: ./build.sh [shell]
set -e; cd "$(dirname "$0")"
[ "$1" = shell ] || (cd app && flutter build web --release --base-href "${BASE:-/HCI/relook/}app/" --no-web-resources-cdn)
(cd shell && npx vite build)
cp -R app/build/web dist/app
rm -f dist/app/flutter_service_worker.js dist/app/.last_build_id; find dist -name '*.symbols' -delete
