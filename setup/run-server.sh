#!/usr/bin/env bash
# Starts the llama.cpp model server on localhost only. Needs LOCAL_API_KEY and MODEL.
set -euo pipefail
: "${LOCAL_API_KEY:?set LOCAL_API_KEY (e.g. openssl rand -hex 20)}"
: "${MODEL:?set MODEL to a GGUF repo, e.g. <user>/<Qwen3.6-35B-A3B-GGUF-repo>:Q4_K_M}"
N_CPU_MOE="${N_CPU_MOE:-30}"   # lower = more experts on GPU = faster, until VRAM runs out

docker network inspect llm >/dev/null 2>&1 || docker network create llm
docker volume create llama-models >/dev/null
docker rm -f qwen >/dev/null 2>&1 || true

docker run -d --name qwen --gpus all --restart unless-stopped \
  --network llm -p 127.0.0.1:8080:8080 \
  -v llama-models:/root/.cache \
  ghcr.io/ggml-org/llama.cpp:server-cuda \
  -hf "$MODEL" \
  --alias qwen-local --no-mmproj \
  --host 0.0.0.0 --port 8080 \
  -ngl 99 --n-cpu-moe "$N_CPU_MOE" \
  -c 65536 -np 1 -b 2048 -ub 1024 \
  --jinja -fa on --cache-type-k q8_0 --cache-type-v q8_0 \
  --load-mode none --cache-reuse 256 \
  --temp 0.6 --top-p 0.95 --top-k 20 --min-p 0 \
  --api-key "$LOCAL_API_KEY"

echo "Started. Follow the load with: docker logs -f qwen"
