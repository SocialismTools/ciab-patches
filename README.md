# ciab-patches

The small set of changes that Chapter in a Box's cloud service runs on top of upstream
[OpenCloud](https://github.com/opencloud-eu/opencloud) and
[Euro-Office](https://github.com/Euro-Office/DocumentServer).

The service is a deliberately minimal fork. Every difference from upstream is one patch file in
this repository, with a record of why it exists and where it stands upstream. Patches that
upstream accepts are deleted here as soon as a release contains them.

## Patches

<!-- patches:start -->
| Patch | What | Status | Upstream |
| --- | --- | --- | --- |
| [opencloud/0010-docs-api-config.patch](patches/opencloud/0010-docs-api-config.patch) | feat(collaboration): send editor settings to EuroOffice as docs_api_config | not sent | none yet |
<!-- patches:end -->

Status is one of `not sent`, `sent`, `merged` (deleted at the next release) or `permanent`
(upstream won't take it; the patch says why).

## How it works

- `upstream.env` pins the upstream release and the stock image.
- `scripts/apply.sh` checks out upstream at that release and applies `patches/<component>/*.patch` in order.
- `scripts/build.sh` builds the patched source and puts the result on top of upstream's stock image.
  Each patch's `Test:` command runs inside the build.
- `tests/smoke.sh` starts the built image and checks that it serves.
- On `main`, the image is published as `ghcr.io/socialismtools/opencloud:<upstream version>-fork.<commit>`.
  The commit is this repository's, so an image always names the exact source it was built from.
- `scripts/update.sh` runs weekly. When upstream has a newer release it opens a pull request that
  moves to it, dropping patches the release already contains.

Production only pulls published images. Moving production to a new image is a manual step.

## Production's settings

`opencloud-local/` is production's settings folder. The server runs from a clone of this repository in
`/srv/ciab-patches`, and `/srv/opencloud-local` links to its `opencloud-local/`. The folder holds
the Compose override, app and file-type menus, branding, editor settings and Euro-Office autosave.
Its README lists each file. Upstream's `opencloud-compose` stays untouched in `/srv/opencloud`, and
`opencloud-local/env.example` is that folder's `.env` without its secrets.

The web apps and editor plugins are other projects' releases, so they aren't in git.
`scripts/addons.py` puts the latest ones in place.

The dev server builds its test copy from this folder, so a settings change is tried there first.

A settings change goes through a pull request like any other. It reaches production when a person
applies it on the server: `git -C /srv/ciab-patches pull`, then `scripts/addons.py` there for the
newest add-ons, then `docker compose up -d --force-recreate opencloud euro-office` in `/srv/opencloud`.
Never edit the server's clone by hand; `scripts/promote.sh` refuses to run while it has local changes.
If main names an image production isn't running yet, promote it first: pulling would switch the image
without a backup or a check.

## Promoting to production

First merge a pull request that names the new image in `opencloud-local/local.yml`.
A person gives the go-ahead for each promotion. Then:

```
CIAB_PROD_SSH=root@<server> scripts/promote.sh ghcr.io/socialismtools/opencloud:<tag>
```

It pulls the image, stops OpenCloud, copies its data and config volumes to `/srv/backups` on the server,
moves the server's clone to `main`, and checks that the service and the editor come back. If the check
fails it puts the old commit and the copied data back. `--rehearse-rollback` fails the check on purpose.

OpenCloud keeps file metadata in extended attributes, so its data is only ever copied with `cp -a`.
A plain `tar` drops them and the result is unreadable.

## Rules for patches

- Keep the difference from upstream as small as it can be. Prefer a setting, a web app or a plugin
  over a patch, and prefer a patch that adds a setting or hook over one that changes behaviour in place.
- One change per patch, with a test, written against the pinned release.
- Unpatched upstream must always be able to read the service's data.
- Take extra care with storage formats, sign-in and sharing permissions, and avoid `permanent`
  patches there.
- A security release is never delayed by a patch: drop the patch, or run stock.

## A patch file

A patch is `git format-patch` output. Its record is the trailers at the end of the commit message:

```
Patch-Status: not sent | sent | merged | permanent
Upstream: <issue or pull request URL, or "none yet">
Reason: <why the service needs it>
Remove-When: <what has to happen for it to be deleted>
Test: <command, run in the patched source during the build>
Assisted-by: <AGENT_NAME:MODEL_VERSION, when an AI tool helped>
```

To add or change one: run `scripts/apply.sh`, commit in `work/opencloud`, then
`git -C work/opencloud format-patch -1 --no-signature --zero-commit -o ../../patches/opencloud/`,
rename it `NNNN-short-name.patch`, and run `scripts/status.sh`.

## Contributing upstream

Patches are offered upstream wherever upstream might want them, following each project's own
rules, including its rules on AI-assisted work
([OpenCloud](https://github.com/opencloud-eu/.github/blob/main/profile/AI_GUIDELINE.md),
[Euro-Office](https://github.com/Euro-Office/.github/blob/main/AI_POLICY.md)).

## Licences

Each patch is a change to its upstream project and carries that project's licence: Apache-2.0 for
OpenCloud, AGPL-3.0 for Euro-Office. The scripts and build files here are Apache-2.0.
