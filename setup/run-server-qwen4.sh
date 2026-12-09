#!/usr/bin/env bash
# Starts llama.cpp with Qwen4-35B-A3B (UD-Q4_K_M) on localhost only. Needs LOCAL_API_KEY.
# Download the model first (see docs/02-agent-setup.md). Needs llama.cpp build 12971 or newer.
set -euo pipefail
: "${LOCAL_API_KEY:?set LOCAL_API_KEY}"
MODEL_FILE="${MODEL_FILE:-/root/.cache/qwen4/UD-Q4_K_M/Qwen4-35B-A3B-abliterated-UD-Q4_K_M-00001-of-00002.gguf}"
N_CPU_MOE="${N_CPU_MOE:-34}"   # 40 = all experts on CPU (safest); lower = faster, more VRAM
CTX="${CTX:-131072}"           # keep equal to "context" in the OpenCode config

docker network inspect llm >/dev/null 2>&1 || docker network create llm
docker rm -f qwen >/dev/null 2>&1 || true

docker run -d --name qwen --gpus all --restart unless-stopped \
  --network llm -p 127.0.0.1:8080:8080 \
  -v llama-models:/root/.cache \
  ghcr.io/ggml-org/llama.cpp:server-cuda \
  -m "$MODEL_FILE" \
  --alias qwen-local \
  --host 0.0.0.0 --port 8080 \
  -ot per_layer_token_embd=CPU -ngl 99 --n-cpu-moe "$N_CPU_MOE" \
  -c "$CTX" -np 1 -b 2048 -ub 1024 \
  --jinja -fa on --cache-type-k q8_0 --cache-type-v q8_0 \
  --temp 0.6 --top-p 0.95 --top-k 20 --min-p 0 \
  --api-key "$LOCAL_API_KEY"

echo "Started. Follow the load with: docker logs -f qwen"
