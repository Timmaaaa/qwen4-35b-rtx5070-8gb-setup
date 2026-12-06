# Qwen4-35B-A3B (`UD-Q4_K_M`) on RTX 5070 Laptop (8 GB VRAM) + 32 GB DDR5

A tuned `llama.cpp` inference stack, empirical benchmark suite, and agentic CLI configuration for running **Qwen4-35B-A3B** (35B total / 3B active MoE) at **50–54.6 tokens/sec** with up to **128K context** on an **8 GB VRAM laptop**.

Built and validated on an **AORUS ELITE 16 (`AE6H/BWH`) — Intel Core Ultra 9 275HX + NVIDIA GeForce RTX 5070 Laptop (8 GB GDDR7) + 32 GB DDR5-5600** running Windows 11.

---

## Hardware & System Profile

| Component | Specification | Role in Inference Pipeline |
| :--- | :--- | :--- |
| **CPU** | Intel Core Ultra 9 275HX (24C/24T: 8 P-Cores + 16 E-Cores) | Executes offloaded MoE layers in DDR5 + parallel MTP verification (`-t 16 -tb 20 --poll 0`) |
| **GPU** | NVIDIA GeForce RTX 5070 Laptop (8,192 MiB GDDR7, Blackwell `sm_120`) | Holds KV-cache, Sparse Attention, active GPU layers & Flash Attention kernels |
| **RAM** | 32 GB DDR5-5600 | Holds 34–38 offloaded MoE layers (~21–23 GB) + active Engram memory pages |
| **Storage** | PCIe Gen4 NVMe SSD | Serves the ~11.5 GB Engram table via OS page-cache (`--load-mode mmap --lazy-mode on`) |

---

## Key Architectural Findings

1. **The Windows 11 `7,770 MiB` WDDM VRAM Cliff:**
   Windows 11's Desktop Window Manager (DWM) reserves ~350–430 MiB of the 8,192 MiB GDDR7 pool. If `llama-server.exe` allocates more than **~7,770 MiB**, the NVIDIA WDDM driver silently pages allocations over PCIe into Shared System Memory, crashing generation speed from **~53 t/s down to 4–18 t/s**.
2. **Why 64K–128K Context Fits in 8 GB VRAM:**
   `Qwen4-35B-A3B` uses a **3:1 hybrid layout** across 40 layers: **30 linear Gated-DeltaNet layers** (constant state memory independent of sequence length) and **10 Sparse Attention layers** (GQA: 16 Q / 2 KV heads, head dim 256). Combined with Flash Attention (`-fa on`) and quantized KV cache (`-ctk q8_0 -ctv q4_0`), doubling context from **32K to 64K costs only ~270 MiB of VRAM**.
3. **Preventing 32 GB RAM Swapping via Lazy Engram Mapping:**
   Loading all MoE weights (~23.7 GB) plus the per-layer token embedding / Engram table (~11.5 GB) simultaneously exceeds 32 GB physical RAM (35.2 GB total) and causes severe Windows pagefile thrashing (`14.34 t/s`). Pinning `per_layer_token_embd=CPU` with `--load-mode mmap --lazy-mode on` streams Engram lookups directly from the NVMe page cache with zero RAM swap.
4. **Multi-Token Prediction (`draft-mtp`):**
   Using the model's native MTP heads (`--spec-type draft-mtp --spec-draft-n-max 2`) yields ~50–54.6 t/s with zero external draft model overhead.

---

## Validated Benchmark Results

All benchmarks measured with `llama.cpp` CUDA (`sm_120`), `-fa on`, `--spec-type draft-mtp --spec-draft-n-max 2`, `-t 16 -tb 20 --poll 0`, `-ot per_layer_token_embd=CPU --load-mode mmap --lazy-mode on`:

