#!/usr/bin/env python3
"""
Dnevnik deploy: push this project to GitHub, wait for the macOS Actions build,
download the unsigned IPA.

Usage:
    pip install requests
    set GITHUB_TOKEN=ghp_...            (Windows)   |   export GITHUB_TOKEN=ghp_...
    python tools/deploy.py [--repo dnevnik-ios] [--private] [--out PATH]

Token scopes: classic PAT -> `repo` + `workflow`.
Fine-grained PAT -> Administration(write), Contents(write), Workflows(write), Actions(read).
Private repos burn macOS runner minutes at a 10x multiplier; default is a public repo.
"""
import argparse
import base64
import getpass
import io
import os
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path

try:
    import requests
except ImportError:
    sys.exit("Missing dependency: pip install requests")

API = "https://api.github.com"
ROOT = Path(__file__).resolve().parent.parent
ARTIFACT_NAME = "Dnevnik-ipa"
IPA_NAME = "Dnevnik.ipa"


def get_token() -> str:
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token:
        return token.strip()
    if shutil.which("gh"):
        r = subprocess.run(["gh", "auth", "token"], capture_output=True, text=True)
        if r.returncode == 0 and r.stdout.strip():
            return r.stdout.strip()
    return getpass.getpass("GitHub token (not echoed): ").strip()


def git(*args, token=None, check=True):
    cmd = ["git"]
    if token:
        basic = base64.b64encode(f"x-access-token:{token}".encode()).decode()
        cmd += ["-c", f"http.https://github.com/.extraheader=AUTHORIZATION: basic {basic}"]
    cmd += list(args)
    r = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
    if check and r.returncode != 0:
        sys.exit(f"git {args[0]} failed:\n{r.stderr.strip() or r.stdout.strip()}")
    return r


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default="dnevnik-ios")
    ap.add_argument("--private", action="store_true")
    ap.add_argument("--out", default=None, help="Directory for the IPA (default: Desktop)")
    ap.add_argument("--timeout-min", type=int, default=40)
    args = ap.parse_args()

    out_dir = Path(args.out) if args.out else (Path.home() / "Desktop")
    if not out_dir.exists():
        out_dir = Path.home()

    token = get_token()
    s = requests.Session()
    s.headers.update({
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    })

    me = s.get(f"{API}/user")
    if me.status_code != 200:
        sys.exit(f"Token rejected: HTTP {me.status_code}")
    owner = me.json()["login"]
    print(f"[1/6] Authenticated as {owner}")

    repo = f"{owner}/{args.repo}"
    r = s.get(f"{API}/repos/{repo}")
    if r.status_code == 404:
        c = s.post(f"{API}/user/repos", json={"name": args.repo, "private": args.private,
                                              "description": "Dnevnik iOS app"})
        if c.status_code not in (200, 201):
            sys.exit(f"Repo creation failed: HTTP {c.status_code} {c.text}")
        print(f"[2/6] Created {repo} ({'private' if args.private else 'public'})")
    elif r.status_code == 200:
        print(f"[2/6] Repo {repo} exists, reusing")
    else:
        sys.exit(f"Repo lookup failed: HTTP {r.status_code}")

    if not (ROOT / ".git").exists():
        git("init", "-b", "main")
    git("add", "-A")
    if git("diff", "--cached", "--quiet", check=False).returncode == 1:
        git("-c", "user.name=Dnevnik Deploy", "-c", "user.email=deploy@localhost",
            "commit", "-m", "Dnevnik iOS app")
    if git("rev-parse", "HEAD", check=False).returncode != 0:
        sys.exit("Nothing to commit and no history.")
    git("remote", "remove", "origin", check=False)
    git("remote", "add", "origin", f"https://github.com/{repo}.git")
    git("branch", "-M", "main")
    git("push", "-u", "origin", "main", token=token)
    sha = git("rev-parse", "HEAD").stdout.strip()
    print(f"[3/6] Pushed {sha[:8]}")

    run = None
    deadline = time.time() + 5 * 60
    while time.time() < deadline and run is None:
        runs = s.get(f"{API}/repos/{repo}/actions/runs", params={"head_sha": sha}).json().get("workflow_runs", [])
        if runs:
            run = runs[0]
        else:
            time.sleep(8)
    if run is None:
        sys.exit("No workflow run appeared. Check that Actions is enabled for the repo.")
    print(f"[4/6] Run {run['id']}: {run['html_url']}")

    deadline = time.time() + args.timeout_min * 60
    while time.time() < deadline:
        run = s.get(f"{API}/repos/{repo}/actions/runs/{run['id']}").json()
        if run["status"] == "completed":
            break
        print(f"      status: {run['status']}")
        time.sleep(20)
    else:
        sys.exit("Build timed out; it may still be running on GitHub.")
    if run["conclusion"] != "success":
        sys.exit(f"Build finished with '{run['conclusion']}'. Open {run['html_url']} (artifact 'build-log' has the tail).")
    print("[5/6] Build succeeded")

    arts = s.get(f"{API}/repos/{repo}/actions/runs/{run['id']}/artifacts").json().get("artifacts", [])
    art = next((a for a in arts if a["name"] == ARTIFACT_NAME), None)
    if art is None:
        sys.exit("Artifact not found.")
    try:
        dl = s.get(art["archive_download_url"])
    except requests.exceptions.ConnectionError:
        sys.exit(f"Build OK, artifact host unreachable from here. Get the IPA from https://github.com/{repo}/releases")
    if dl.status_code != 200:
        sys.exit(f"Artifact download failed: HTTP {dl.status_code}")
    with zipfile.ZipFile(io.BytesIO(dl.content)) as z:
        z.extract(IPA_NAME, out_dir)
    print(f"[6/6] IPA saved: {out_dir / IPA_NAME}")
    print("Unsigned IPA: sign and install with Sideloadly / AltStore (free Apple ID, 7-day signature).")


if __name__ == "__main__":
    main()
