#!/usr/bin/env bash
# ============================================================================
#  GitHub Pages enable karo is repo ke liye (main branch / root).
#  Usage:  bash setup-pages.sh <GITHUB_TOKEN> [owner] [repo]
# ============================================================================
set -uo pipefail

TOKEN="${1:-${GITHUB_TOKEN:-}}"
[ -n "$TOKEN" ] || { echo "Usage: bash setup-pages.sh <GITHUB_TOKEN> [owner] [repo]"; exit 1; }

API="https://api.github.com"
gh() { curl -s -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" "$@"; }

OWNER="${2:-$(gh "$API/user" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("login",""))')}"
REPO="${3:-apk-fspatch}"
echo "repo: $OWNER/$REPO"

# 1) Pages already on?
CODE=$(curl -s -o /tmp/pages.json -w '%{http_code}' \
  -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" \
  "$API/repos/$OWNER/$REPO/pages")

if [ "$CODE" = "200" ]; then
  echo "Pages pehle se on hai"
else
  echo "Pages enable kar raha hoon..."
  BODY=$(printf '{"source":{"branch":"main","path":"/"}}')
  # build_type legacy = branch se serve (workflow chahiye nahi)
  RES=$(gh -X POST "$API/repos/$OWNER/$REPO/pages" \
        -H "Content-Type: application/json" \
        -d "{\"source\":{\"branch\":\"main\",\"path\":\"/\"},\"build_type\":\"legacy\"}")
  echo "$RES" | head -c 400; echo
  if echo "$RES" | grep -q '"message"'; then
    echo "-> Agar 'Not Found' aaya to token me 'Pages: Read and write' permission chahiye."
    echo "-> Ya manually: Settings -> Pages -> Deploy from a branch -> main / (root)"
  fi
fi

# 2) status
gh "$API/repos/$OWNER/$REPO/pages" | python3 -c 'import sys,json
try:
    d=json.load(sys.stdin)
    print("URL :", d.get("html_url"))
    print("state:", d.get("status"))
except Exception:
    pass'

echo
echo "SITE: https://$(echo "$OWNER" | tr 'A-Z' 'a-z').github.io/$REPO/"
echo "(pehli baar 1-2 minute lag sakte hain)"
