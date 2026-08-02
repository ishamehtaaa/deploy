#!/bin/sh
# Bootstrap (or update) the whole ishamehta.ca stack on this machine.
#
#   git clone git@github.com:ishamehtaaa/deploy.git && cd deploy && ./deploy.sh
#
# Idempotent: clones the app repos next to this one (pulls them if already
# there), seeds each app's .env from its .env.example, creates the named
# volumes the compose file expects, then builds and starts everything.
# On a brand-new machine it stops after seeding the .env files so you can
# fill in the secrets — re-run it once they're set.
#
# Expects: git, docker with the compose plugin, and (for the detector image)
# ~8 GB RAM. DNS for ishamehta.ca / wiki.ishamehta.ca must point at this
# machine before Caddy can obtain certificates — the stack still starts
# without that; certs are retried automatically.
set -eu
cd "$(dirname "$0")"

GITHUB=git@github.com:ishamehtaaa
REPOS="website wiki-rewrite airplane"

fail() { echo "deploy.sh: $*" >&2; exit 1; }

command -v git >/dev/null || fail "git is not installed"
command -v docker >/dev/null || fail "docker is not installed"
docker compose version >/dev/null 2>&1 || fail "docker compose plugin is not installed"

echo "== app repos (siblings of $(pwd))"
for r in $REPOS; do
  if [ -d "../$r/.git" ]; then
    git -C "../$r" pull --ff-only || echo "  ../$r: pull skipped (local changes or diverged) — deploying what's checked out"
  else
    git clone "$GITHUB/$r.git" "../$r"
  fi
done

echo "== secrets"
unfilled=0
for r in $REPOS; do
  if [ ! -f "../$r/.env" ]; then
    cp "../$r/.env.example" "../$r/.env"
    echo "  created ../$r/.env from .env.example"
  fi
  if cmp -s "../$r/.env" "../$r/.env.example"; then
    echo "  ../$r/.env still matches the example — fill in real values"
    unfilled=1
  fi
done
[ "$unfilled" -eq 0 ] || fail "fill in the .env files above, then re-run ./deploy.sh"

# The compose file declares these volumes external so container recreation can
# never delete data. On a fresh machine they don't exist yet — create them
# empty (migrating? restore your backups into them before first start).
echo "== volumes"
for v in data caddy_data caddy_config; do
  docker volume inspect "$v" >/dev/null 2>&1 || docker volume create "$v"
done

echo "== build + start (first build downloads the ~1.7 GB detector weights)"
docker compose up -d --build

echo
docker compose ps
echo
echo "  https://ishamehta.ca | https://wiki.ishamehta.ca"
echo "  detector loads for ~30s after start; until then the wiki shows 'Detector offline'"
echo "  logs: docker compose logs -f caddy"
