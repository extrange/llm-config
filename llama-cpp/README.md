# Muse Glimmer 1.5 30B — llama.cpp

CUDA llama.cpp serving setup for **Muse Glimmer 1.5 30B Uncensored** on
Zephyr (RTX 4070 Ti SUPER 16 GB, Ada / sm_89).

`serve.bat` launches `llama-server.exe` (CUDA 13.5 build `b13709`
at `C:\Users\user\llama.cpp\b13709-cuda13.5`) in **router mode** using the INI
preset `muse-glimmer.ini`. The `[local]` preset is loaded automatically at
startup and served under the API model name **`local`**.

## Files

| File | Purpose |
|---|---|
| `muse-glimmer.ini` | Model preset: HF repos, speculative decoding, context/KV cache, prompt caches, runtime options, `load-on-startup = true` |
| `serve.bat` | Router launcher: host/port, colors/verbosity, metrics, `--models-max 1`, `--models-preset "%~dp0muse-glimmer.ini"` |

Router flags kept in the batch because they apply to the router itself:

```bat
llama-server.exe ^
  --host 0.0.0.0 --port 8080 ^
  --log-colors on ^
  --log-verbosity 4 ^
  --metrics ^
  --models-max 1 ^
  --models-preset "%~dp0muse-glimmer.ini"
```

## Preset (`muse-glimmer.ini`)

| Setting | Value |
|---|---|
| Model name | section `[local]` (router overrides `--alias` with section name) |
| Model | `hf-repo = AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF:IQ3_S_RCO` (`IQ3_S`, 3.4375 bpw) |
| Drafter | `spec-draft-hf = ISTA-DASLab/Muse-Glimmer-1.5-30B-GSQ-RCO-GGUF:Q4_K` |
| Speculative decoding | `spec-type = draft-dflash2`, `spec-draft-n-max = 4`, `spec-draft-sampling = probabilistic` |
| GPU placement | all target and drafter layers on GPU; vision projector on CPU (`mmproj-offload = false`) |
| Context / slots | `ctx-size = 262144`, `parallel = 2`, `kv-unified = true` — one shared KV pool of 262,144 tokens across both slots (128k each when both are full; each slot reports `n_ctx = 262144` unless capped with `kv-unified-per-slot`) |
| KV cache | `cache-type-k = q8_0`, `cache-type-v = q4_0` |
| Batching / threads | `ubatch-size = 512`, `threads = 8` |
| Sampling | `temp = 1.0`, `top-p = 0.95`, `top-k = 64` (Meta's recommended values); `min-p = 0.0`, repeat/presence/frequency penalties neutral, DRY/XTC/Mirostat off |
| Prompt cache | `cache-ram = 8192` MiB; disk cache at `C:\Users\user\llama.cpp\cache\prompts`, capped at `cache-disk-max-size = 20480` MiB |
| Multimodal / template | `jinja = true`, `image-max-tokens = 4096` |
| Prompt date | `chat-template-kwargs = {"current_date": ""}` — removes the template's daily `Current date: <today>` line so the system prompt stays stable and does not reset the KV/prompt cache each day |
| Router behavior | `[*] dedup-cache-models = true`; `[local] load-on-startup = true` |

The model's Jinja template computes `current_date` with `strftime_now('%Y-%m-%d')`
and adds `Current date: ...` to the system prompt when it is truthy. Passing an
empty `current_date` in `chat-template-kwargs` skips that line (the static
`Knowledge cutoff: 2026-02-28.` line remains). To keep the model date-aware
without daily cache resets, set a fixed date instead, e.g.
`chat-template-kwargs = {"current_date": "2026-12-26"}`.

Sampling is pinned in the preset to Meta's model-card recommendation for Muse
Glimmer 1.5: **temperature 1.0, top_p 0.95, top_k 64**. `min-p` is explicitly
disabled (`0.0`) because Meta's recommendation does not use min-p and
llama.cpp's server default would otherwise be `0.05`; repeat/presence/frequency
penalties, DRY, XTC, and Mirostat are neutral/off. Per-request `temperature`,
`top_p`, `top_k`, etc. still override these defaults for that request.

### Router-mode API notes

- Send requests with `"model": "local"`; that is the preset section name and
  the child's `--alias`.
- Router endpoints that address a model instance need the query parameter:
  - `GET /slots?model=local`
  - `GET /metrics?model=local`
  - `GET /props?model=local`
  - Plain `GET /props` returns router info (`"role": "router"`).
- `GET /v1/models` lists `local` plus any other model files already in the
  local Hugging Face cache (as unloaded entries). `dedup-cache-models = true`
  hides cached duplicates of the files the preset uses; clients should still
  request `local`.
- `--models-max 1` keeps only one model loaded on the 16 GB card.
- `GET /health` is the router health check. The `local` model shows
  `status.value = "loading"` until the child is ready; `muse start` waits for
  both.
- Router mode with no API key logs a warning ("do not expose to untrusted
  environments"). The server still binds `0.0.0.0:8080`; keep it on the
  tailnet/trusted network or add an API key before wider exposure.

### Other notes

- Models are downloaded from Hugging Face into
  `%USERPROFILE%\.cache\huggingface\hub` on first use if not already cached.
- Create the disk prompt-cache directory before first start:
  ```powershell
  New-Item -ItemType Directory -Force C:\Users\user\llama.cpp\cache\prompts
  ```
- `serve.bat` expects `llama-server.exe` on `PATH`.
  `muse start` / `muse restart` go through `muse-run.bat`, which prepends the
  CUDA build directory automatically.
- The disk prompt cache is experimental. Clear that directory after changing
  the model, quantization, KV cache type, or context settings.
- The Basalt-Ada backend also uses port 8080; stop it before starting this
  server.

## Machine-local `muse` CLI (not tracked)

`%USERPROFILE%\.local\bin` contains the local wrapper scripts:

- `muse.bat`, `muse-server.ps1`, `muse-run.bat`, `muse-completion.ps1`

```powershell
muse status
muse start
muse stop
muse restart
muse logs 100
muse run
muse help
muse completion powershell
```

- `muse start` launches the router detached through WMI and writes output to
  `C:\Users\user\llama.cpp\logs\muse-glimmer.log`
  (`muse-glimmer.prev.log` holds the previous run).
- The helper scripts point at `C:\AI\llama-cpp\serve.bat`;
  `muse status` reads `local` from `/v1/models` and queries `/slots?model=local`.
- `muse stop` stops the router and its model child process tree.
- `muse logs [N]` tails the log; over SSH use `ssh -t` so Ctrl+C stops only
  the tail.
- PowerShell tab completion loads from the user's PowerShell profile. Over
  SSH, this host's OpenSSH server starts `cmd.exe` by default, which has no
  programmable tab completion; run `powershell` first (or configure
  PowerShell as the OpenSSH `DefaultShell`).