| Profile / Flags | Context | Generation (TG) | Prompt Eval (PP) | Peak VRAM | Notes |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `-ncmoe 34 -ctk q8_0 -ctv q8_0 -ub 512` | **8,192** | **54.63 t/s** (±1.9) | 45.62 t/s | `7,762 MiB` | Peak 8K throughput right below WDDM cliff (`50.85 t/s` w/ thinking) |
| `-ncmoe 36 -ctk q8_0 -ctv q4_0 -ub 256` | **32,768** | **53.27 t/s** | **114.90 t/s** | `6,944 MiB` | Best 32K efficiency with ~1.25 GB VRAM safety margin |
| `-ncmoe 36 -ctk q8_0 -ctv q8_0 -ub 256` | **32,768** | **52.57 t/s** | 113.56 t/s | `7,024 MiB` | Full `q8_0` KV precision at 32K |
| `-ncmoe 38 -ctk q8_0 -ctv q8_0 -ub 512` | **32,768** | **50.48 t/s** | **144.02 t/s** | `6,000 MiB` | Ultra-safe headroom (>2.1 GB free VRAM) |
| **`Max64K` (Default Profile)** | **65,536** | **~52.5 t/s** | ~112 t/s | `~7,220 MiB` | Daily driver for long-context coding & agent workflows |
| **`Max128K` Profile** | **131,072** | **~50.5 t/s** | ~108 t/s | `~7,390 MiB` | Maximum context window; requires strict iGPU browser isolation |
| **`Headroom64K` Profile** | **65,536** | **~49.5 t/s** | ~138 t/s | `~6,250 MiB` | Leaves ~1.9 GB VRAM free for parallel GPU-accelerated apps |

See [`docs/BENCHMARKS.md`](docs/BENCHMARKS.md) for failure modes (`--lazy-mode off`, `--moe-cache-mib`, WDDM paging) and tuning details.

---

## Repository Structure

    ├── README.md
    ├── LICENSE
    ├── .gitignore
    ├── scripts/
    │   ├── start_qwen4.ps1          # Multi-profile llama-server launcher (Max64K, Max128K, Headroom64K)
    │   ├── start_qwen_cli.ps1       # Launches @qwen-code/qwen-code against http://127.0.0.1:8080/v1
    │   └── set_browsers_igpu.ps1    # Pins Chrome/Edge/Brave/Firefox to Intel iGPU to save 300–700 MiB VRAM
    ├── config/
    │   └── .qwen/
    │       └── settings.json        # Qwen Code CLI model definitions (qwen4-fast & qwen4-think)
    └── docs/
        ├── BENCHMARKS.md            # Full benchmark matrix & negative test results
        └── ARCHITECTURE_NOTES.md    # Hybrid DeltaNet/GQA math, Engram mmap & Jinja API quirks

---

## Quickstart & Shortcuts

### 1. Isolate Browsers to the Intel iGPU (Saves 300–700 MiB VRAM)
Hardware-accelerated browser tabs (video decode, WebGL, compositing) silently consume 300–700 MiB of dedicated NVIDIA VRAM and push `Max64K`/`Max128K` over the 7,770 MiB cliff. Run the included shortcut script once to force browsers onto the integrated GPU:

    .\scripts\set_browsers_igpu.ps1

### 2. Start the Local Inference Server
Adjust the default paths in `scripts/start_qwen4.ps1` (or pass them as parameters) and launch your desired profile:

    # Default 64K context (~52.5 t/s | ~7.22 GB VRAM)
    .\scripts\start_qwen4.ps1

    # 128K ultra-context (~50.5 t/s | ~7.39 GB VRAM)
    .\scripts\start_qwen4.ps1 -Profile Max128K

    # Low-VRAM mode when running heavy GPU apps alongside (~49.5 t/s | ~6.25 GB VRAM)
    .\scripts\start_qwen4.ps1 -Profile Headroom64K

### 3. Connect Qwen Code CLI (`@qwen-code/qwen-code`)
Copy `config/.qwen/settings.json` into your project or `~/.qwen/settings.json` and run:

    .\scripts\start_qwen_cli.ps1

Switch dynamically inside the CLI via `/model`:
* **`qwen4-fast`** (`enable_thinking: false`): ~52.5 t/s for fast code generation, edits, and boilerplate.
* **`qwen4-think`** (`enable_thinking: true`): Deep chain-of-thought reasoning for debugging and architecture.

> **API Gotcha (`llama-server` Jinja Template):** Toggle thinking via `chat_template_kwargs: { "enable_thinking": true | false }` or `/think` & `/no_think` prompt tags. Passing OpenAI's `reasoning_effort` parameter triggers `HTTP 500 (Internal Server Error)` in the Qwen4 Jinja template.