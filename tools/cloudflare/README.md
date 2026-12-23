# Cloudflare

The game's first data host: a Worker with files only, named `farpoint-horizon`, on the free plan
([how the game reaches a browser](../../docs/guides/web-delivery.md)).

| File | What it does |
|---|---|
| `wrangler.jsonc` | The project's settings |
| `pieces.sh` | Publishes a folder of pieces; `tools/dev/publish-data.sh` calls it |
| `preview.sh` | Builds the game and puts it whole at a temporary address, to play it before it is released |

On a person's machine, `npx wrangler@4 login` once. On GitHub, the secret `CLOUDFLARE_API_TOKEN` and the variable
`CLOUDFLARE_ACCOUNT_ID`; without them the pieces go only to GitHub Pages, and the run says so.
