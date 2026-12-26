# llm-config — local LLM serving setup (Zephyr)

Machine-local settings and launchers for local LLM serving on **Zephyr**:
Windows 11 Pro, Ryzen 7 9800X3D, 32 GB RAM, RTX 4070 Ti SUPER 16 GB
(Ada / sm_89).

Repository: <https://github.com/extrange/llm-config> (renamed from
`basalt-config`; GitHub redirects the old URL).

Only small configuration and launcher files are tracked here. Engines,
toolchains, model weights, logs, API keys, and generated state are not.

## Backends

| Folder | Backend | Entry point | Details |
|---|---|---|---|
| `llama-cpp/` | Muse Glimmer 1.5 30B Uncensored on llama.cpp (CUDA 13.5, router preset) | `llama-cpp/serve-muse-glimmer.bat` | [llama-cpp/README.md](llama-cpp/README.md) |
| `basalt/` | Qwen4-35B-A3B UD-IQ4_XS on Basalt-Ada | `basalt/serve-basalt.ps1` | [basalt/README.md](basalt/README.md) |

The Muse Glimmer `muse` helper CLI lives only on this machine in
`%USERPROFILE%\.local\bin` and is not tracked in this repo.

**Port 8080 is shared.** Both backends listen on port 8080 and use the model
alias `local` — run only one at a time.

## Layout

```text
C:\AI\
├── README.md
├── .gitignore
├── llama-cpp\
│   ├── README.md
│   ├── muse-glimmer.ini
│   └── serve-muse-glimmer.bat
└── basalt\
    ├── README.md
    ├── build-basalt.ps1
    ├── serve-basalt.ps1
    ├── stop-basalt.ps1
    └── models\
        └── basalt_config-iq4xs-bf16ple-nvfp4-512k-t10.json
```

Ignored runtime pieces at the repo root:

- `Basalt-Ada\` — Basalt-Ada engine checkout (not tracked)
- `tools\` — VS2022/CMake/Ninja build toolchain (not tracked)

Basalt runtime data (model packs, profiles, counters, logs) lives under
`basalt\` and `basalt\models\`; packs and generated files are ignored.

## Not tracked

- `Basalt-Ada/` engine checkout and `tools/` build toolchain
- model weights, Hugging Face cache, and `.basalt` packs
- generated Basalt state (`*.prof`, `*.totals.json`), logs, backups, and
  `build-result.txt`
- API keys and machine-local helper scripts

Tailnet addresses in configs are identifiers, not credentials; keep real
secrets out of commits.
