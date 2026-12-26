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
| Context / slots | `ctx-size = 262144`, `parallel = 4`, `kv-unified = true` — one shared KV pool of 262,144 tokens across four slots (64k each when all four are full; each slot reports `n_ctx = 262144` unless capped with `kv-unified-per-slot`) |
| KV cache | `cache-type-k = q8_0`, `cache-type-v = q4_0` |
| Batching / threads | `ubatch-size = 512`, `threads = 8` |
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

### Parallel-slot benchmark (4 × 64k shared KV)

Measured on 2026-12-26 on Zephyr with `parallel = 4`, `ctx-size = 262144`,
`kv-unified = true`, and `kv-unified-per-slot = 65536` so each of the four
slots was capped at 65,536 tokens inside the shared 262,144-token pool. All
other model/runtime settings matched the preset (`spec-draft-n-max = 4`,
probabilistic drafting, `ubatch-size = 512`, `q8_0` K / `q4_0` V,
`threads = 8`, date line disabled). The benchmark ran directly on
`llama-server` with per-request prompt caching disabled. The preset itself
leaves `kv-unified-per-slot` unset, so a lone request can still use the full
shared pool.

Workload: fixed 167-token prompt, `max_tokens = 1024`, `ignore_eos = true`,
`cache_prompt = false`, distinct seeds, 3 rounds per concurrency level. All
requests produced exactly 1,024 tokens (`finish_reason = length`), and all
four slots were simultaneously busy in every 4-stream round.

| Active streams | Per-stream decode median | Aggregate throughput (wall makespan) | Sum of stream decode rates | Median makespan | Draft acceptance |
|---:|---:|---:|---:|---:|---:|
| 1 | 92.1 tok/s | 90.6 tok/s | 92.1 tok/s | 11.31 s | 50.8% |
| 2 | 70.8 tok/s | 136.0 tok/s | 139.8 tok/s | 15.05 s | 48.4% |
| 4 | 61.1 tok/s | 224.7 tok/s | 245.8 tok/s | 18.23 s | 49.7% |

- **4-stream rounds:** aggregate makespan throughput 224.7 / 233.7 / 223.7
  tok/s; makespan 18.23 / 17.53 / 18.31 s; per-stream decode range
  57.7–64.5 tok/s.
- **Scaling vs. one stream:** 2 streams = 1.50× aggregate; 4 streams = 2.48×
  aggregate. Per-stream speed at 4 streams is 66% of solo speed. Adding two
  more streams (2 → 4) raises aggregate throughput by 65% while per-stream
  speed drops only ~14%.
- **Memory:** fit succeeded with no warnings; after warmup 1,315 MiB of GPU
  memory was free (1,291 MiB after tests). The 4-slot KV/sequence buffers add
  only a small amount over 2 slots.
- **Metric definitions:** aggregate makespan throughput is total generated
  tokens divided by wall-clock time from simultaneous release to the last
  response (includes prefill and tail); sum of stream decode rates is the sum
  of per-request decode `tok/s` from API timings. Medians are across 3 rounds /
  all requests in those rounds.
- Not directly comparable to the earlier 10k-token, `q4_0`-K benchmarks: these
  results use 1024-token outputs (about 50% draft acceptance), the current
  `q8_0` K / `q4_0` V cache, and the current preset.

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
