# opencloud-local

Settings layered on the stock OpenCloud demo in /srv/opencloud (upstream opencloud-compose, untouched).
On the server, /srv/opencloud-local links to this folder in the clone at /srv/ciab-patches.
Nothing here changes code; it all survives `git pull` in /srv/opencloud and new images.

- local.yml: Compose override, last in COMPOSE_FILE (/srv/opencloud/.env)
- apps/: web apps (OC_APPS_DIR in .env): maps, external-sites and draw-io from opencloud-eu/web-extensions releases. Not in git: `scripts/addons.py` downloads the latest
- apps.yaml: upstream's apps.yaml plus the external-sites menu: "Account" (Authentik) and "Chat" (Fluxer, chat.cloud.ian.gay, added 2026-12-11). Restart opencloud after editing; backup apps.yaml.bak-20261211
- app-registry.yaml: upstream's Euro-Office registry, with OpenDocument files sent to Euro-Office instead of Collabora, plus CSV
- branding/: theme overlay (OpenCloud merges themes/_branding/theme.json over its own theme); placeholder logos
- euro-office/local-production-linux.json: Euro-Office autosave every 5 minutes
- euro-office/plugins/: Euro-Office/plugins' default bundle plus bergamot. Not in git: `scripts/addons.py` downloads the latest
- env.example: /srv/opencloud/.env without its secrets
- requests/docs-api-config/docs_api_config.json: editor settings that patch 0010-docs-api-config sends to Euro-Office: a compact header with no file name, user icon or logo, and no rulers in documents
- opencloud-trash-purge.cron: copied to /etc/cron.d/opencloud-trash-purge
- opencloud-nightly.cron: copied to /etc/cron.d/opencloud-nightly; runs scripts/nightly.sh
