# Architecture & Runtime Notes

## 1. Hybrid 3:1 Layer Topology (`Qwen4-35B-A3B`)
Unlike pure Transformer models where KV-cache VRAM scales linearly across every layer, `Qwen4-35B-A3B` distributes its 40 layers in a 3:1 ratio:
* **30 Gated-DeltaNet Layers (75%):** Linear recurrent state layers with a fixed memory footprint regardless of context length (`8K` vs `128K`).
* **10 Sparse Attention Layers (25%):** Grouped-Query Attention (`16` query heads, `2` KV heads, head dimension `256`).

Because only 10 layers allocate sequence-length-dependent KV buffers—and Flash Attention allows `q8_0` keys / `q4_0` values—doubling context from `32,768` to `65,536` adds only **~270 MiB** of VRAM.

## 2. NVMe Page-Cache Streaming for Engram Embeddings
By combining:

    -ot per_layer_token_embd=CPU --load-mode mmap --lazy-mode on

`llama-server` maps the ~11.5 GB per-layer token embedding / Engram table directly from the Gen4 NVMe SSD via Windows virtual memory (`mmap`) and faults in only the active token rows on demand. This keeps total RAM commitment around ~22–24 GB on a 32 GB system.

## 3. CPU Thread Affinity on Hybrid Core Ultra 9 275HX
* `-t 16`: Generation thread count matched to P-core + high-throughput E-core sweet spot without oversubscribing OS/GPU driver threads.
* `-tb 20`: Higher batch/prompt-processing thread count to accelerate prefill (`114–144 t/s`) and draft-MTP verification.
* `--poll 0`: Avoids busy-wait spinlocks so the NVIDIA CUDA driver and Windows scheduler stay responsive.

## 4. `llama-server` Chat Template & Thinking Control
The Qwen4 Jinja template shipped with current `llama.cpp` builds expects boolean `enable_thinking` inside `chat_template_kwargs`:

    {
      "chat_template_kwargs": {
        "enable_thinking": false
      }
    }

Do **not** send `"reasoning_effort": "low"|"medium"|"high"` in OpenAI-compatible payloads—the Jinja parser throws `HTTP 500 Internal Server Error` when encountering `reasoning_effort`.