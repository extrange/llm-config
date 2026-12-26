# llm-config — local LLM serving setup (Zephyr)

Machine-local settings and launchers for serving LLMs on **Zephyr**:
Windows 11 Pro, Ryzen 7 9800X3D, 32 GB RAM, RTX 4070 Ti SUPER 16 GB
(Ada / sm_89).

Repository: <https://github.com/extrange/llm-config> (renamed from
`basalt-config`; GitHub redirects the old URL).

Only small configuration and launcher files are tracked here. Engines,
toolchains, model weights, logs, API keys, and generated state are not.

## Contents

| Path | Purpose |
|---|---|
| `serve-muse-glimmer.bat` | llama.cpp launcher for Muse Glimmer 1.5 30B Uncensored |
| `BASALT-SETUP.md` | Basalt-Ada stack notes and current configuration |
| `build-basalt.ps1` | Build Basalt-Ada (`Basalt-Ada/` checkout + `tools/` toolchain) |
| `serve-basalt.ps1`, `stop-basalt.ps1` | Start / gracefully stop the Basalt-Ada server |
| `models/basalt_config-*.json` | Basalt-Ada runtime configuration(s) |
| `.gitignore` | Excludes engines, toolchain, model packs, logs, and generated state |

**Port 8080 is shared.** The Muse Glimmer llama.cpp server and the Basalt-Ada
stack both listen on port 8080 and use the model alias `local`. Run only one
at a time.

## Muse Glimmer 1.5 30B — llama.cpp

`serve-muse-glimmer.bat` launches `llama-server.exe` from the CUDA 13.5 build
at `C:\Users\user\llama.cpp\b13709-cuda13.5` (build `b13709`).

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

### Muse CLI helper (machine-local, not tracked)

`%USERPROFILE%\.local\bin` contains helper scripts that wrap the launcher for
local and SSH use:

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
- `muse logs [N]` tails the log; over SSH use `ssh -t` so Ctrl+C stops only
  the tail.
- The helper scripts assume this repo is checked out at `C:\AI` and the server
  script is `C:\AI\serve-muse-glimmer.bat`.
- PowerShell tab completion loads from the user's PowerShell profile. See
  `muse help completion` for PowerShell and Git Bash setup. Over SSH, this
  host's OpenSSH server starts `cmd.exe` by default, which has no programmable
  tab completion; run `powershell` first (or configure PowerShell as the
  OpenSSH `DefaultShell`).

## Basalt-Ada — alternative stack

`Basalt-Ada/` (engine checkout) and `tools/` (VS2022/CMake/Ninja toolchain)
are not tracked. Model packs (`.basalt`) live under `models/` and are not
tracked. See [BASALT-SETUP.md](BASALT-SETUP.md) for the current pack,
configuration, API-key location, and detailed operations.

Typical workflow:

1. Make sure the engine checkout and model pack described in
   `BASALT-SETUP.md` are present.
2. Build: `.\build-basalt.ps1` (needs CUDA 13.5).
3. Start: `.\serve-basalt.ps1`.
4. Stop: `.\stop-basalt.ps1` (graceful `/v1/unload`, then process tree).

Basalt uses the API key file referenced in `BASALT-SETUP.md`; keep that file
and its contents out of git. Stop the Muse Glimmer server before starting
Basalt, since both use port 8080.

## Not tracked

- `Basalt-Ada/` engine checkout and `tools/` build toolchain
- model weights, Hugging Face cache, and `.basalt` packs
- generated Basalt profiles/counters (`*.prof`, `*.totals.json`), logs,
  backups, and `build-result.txt`
- API keys and machine-local helper scripts

Tailnet addresses in configs are identifiers, not credentials; keep real
secrets out of commits.
