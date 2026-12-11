#!/usr/bin/env python3
"""Puts the latest releases of the service's web apps and editor plugins into opencloud-local/.

They are other projects' release files, so git ignores them and each run takes the newest.
Everything is downloaded before anything is replaced, so a failed run leaves the old files.
Usage: scripts/addons.py [settings folder, default opencloud-local]
"""
import io, json, shutil, sys, tarfile, tempfile, urllib.request, zipfile
from pathlib import Path

APPS = ["maps", "draw-io", "external-sites"]  # opencloud-eu/web-extensions
EXTRA_PLUGINS = ["bergamot"]                  # Euro-Office/plugins, on top of its default bundle


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "ciab-patches"})
    return urllib.request.urlopen(req, timeout=120).read()


dest = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "opencloud-local"
tmp = Path(tempfile.mkdtemp(dir=dest))
try:
    releases = json.loads(get("https://api.github.com/repos/opencloud-eu/web-extensions/releases?per_page=100"))
    for app in APPS:  # each zip holds one folder named after the app
        rel = next(r for r in releases if r["tag_name"].startswith(app + "-v") and not r["prerelease"])
        url = next(a["browser_download_url"] for a in rel["assets"] if a["name"].endswith(".zip"))
        zipfile.ZipFile(io.BytesIO(get(url))).extractall(tmp / "apps")
        print(app, rel["tag_name"])

    rel = json.loads(get("https://api.github.com/repos/Euro-Office/plugins/releases/latest"))
    assets = {a["name"]: a["browser_download_url"] for a in rel["assets"]}
    bundle = next(n for n in assets if n.startswith("sdkjs-plugins-") and n.endswith(".tar.gz"))
    tarfile.open(fileobj=io.BytesIO(get(assets[bundle]))).extractall(tmp / "plugins", filter="data")
    names = json.loads((tmp / "plugins/plugin-list-default.json").read_text())
    for name in EXTRA_PLUGINS:
        zipfile.ZipFile(io.BytesIO(get(assets[name + ".plugin"]))).extractall(tmp / "plugins" / name)
        names.append(name)
    (tmp / "plugins/plugin-list-default.json").write_text(json.dumps(names))
    print("plugins", rel["tag_name"], ", ".join(names))

    for src, target in [(tmp / "apps" / a, dest / "apps" / a) for a in APPS] + [(tmp / "plugins", dest / "euro-office/plugins")]:
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.rmtree(target, ignore_errors=True)
        src.rename(target)
finally:
    shutil.rmtree(tmp, ignore_errors=True)
