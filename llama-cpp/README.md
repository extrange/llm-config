# Muse Glimmer 1.5 30B — llama.cpp

CUDA llama.cpp serving setup for **Muse Glimmer 1.5 30B Uncensored** on
Zephyr (RTX 4070 Ti SUPER 16 GB, Ada / sm_89).

`serve-muse-glimmer.bat` launches `llama-server.exe` from the CUDA 13.5 build
at `C:\Users\user\llama.cpp\b13709-cuda13.5` (build `b13709`).

## Configuration

| Setting | Value |
|---|---|
| Model | `AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF:IQ3_S_RCO` (`IQ3_S`, 3.4375 bpw) |
| Drafter | `ISTA-DASLab/Muse-Glimmer-1.5-30B-GSQ-RCO-GGUF:Q4_K` |
| Speculative decoding | `draft-dflash2`, `--spec-draft-n-max 4`, `--spec-draft-sampling probabilistic` |
| GPU placement | all target and drafter layers on GPU; vision projector on CPU (`--no-mmproj-offload`) |
| Context | 232,000 tokens (232,192 effective), `--parallel 1` |
| KV cache | `q8_0` keys, `q4_0` values |
| Batching / threads | `--ubatch-size 512`, `--threads 8` |
| Prompt cache | RAM 8192 MiB; experimental disk cache at `C:\Users\user\llama.cpp\cache\prompts`, capped at 20,480 MiB |
| API | `0.0.0.0:8080`, alias `local`, no API key, `--jinja`, `--metrics`, vision enabled (`--image-max-tokens 4096`) |

Notes:

- Models are downloaded from Hugging Face into
  `%USERPROFILE%\.cache\huggingface\hub` on first use if not already cached.
- Create the disk prompt-cache directory before first start:
  ```powershell
  New-Item -ItemType Directory -Force C:\Users\user\llama.cpp\cache\prompts
  ```
- `serve-muse-glimmer.bat` expects `llama-server.exe` on `PATH`.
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

- `muse start` launches the server detached through WMI and writes output to
  `C:\Users\user\llama.cpp\logs\muse-glimmer.log`
  (`muse-glimmer.prev.log` holds the previous run).
- The helper scripts point at this repo's
  `C:\AI\llama-cpp\serve-muse-glimmer.bat`.
- `muse logs [N]` tails the log; over SSH use `ssh -t` so Ctrl+C stops only
  the tail.
- PowerShell tab completion loads from the user's PowerShell profile. Over
  SSH, this host's OpenSSH server starts `cmd.exe` by default, which has no
  programmable tab completion; run `powershell` first (or configure
  PowerShell as the OpenSSH `DefaultShell`).
