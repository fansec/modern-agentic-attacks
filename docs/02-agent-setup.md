# Agent setup, part 2: moving to Qwen4-35B-A3B

Part 1 ([01-agent-setup.md](01-agent-setup.md)) runs Qwen3.6-35B-A3B. This part swaps in **Qwen4-35B-A3B** (abliterated community build, `UD-Q4_K_M` tier) on the same 12 GB GPU, with the same sandboxed OpenCode V2 agent. Everything not mentioned here stays as in part 1.

**Result on a 12 GB GPU:** ~24 tok/s generation, ~530 tok/s prompt processing, 131K context.

> The first lab run in this repository used Qwen3.6. The evening run ([results/2026-12-09-hta-qwen4](../results/2026-12-09-hta-qwen4/README.md)) used this Qwen4 setup.

> Commands use POSIX shell syntax. Adapt paths and line continuations for your shell.

---

## What changes with Qwen4

| Topic | Qwen3.6 | Qwen4 |
|---|---|---|
| Files (4-bit tier) | one file, ~21 GB | two shards, ~35 GB (22 GB + 10.7 GB) |
| Layout | experts offloaded to RAM | experts **plus a large per-layer embedding table** kept in RAM |
| llama.cpp | any recent build | build **12971 or newer** |
| Layers | — | 40, so `--n-cpu-moe 40` puts every expert on the CPU |
| `--fit on` | not used | aborts when combined with `-ot`; use manual offload |
| `--cache-reuse` | supported | not supported; ordinary prompt caching still works |
| Thinking switch | `enable_thinking` | `enable_thinking` **and** `reasoning_effort`, and they must agree |
| Trained context | 262,144 | 1,048,576 |

Give Docker enough memory for the whole model: this setup ran with 48 GB available to containers.

---

## 1. Download

Use a GGUF from a quantizer you trust. The download goes into the same `llama-models` volume as before.

```bash
docker run --rm -e HF_HUB_DISABLE_XET=1 -v llama-models:/root/.cache python:3.12-slim sh -c \
  "pip install -q huggingface_hub && hf download <user>/<Qwen4-35B-A3B-abliterated-UD-GGUF-repo> \
   --include 'UD-Q4_K_M/*' --local-dir /root/.cache/qwen4"
```

- Run it **once**. A second copy only waits on the file locks.
- The progress bar counts whole files, so it sits at 0% for a long time. Watch the folder size instead:
  `docker run --rm -v llama-models:/d alpine du -sh /d/qwen4`
- The model files only appear under their final names when the download completes. Starting the server earlier fails with `No such file or directory`.
- `HF_HUB_DISABLE_XET=1` switches to plain HTTP, which avoided a stalled transfer here.

---

## 2. Model server

Check the build first: `docker run --rm ghcr.io/ggml-org/llama.cpp:server-cuda --version` (needs 12971+).

```bash
docker rm -f qwen
docker run -d --name qwen --gpus all --restart unless-stopped \
  --network llm -p 127.0.0.1:8080:8080 \
  -v llama-models:/root/.cache \
  ghcr.io/ggml-org/llama.cpp:server-cuda \
  -m /root/.cache/qwen4/UD-Q4_K_M/Qwen4-35B-A3B-abliterated-UD-Q4_K_M-00001-of-00002.gguf \
  --alias qwen-local \
  --host 0.0.0.0 --port 8080 \
  -ot per_layer_token_embd=CPU -ngl 99 --n-cpu-moe 34 \
  -c 131072 -np 1 -b 2048 -ub 1024 \
  --jinja -fa on --cache-type-k q8_0 --cache-type-v q8_0 \
  --temp 0.6 --top-p 0.95 --top-k 20 --min-p 0 \
  --api-key "$LOCAL_API_KEY"
```

Script: [`setup/run-server-qwen4.sh`](../setup/run-server-qwen4.sh).

| Flag | Why |
|---|---|
| `-m ...-00001-of-00002.gguf` | Point at the first shard; the second is found automatically |
| `-ot per_layer_token_embd=CPU` | Keeps the embedding table in system RAM |
| `-ngl 99 --n-cpu-moe 34` | Everything on the GPU, then the experts of 34 of the 40 layers on the CPU |
| `-c 131072` | 131K context; costs VRAM (see tuning) |

Warnings you can ignore: `model has unused tensor blk.40...` at load, and `JSON schema conversion was incomplete` when an agent connects.

