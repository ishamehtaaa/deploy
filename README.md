# Deploy — ishamehta.ca stack

Single Docker Compose project that runs the whole domain: Caddy (TLS + reverse
proxy) in front of the `website` and `wiki` apps, all on one `web` network.

| URL                  | Service        | Internal port |
| -------------------- | -------------- | ------------- |
| `ishamehta.ca`       | `website`      | 3000          |
| `wiki.ishamehta.ca`  | `wiki`         | 2000          |
| — (wiki-internal)    | `detector`     | 8756          |
| — (outbound only)    | `flight-deals` | —             |

The `detector` service is the wikidetect ML scoring server the wiki app's
`/api/detect` bridge talks to (`WIKIDETECT_URL=http://detector:8756`). Its
image bakes in the desklib DeBERTa-large weights, so the first build downloads
~1.7 GB once; at runtime it needs ~4 GB RAM and ~30s to load before `/health`
answers. Budget 8 GB RAM for the full stack.

## Fresh machine

```sh
git clone git@github.com:ishamehtaaa/deploy.git && cd deploy && ./deploy.sh
```

`deploy.sh` is idempotent: it clones/pulls the app repos as siblings of this
directory, seeds each `.env` from its `.env.example` (stopping so you can fill
in secrets on first run), creates the external volumes, and runs
`docker compose up -d --build`. Re-run it any time to deploy latest.

## Operate

```sh
./deploy.sh                      # pull latest + rebuild + restart
docker compose up -d --build     # same, without pulling the repos
docker compose ps                # status
docker compose logs -f caddy     # follow proxy logs
docker compose down              # stop (named volumes/data preserved)
```

## Secrets

Nothing secret lives here. Each app keeps its own git-ignored `.env`, loaded via
`env_file` in `docker-compose.yml`:

- `../website/.env`      → `SITE_PASSWORD`
- `../wiki-rewrite/.env` → `ANTHROPIC_API_KEY`
- `../airplane/.env`     → `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`

## Add another app/subdomain

1. Add a service (distinct name, no published ports) on the `web` network.
2. Add a block to `Caddyfile`: `sub.ishamehta.ca { reverse_proxy <service>:<port> }`.
3. `docker compose up -d --build`.

> Service **names** double as DNS aliases on the network, so keep them unique —
> a duplicate `app` service across projects was what caused an apex 502 before
> this stack was unified.

## Data / volumes

`data` (website SQLite), `caddy_data` and `caddy_config` (issued TLS certs) are
declared `external` so recreating containers never touches them. `./deploy.sh`
creates them empty on a fresh machine — if you're migrating, restore backups
into them before first start.
