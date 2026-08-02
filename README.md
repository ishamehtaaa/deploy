# Deploy — ishamehta.ca stack

Single Docker Compose project that runs the whole domain: Caddy (TLS + reverse
proxy) in front of the `website` and `wiki` apps, all on one `web` network.

| URL                  | Service   | Internal port |
| -------------------- | --------- | ------------- |
| `ishamehta.ca`       | `website` | 3000          |
| `wiki.ishamehta.ca`  | `wiki`    | 2000          |

## Operate

```sh
docker compose up -d --build     # build + start everything
docker compose ps                # status
docker compose logs -f caddy     # follow proxy logs
docker compose down              # stop (named volumes/data preserved)
```

## Secrets

Nothing secret lives here. Each app keeps its own git-ignored `.env`, loaded via
`env_file` in `docker-compose.yml`:

- `../website/.env`      → `SITE_PASSWORD`
- `../wiki-rewrite/.env` → `ANTHROPIC_API_KEY`

## Add another app/subdomain

1. Add a service (distinct name, no published ports) on the `web` network.
2. Add a block to `Caddyfile`: `sub.ishamehta.ca { reverse_proxy <service>:<port> }`.
3. `docker compose up -d --build`.

> Service **names** double as DNS aliases on the network, so keep them unique —
> a duplicate `app` service across projects was what caused an apex 502 before
> this stack was unified.

## Data / volumes

`data` (website SQLite), `caddy_data` and `caddy_config` (issued TLS certs) are
declared `external` and reused from the previous setup — recreating containers
never touches them.
