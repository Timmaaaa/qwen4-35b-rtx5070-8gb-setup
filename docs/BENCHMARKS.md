# Empirical Benchmark Matrix & Tuning Notes

## Test Environment
* **Machine:** AORUS ELITE 16 (`AE6H/BWH`)
* **CPU:** Intel Core Ultra 9 275HX (8 Lion-Cove P-Cores `0–7` + 16 Skymont E-Cores `8–23`)
* **GPU:** NVIDIA GeForce RTX 5070 Laptop GPU — 8,192 MiB GDDR7 (`sm_120`, Blackwell)
* **RAM:** 32 GB DDR5-5600
* **OS:** Windows 11 (WDDM 3.2; baseline desktop VRAM usage ~350–430 MiB with browsers pinned to Intel iGPU)
* **Model:** `Qwen4-35B-A3B-UD-Q4_K_M` (2-part split GGUF + ~11.5 GB Engram embedding table)

---

## Positive Benchmark Configurations

| ID | Offload (`-ncmoe`) | KV Cache (`-ctk` / `-ctv`) | Micro-Batch (`-ub`) | Context (`-c`) | Gen Speed | Prompt Speed | Peak VRAM | Verdict |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **B1** | `34` | `q8_0` / `q8_0` | `512` | `8,192` | **54.63 t/s** (±1.9) | 45.62 t/s | `7,762 MiB` | Absolute 8K hardware ceiling (`50.85 t/s` in thinking mode) |
| **B2** | `36` | `q8_0` / `q4_0` | `256` | `32,768` | **53.27 t/s** | **114.90 t/s** | `6,944 MiB` | Best 32K speed-to-VRAM ratio (1.25 GB headroom) |
| **B3** | `36` | `q8_0` / `q8_0` | `256` | `32,768` | **52.57 t/s** | 113.56 t/s | `7,024 MiB` | Full `q8_0` KV precision at 32K |
| **B4** | `38` | `q8_0` / `q8_0` | `512` | `32,768` | **50.48 t/s** | **144.02 t/s** | `6,000 MiB` | Best prompt processing + >2.1 GB free VRAM |
| **B5** | `36` | `q8_0` / `q4_0` | `256` | `65,536` | **~52.5 t/s** | ~112 t/s | `~7,220 MiB` | Production `Max64K` default |
| **B6** | `37` | `q8_0` / `q4_0` | `256` | `131,072` | **~50.5 t/s** | ~108 t/s | `~7,390 MiB` | Production `Max128K` long-context mode |
| **B7** | `38` | `q8_0` / `q4_0` | `512` | `65,536` | **~49.5 t/s** | ~138 t/s | `~6,250 MiB` | Production `Headroom64K` parallel-app mode |

---

## Negative Results & Anti-Patterns (What to Avoid)

| Anti-Pattern | Observed Speed | Root Cause |
| :--- | :---: | :--- |
| Exceeding `~7,770 MiB` VRAM (`-ncmoe <= 33` or unpinned browsers) | **4 – 18 t/s** | Windows 11 WDDM driver silently spills VRAM allocations across PCIe into Shared System Memory. |
| `--lazy-mode off` (eagerly loading Engram into RAM) | **14.34 t/s** | `23.7 GB` MoE weights + `11.5 GB` Engram table = `35.2 GB > 32 GB` physical RAM, triggering Windows pagefile swap. |
| `--moe-cache-mib` enabled on 8 GB GPU | **21.93 t/s** | Exhausts the 7,770 MiB WDDM budget and induces PCIe paging thrashing. |
| `-fa off` (disabling Flash Attention) | Severe slowdown / OOM | Disables quantized KV caches (`q8_0`/`q4_0`) and causes quadratic prefill memory spikes. |