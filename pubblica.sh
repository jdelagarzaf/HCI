#!/bin/sh
# Tests, builds and publishes the site: only relook/ on the `web` branch changes.
set -e; cd "$(dirname "$0")"
[ -z "$(git status --porcelain)" ] || { echo "Ci sono modifiche non salvate: prima git commit."; exit 1; }
git fetch origin sorgente
[ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || { echo "Non sei allineato al gruppo: prima git pull e git push."; exit 1; }
(cd app && flutter test)
./build.sh
W=$(mktemp -d); trap 'git worktree remove --force "$W"' EXIT
# The site's history weighs 500 MB: fetch only the file list of its last version and leave everything outside relook/ as it is.
git fetch --depth 1 --filter=blob:none origin +web:refs/remotes/origin/web
git worktree add --no-checkout --detach "$W" origin/web
git -C "$W" read-tree HEAD
mkdir "$W/relook"; rsync -a --exclude .DS_Store dist/ "$W/relook/"
git -C "$W" add -A relook
git -C "$W" diff --cached --quiet && { echo "Il sito è già aggiornato."; exit 0; }
git -C "$W" commit -q -m "Aggiorna il prototipo Relook"
[ -z "$PROVA" ] || { git -C "$W" diff-tree --no-commit-id -r --name-status HEAD | cut -f1 | sort | uniq -c; git -C "$W" diff-tree --no-commit-id -r --name-only HEAD | grep -v '^relook/' || echo "Fuori da relook/: nessuna modifica"; echo "Prova: niente pubblicato."; exit 0; }
git -C "$W" push origin HEAD:web
echo "Fatto: il sito si aggiorna in un paio di minuti."