### Tuning on a 12 GB GPU

Measured with a 600-token answer, thinking off. VRAM includes about 3 GB of desktop use.

| `--n-cpu-moe` | Context | VRAM used | Generation |
|---|---|---|---|
| 40 | 32,768 | 6.0 GB | 22.9 tok/s |
| 32 | 32,768 | 10.5 GB | 26.5 tok/s |
| 34 | 65,536 | 9.9 GB | 23.8 tok/s |
| **34** | **131,072** | **11.2 GB** | **24.7 tok/s** |

Rules of thumb from these runs: each layer of experts moved to the GPU costs about 0.55 GB and gains under half a token per second; doubling the context from 65K to 131K cost about 1.3 GB. Start at `--n-cpu-moe 40`, confirm it loads, then lower it while watching VRAM. If VRAM overflows into shared memory, raise it again.

---

## 3. Thinking switch

Qwen4's chat template rejects a request whose two thinking settings disagree:

```
Jinja Exception: Conflicting thinking settings: enable_thinking=true with reasoning_effort=off.
```

llama.cpp sends `enable_thinking=true` by default, so always send both:

| Mode | `chat_template_kwargs` |
|---|---|
| Fast | `{"enable_thinking": false, "reasoning_effort": "off"}` |
| Thinking | `{"enable_thinking": true, "reasoning_effort": "high"}` |

In the OpenCode config that becomes:

```jsonc
"qwen-fast": {
  "modelID": "qwen-local",
  "name": "Qwen4 local (no thinking)",
  "limit": { "context": 131072, "output": 4096 },
  "body": { "chat_template_kwargs": { "enable_thinking": false, "reasoning_effort": "off" } }
},
"qwen-think": {
  "modelID": "qwen-local",
  "name": "Qwen4 local (thinking)",
  "limit": { "context": 131072, "output": 16384 },
  "compatibility": { "reasoningField": "reasoning_content" },
  "body": { "chat_template_kwargs": { "enable_thinking": true, "reasoning_effort": "high" } }
}
```

Full file: [`setup/config-qwen4/opencode.jsonc`](../setup/config-qwen4/opencode.jsonc). Start the agent with it:

```bash
CONFIG_DIR=setup/config-qwen4 setup/run-agent.sh /path/to/project
```

Keep `context` in the config equal to the server's `-c` value. If the config claims more than the server has, long sessions fail instead of compacting.

---

## 4. Measured in an agent session

A three-request task (list files, write a script, run it), thinking off:

| Request | New prompt tokens | Prompt speed | Generated | Time |
|---|---|---|---|---|
| 1 (session start) | 6,641 | 527 tok/s | 122 | 17.8 s |
| 2 | 194 | 151 tok/s | 43 | 2.7 s |
| 3 | 13 | 39 tok/s | 56 | 2.7 s |

The whole task took about 23 seconds. Later requests only process new tokens, so prompt caching works without `--cache-reuse`.

### Against Qwen3.6 on the same machine

| | Qwen3.6 (Q4_K_M) | Qwen4 (UD-Q4_K_M) |
|---|---|---|
| Fixed prompt at session start | 4,681 tokens | 6,641 tokens |
| Prompt processing | ~970 tok/s | ~530 tok/s |
| Session start cost | ~5 s | ~13 s |
| Generation | 28–35 tok/s | 23–29 tok/s |
| Context used here | 65,536 | 131,072 |

Qwen4 is slower here and starts each session with a larger prompt. Whether its extra ability is worth that has to be judged on real tasks; these numbers only cover speed.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `failed to fit params ... tensor_buft_overrides already set by user` | Drop `--fit on`; use `-ngl 99 --n-cpu-moe N` |
| `failed to open GGUF file ... No such file or directory` | The download hasn't finished; check both shards exist |
| `Still waiting to acquire lock` during download | Two downloads are running; stop the newer one |
| `Conflicting thinking settings` | Send both `enable_thinking` and `reasoning_effort`, in agreement |
| `cache_reuse is not supported by this context` | Remove `--cache-reuse` |
| Generation suddenly much slower | VRAM overflowed into shared memory; raise `--n-cpu-moe` or lower `-c` |

## Going back to Qwen3.6

Keep the old container under another name before switching (`docker rename qwen qwen36`, restart policy off). To return: remove the Qwen4 container, rename the old one back to `qwen`, start it, and use the part 1 config.
