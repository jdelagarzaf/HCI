#!/bin/sh
# Tests, builds and publishes the site: only relook/ on the `web` branch changes.
set -e; cd "$(dirname "$0")"
[ -z "$(git status --porcelain)" ] || { echo "Ci sono modifiche non salvate: prima git commit."; exit 1; }
git fetch origin sorgente web:refs/remotes/origin/web
[ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || { echo "Non sei allineato al gruppo: prima git pull e git push."; exit 1; }
(cd app && flutter test)
./build.sh
W=$(mktemp -d); trap 'git worktree remove --force "$W"' EXIT
git worktree add --detach "$W" origin/web
rsync -a --delete --exclude .DS_Store dist/ "$W/relook/"
git -C "$W" add relook
git -C "$W" diff --cached --quiet && { echo "Il sito è già aggiornato."; exit 0; }
git -C "$W" commit -m "Aggiorna il prototipo Relook"
[ -z "$PROVA" ] || { git -C "$W" show --stat --format=%s | tail -5; echo "Prova: niente pubblicato."; exit 0; }
git -C "$W" push origin HEAD:web
echo "Fatto: il sito si aggiorna in un paio di minuti."
