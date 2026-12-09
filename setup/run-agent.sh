#!/usr/bin/env bash
# Starts OpenCode V2 in a sandbox container on ONE project folder (default: current directory).
set -euo pipefail
: "${LOCAL_API_KEY:?set LOCAL_API_KEY}"
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "${1:-$PWD}" && pwd)"
SKILLS="${SKILLS_DIR:-$HERE/skills}"; mkdir -p "$SKILLS"
CONFIG="$(cd "${CONFIG_DIR:-$HERE/config}" && pwd)"   # use setup/config-qwen4 for Qwen4

docker image inspect oc-local >/dev/null 2>&1 || docker build -t oc-local "$HERE"
until curl -fs http://127.0.0.1:8080/health >/dev/null; do echo "waiting for model..."; sleep 3; done
docker rm -f oc >/dev/null 2>&1 || true

docker run -it --rm --name oc --network llm \
  -e LOCAL_API_KEY \
  -v "$PROJECT":/work \
  -v "$SKILLS":/work/.skills:ro \
  -v "$CONFIG":/root/.config/opencode \
  -v oc-data:/root/.local/share/opencode \
  oc-local opencode
