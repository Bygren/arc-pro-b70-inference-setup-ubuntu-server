# Intel Arc Pro B70 LLM Inference Server — Ubuntu Server Edition

> **Ubuntu Server 24.04 LTS / 26.04 LTS** install.
>
> **Note:** Maintained by [Bygren](https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server), based on [Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server). Adds Ubuntu 26.04 LTS compatibility, driver resilience, and script bugfixes.
>
> **AI Engineering & Pair Programming:** Co-developed, debugged, and optimized in continuous collaboration with **Google DeepMind Antigravity** (Advanced Agentic AI Coding Assistant).
>
> **Built-in Intel oneAPI & Upstream SYCL Engine (`b13274`+):**
> This edition integrates **Intel oneAPI Base Toolkit** (`icx`/`icpx`, DPC++, oneMKL, oneDNN) and automatically compiles upstream **llama.cpp (`b13274`, commit `221f47fe6`) with native SYCL and Vulkan backends**, natively including Battlemage Xe2 optimizations (MoE MMVQ, Gated DeltaNet ESIMD kernels, Qwen4 PLE/Engram offloading, and MTP speculative decoding) out of the box without needing manual secondary patch steps. *(Legacy April 2026 patches remain archived in `patches/`).*
>
> 📖 **Comprehensive Step-by-Step Installation Guide:**
> See [INSTALL.md](INSTALL.md) for full walkthrough including hardware reference (Ryzen 9900X / X870E Hero / Arc Pro B70), BIOS settings, automated setup, and VS Code configuration. *(Svensk manual finns i [INSTALL_SV.md](INSTALL_SV.md))*

Automated setup script for running LLM coding assistance, vision, and inference on Intel Arc Pro B70 GPU with llama.cpp SYCL — optimized for VS Code (Roo Code & Continue: Agent on port 8000, Autocomplete on port 8001) and Open WebUI.

## Repository Overview

| Component | Status | Details |
|---|---|---|
| **Installation Guide** | [INSTALL.md](INSTALL.md) / [Svenska](INSTALL_SV.md) | Step-by-step guide for BIOS, Ubuntu 26.04/24.04, model provisioning & VS Code clients |
| **OS Support** | Ubuntu Server 24.04 LTS & 26.04 LTS | Dynamic repository handling, kernel 6.17+ verification, automated Mesa detection |
| **Intel oneAPI** | Built-in | Installs `intel-oneapi-compiler-dpcpp-cpp`, `intel-oneapi-mkl-devel`, `intel-oneapi-dnnl-devel` |
| **llama.cpp Engine** | Built-in (SYCL + Vulkan) | Pinned upstream `b13274` (`221f47fe6`) with native Battlemage Xe2, GDN, and Qwen4 PLE/MTP support |
| **Start Scripts & Systemd** | Included | Pre-configured `start_*.sh` and `llamacpp@.service` with optimal SYCL env vars & MTP decoding |

## Hardware Specification

| Component | Spec |
|-----------|------|
| **GPU** | 1x Intel Arc Pro B70 (32GB VRAM, Battlemage Xe2, PCIe 5.0/4.0 x16) |
| **CPU** | AMD Ryzen 9 9900X (12c/24t, 4.4 GHz base / 5.6 GHz boost, 76MB cache) |
| **Motherboard** | ASUS ROG Crosshair X870E Hero (PCIe 5.0) |
| **RAM** | 64GB DDR5-6000MHz (Kingston Fury, dual-channel) |
| **Boot & Storage** | 1TB WD Black SN7100 NVMe PCIe 4.0 |
| **PSU** | Phanteks 1000W Platinum |
| **Cooler** | be quiet! Pure Rock Pro 3 Black |
| **Case** | Fractal Design North XL Svart |
| **OS** | Ubuntu Server 26.04 LTS (or 24.04 LTS), kernel 6.17+ |

> **Single-GPU Capacity:** A single Intel Arc Pro B70 card with 32GB VRAM hosts both the **Qwen4-35B-A3B Agent** (`UD-Q4_K_XL` + `mmproj-BF16` + 64K context + MTP) and **Qwen2.5-Coder 1.5B Autocomplete** (~1.8 GB) simultaneously on `SYCL0` with **>3.0 GB free VRAM headroom** — while Qwen4's 20.3 GB `Q8_0` engram table streams on demand from 64GB DDR5 system RAM / NVMe via `--lazy-mode on`. Multi-GPU systems are also supported out-of-the-box (autocomplete automatically offloads to Card 1 / `SYCL1`).

### BIOS Settings (Required)
- Above 4G Decoding: **ENABLED**
- Resizable BAR (ReBAR): **ENABLED**
- CSM (Compatibility Support Module): **DISABLED** (pure UEFI only)
- Primary Display: **PEG / PCIe Slot** (prioritize Arc Pro B70 over Ryzen 9900X integrated graphics)
- PCIe Link Speed: **Gen 4 / Gen 5**

## Model Layout (Roo Code, Continue & Open WebUI)

Two dedicated llama.cpp SYCL servers tailored for developer workflows in VS Code (Roo Code / Continue) and Open WebUI:

| Port | Role | Model | Quant | Device | Memory Footprint | Context | Purpose |
|------|------|-------|-------|--------|------------------|---------|---------|
| **8000** | **Agent / Vision** | Qwen4-35B-A3B | UD-Q4_K_XL + Q8_0 Engram + BF16 mmproj | `SYCL0` (Card 0) | ~24 GB VRAM (+ ~20.3 GB RAM/NVMe) | 65536 | Chat, vision, live thinking reasoning, multi-file agent edits |
| **8001** | **Autocomplete** | Qwen2.5-Coder 1.5B | Q8_0 | `SYCL0`* (Card 0) | ~1.8 GB VRAM | 4096 | Low-latency FIM (Fill-in-the-Middle) tab-completion |

> *\*On single-GPU systems (standard setup), both models run concurrently on `SYCL0` with >3.0 GB free VRAM headroom at 64K context. If a second Arc card is detected, the startup script automatically offloads autocomplete to `SYCL1` (Card 1) so typing never contends with agent code generation.*

## Performance

Empirical benchmarks measured on reference hardware (AMD Ryzen 9 9900X + Intel Arc Pro B70 32GB, Ubuntu Server 26.04 LTS, `llama.cpp b13274` oneAPI SYCL backend with MTP speculative decoding):

| Model | Port | Generation Speed | Prompt Processing | Generation Latency | Role |
|---|---|---|---|---|---|
| **Qwen4-35B-A3B** (UD-Q4_K_XL + MTP) | 8000 | **89–125 tok/s** | **621–843 tok/s** | ~8.0–11.3 ms/tok | Agent tool-calls, vision, thinking & coding |
| **Qwen2.5-Coder 1.5B** (Q8_0) | 8001 | **~203–218 tok/s** | **>2,200 tok/s** | ~4.6–4.9 ms/tok | Real-time tab autocomplete while typing |

### Verified Live Endpoint Timings

Both models running concurrently in the card's 32GB VRAM (`31,023 MiB` usable, `3,092–3,426 MiB` free after 1080p vision + 64K context):

* **Agent (`Qwen4-35B-A3B`, port 8000):**
  * **Tool Call (`write_to_file`, MTP acceptance 82.7%):** `107.66 tok/s` generation (`261` tokens in `2,415 ms`, `9.29 ms/tok`)
  * **Large Prompt (`2,605` JS tokens):** `843.41 tok/s` prefill (`3,089 ms`), `88.78 tok/s` generation
  * **1080p Vision (`1920×1080` PNG, `2,084` tokens):** `621.50 tok/s` prefill (`3,353 ms`), `99.38 tok/s` generation
* **Tab Autocomplete (`Qwen2.5-Coder 1.5B`, port 8001):**
  * **FIM Completion (concurrent with 8000):** `2,251.91 tok/s` prompt eval (`15` tokens in `6.66 ms`), `218.40 tok/s` generation (`4.58 ms/tok`)

> **Memory efficiency:** The active Qwen4 backbone (`UD-Q4_K_XL`), `mmproj-BF16`, 64K KV cache, and `Qwen2.5-Coder 1.5B` stay 100% resident in the GPU's 32GB VRAM, while Qwen4's 20.3 GB `Q8_0` n-gram engram table streams on demand from 64GB DDR5-6000 RAM / NVMe via `--lazy-mode on -ot per_layer_token_embd=CPU` with zero GPU VRAM pressure.

## Quick Start

There are two ways to bring up a fresh machine:

### Option A — Bootable USB (recommended for clean hardware)

Builds an Ubuntu Server (24.04 or 26.04 LTS) autoinstall USB that lays down the OS and runs
the full stack setup automatically on first boot. No manual steps after disk
selection.

```bash
# On any Linux box or WSL — install build deps once
sudo apt-get install -y xorriso p7zip-full wget

# Clone and build the ISO (downloads Ubuntu ISO ~3 GB on first run)
git clone git@github.com:Bygren/arc-pro-b70-inference-setup-ubuntu-server.git
cd arc-pro-b70-inference-setup-ubuntu-server
bash build_iso.sh          # Default: Ubuntu 24.04.2
# or for Ubuntu 26.04 LTS:
# bash build_iso.sh 26.04

# Output: arc-pro-b70-autoinstall.iso (~3 GB)
# Write to USB with Rufus (DD mode), Balena Etcher, or:
sudo dd if=arc-pro-b70-autoinstall.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

**On the target machine:**
1. Boot from USB and select **"Install Intel Arc Pro B70 Inference Server (autoinstall)"** (default, 10s timeout)
2. Installer runs unattended but **pauses on storage** so you confirm the target disk (protection against wiping the wrong machine)
3. Reboots into Ubuntu — login as `user` / `changeme`
4. `prob70-firstboot.service` automatically runs `odin-b70-setup.sh`
5. Watch progress: `sudo journalctl -fu prob70-firstboot`

The first-boot service is idempotent — it touches `/var/lib/prob70/installed` on success and won't re-run on subsequent boots. Total time from USB boot to working inference endpoints: ~30-60 minutes (llama.cpp SYCL build is faster than the old vLLM source build).

### Option B — Manual install on existing Ubuntu (24.04 / 26.04)

```bash
# Clone the repository
git clone https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server.git
cd arc-pro-b70-inference-setup-ubuntu-server
chmod +x odin-b70-setup.sh

# Run setup (takes 20-30 minutes — sets up drivers, oneAPI, compiles llama.cpp SYCL, downloads models)
sudo ./odin-b70-setup.sh

# Reboot (recommended for new kernel and firmware to take effect)
sudo reboot

# Verify services (auto-started on boot)
sudo systemctl status llama-agent         # Port 8000
sudo systemctl status llama-autocomplete  # Port 8001

# Test Agent endpoint
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"Write a python quicksort"}],"max_tokens":150}'

# Test Autocomplete endpoint
curl http://localhost:8001/v1/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen2.5-coder-1.5b","prompt":"def fibonacci(n):\n","max_tokens":50}'
```

## VS Code Continue Configuration

In VS Code with the [Continue](https://continue.dev) extension, configure your client using either `~/.continue/config.yaml` (recommended) or `~/.continue/config.json`:

### YAML format (`~/.continue/config.yaml` — Recommended)

```yaml
name: Intel B70 Coding Server
version: 0.0.1
schema: v1

models:
  # Agent: Chat, Edit, Code actions (Port 8000)
  - name: Qwen4 35B-A3B (Agent)
    provider: openai
    model: qwen4-35b-a3b
    apiBase: http://<SERVER_IP>:8000/v1
    roles:
      - chat
      - edit
      - apply

  # Autocomplete: Fast FIM tab completions (Port 8001)
  - name: Qwen2.5-Coder 1.5B (Autocomplete)
    provider: openai
    model: qwen2.5-coder-1.5b
    apiBase: http://<SERVER_IP>:8001/v1
    roles:
      - autocomplete
```

### JSON format (`~/.continue/config.json`)

```json
{
  "models": [
    {
      "title": "Qwen4-35B-A3B (Agent)",
      "provider": "openai",
      "model": "qwen4-35b-a3b",
      "apiBase": "http://<SERVER_IP>:8000/v1",
      "contextLength": 65536
    }
  ],
  "tabAutocompleteModel": {
    "title": "Qwen2.5-Coder 1.5B (Autocomplete)",
    "provider": "openai",
    "model": "qwen2.5-coder-1.5b",
    "apiBase": "http://<SERVER_IP>:8001/v1"
  }
}
```

## What the Script Installs

1. **Kernel 6.17+** — Required for the `xe` driver to recognize Battlemage GPUs
2. **Intel compute-runtime & IGC** — Stable Intel GPU runtime stack
3. **Intel oneAPI Base Toolkit** — DPC++ (`icx`/`icpx`), oneMKL, oneDNN, Level Zero
4. **llama.cpp (`b13274` SYCL backend)** — Native SYCL with Battlemage Xe2, Gated DeltaNet ESIMD, PLE/Engram, and MTP support
5. **Qwen4-35B-A3B (`UD-Q4_K_XL` + `Q8_0` Engram + `mmproj-BF16`)** — Multimodal coding & reasoning model for Agent, Chat, Vision, and edits (~24 GB VRAM + ~20.3 GB RAM/NVMe engram)
6. **Qwen2.5-Coder 1.5B (Q8_0)** — Ultra low-latency model for instant tab autocomplete (~1.8 GB VRAM)
7. **Systemd services** — `llama-agent.service` and `llama-autocomplete.service` auto-started on boot
8. **xpu-smi & GPU Thermal Watchdog** — Continuous temperature and health monitoring

## Architecture

```
  ┌──────────────────────────────────────────────────────────┐
  │               Ubuntu 26.04 / 24.04 Server                │
  │            (AMD Ryzen 9 9900X + 64GB DDR5)               │
  │                                                          │
  │  Port 8000 (Agent/Vision/Chat)   Port 8001 (Autocomplete)│
  │  llama-server (SYCL, 64K + MTP)  llama-server (SYCL, 4K) │
  │  Qwen4-35B-A3B (UD-Q4_K_XL)      Qwen2.5-Coder 1.5B (Q8) │
  │  ~24 GB VRAM (+20.3 GB RAM PLE)  ~1.8 GB VRAM            │
  │  ┌─────────────────────────────────────────────────────┐ │
  │  │         Intel Arc Pro B70 GPU (Device: SYCL0)       │ │
  │  │         32GB VRAM — PCIe 5.0 / 4.0 x16              │ │
  │  │         (>3.0 GB free headroom @ 64K + 1080p Vision)│ │
  │  └─────────────────────────────────────────────────────┘ │
  │  *(Multi-GPU setups: Autocomplete offloads to SYCL1)     │
  └──────────────────────────────────────────────────────────┘
                           │
               Ports 8000 (Agent) & 8001 (Autocomplete)
                           │
          ┌────────────────────────────────┐
          │  VS Code (Roo Code / Continue) │
          │  & Open WebUI (Port 80)        │
          └────────────────────────────────┘
```

Both endpoints expose standard OpenAI-compatible `/v1/chat/completions` and `/v1/completions` endpoints.

## Key Technical Details

### Why llama.cpp SYCL Instead of vLLM?

vLLM XPU requires `--enforce-eager` (no CUDA graphs on Intel XPU) and a `--privileged` Docker container for oneCCL inter-GPU communication. At 4x TP=4, vLLM was bottlenecked by the host-side scheduler and oneCCL USM traffic through system RAM — the reason the 16GB swap benchmark produced only 5.7 tok/s single.

llama.cpp SYCL sidesteps all of this:
- No Docker, no container overhead, runs directly on the host
- No inter-GPU communication bottlenecks — each process manages its device context directly
- No Python scheduler — C++ server with minimal latency
- Each `llama-server` process pins to `--device SYCL0` (or `SYCL1` in multi-GPU configurations)

For code assistance and vision chat, Qwen4-35B-A3B (`UD-Q4_K_XL` + `mmproj-BF16`) and Qwen2.5-Coder 1.5B fit comfortably on a single 32GB Arc Pro B70 card with 64K context while keeping the `Q8_0` engram table in system RAM/NVMe.

### Critical llama.cpp SYCL Flags

| Flag | Value | Why |
|------|-------|-----|
| `--device` | `SYCL0` | Pins server to the B70 GPU (or `SYCL1` for autocomplete on multi-GPU) |
| `-ngl 999` | — | Offload main transformer & MoE weights to GPU VRAM |
| `--ple` / `--lazy-mode on` / `--load-mode mmap` | `engram-Q8_0` | Streams Qwen4's 20.3 GB n-gram table on demand from RAM/NVMe |
| `-ot` | `per_layer_token_embd=CPU` | Keeps Qwen4's engram table out of GPU VRAM |
| `--mmproj` | `mmproj-BF16.gguf` | Enables multimodal vision input (images/screenshots) |
| `-c` | `65536` (Agent) / `4096` (Autocomplete) | 64K context for agent/chat, 4K for autocomplete |
| `--parallel` | `1` (Agent) / `4` (Autocomplete) | Dedicated 64K slot for Agent; concurrent bursts for autocomplete |
| `--batch-size` / `--ubatch-size` | `2048` / `512` | KV cache fill and prompt micro-batch sizing for B70 |
| `-fa on` | — | Enables Flash Attention on Agent (saves ~3 GB VRAM for 64K + vision) |
| `--spec-type draft-mtp --spec-draft-n-max 2` | — | Uses Qwen4's built-in MTP layer for ~89–125 tok/s decoding |
| `-t` | `4` (Agent) / `1` (Autocomplete) | 4 CPU threads for host engram lookups & MTP orchestration |
| `--no-warmup` | — | Skip warmup inference on start (instant ~4–6s server readiness) |
| `--reasoning auto` | — | Streams live thinking tokens (`reasoning_content`) in Roo Code & Open WebUI |

### Critical Environment Variables

| Variable | Value | Why |
|----------|-------|-----|
| `UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS` | `1` | Required: Allows SYCL USM allocations up to the full 32GB VRAM |
| `ZES_ENABLE_SYSMAN` | `1` | Required for xpu-smi / sysman power, frequency, and temperature monitoring |
| `GGML_SYCL_DISABLE_OPT` | `1` | Legacy MoE safety var kept in `start_autocomplete.sh`; unused in upstream `b13274` |

### Concurrent Multi-User Scaling (`--parallel`)

A single Intel Arc Pro B70 server easily supports **5–15+ concurrent developers or students** in classrooms and engineering teams.

#### Why llama.cpp Easily Serves Multiple Users
In real-world coding environments, developer activity is bursty rather than continuous:
1. **Bursty vs Continuous Load:** Developers spend 90% of their time reading, thinking, and typing code. Chat/Agent requests occur only a few times per hour per user, lasting just 1–3 seconds thanks to the GPU's **~89–125 tok/s** generation speed.
2. **Built-in Micro-Queuing:** If multiple users submit prompts at the same time when `--parallel` is set, `llama-server` queues excess requests in an internal FIFO queue and serves them immediately once a slot finishes.
3. **Tab Autocomplete Separation:** Fast inline code completions run on their own isolated server (port 8001) with `--parallel 4`, ensuring that micro-typing completions never contend with heavier agent requests.

#### Concurrency & VRAM Budgeting

The B70 card provides **32GB of high-speed VRAM** (`31,023 MiB` usable):
* **GPU VRAM Footprint (with `mmproj-BF16` + MTP):**
  * `Qwen4-35B-A3B (UD-Q4_K_XL)` + `mmproj-BF16` + 64K KV cache: ~25.5 GB
  * `Qwen2.5-Coder 1.5B (Q8_0)`: ~1.8 GB
  * **Free VRAM Headroom:** **~3.1–3.4 GB free** (with `20.3 GB` `Q8_0` engram in system RAM)

#### Scaling Profiles:

| Workload / Users | Agent `--parallel` | Agent Context (`-c`) | Autocomplete `--parallel` | Effective Class/Team Size |
|---|---|---|---|---|
| **Single Dev / Dedicated (Default)** | `1` | `65536` (64K / slot) | `4` | **1–3 heavy agent users** |
| **Small Team / Classroom** | `2` | `32768` (16K / slot) | `4` | **5–10 active students/devs** |
| **High Concurrency** | `4` | `32768` (8K / slot, omit `--mmproj`) | `6` | **10–20 active students/devs** |

> *Note: For student coding assignments and typical developer tasks, 8K–16K tokens of context per slot is more than sufficient, allowing you to comfortably raise `--parallel` to 2 or 4 slots.*

#### How to Scale Up `--parallel`

To scale up concurrency, adjust the startup scripts on the server:

1. **Edit the Agent startup script:**
   ```bash
   nano ~/start_agent.sh
   ```
   Modify `--parallel` (e.g., from `1` to `2`) and `-c` (e.g., `32768`):
   ```bash
   -c 32768 \
   --parallel 2 \
   ```

2. **Edit the Autocomplete startup script (optional):**
   ```bash
   nano ~/start_autocomplete.sh
   ```
   Modify `--parallel` (e.g., from `4` to `6`):
   ```bash
   --parallel 6 \
   ```

3. **Restart the systemd services:**
   ```bash
   sudo systemctl restart llama-agent llama-autocomplete
   ```

4. **Verify memory allocation:**
   Run `nvtop` to verify that total VRAM usage remains safely below 30 GB.

### Memory & System Performance

With 64GB DDR5-6000 RAM and an AMD Ryzen 9 9900X CPU, all scheduler, tokenization, and Qwen4 `Q8_0` engram lookups run with high DDR5 memory bandwidth (~80–90 GB/s). Active model weights and KV caches remain 100% resident in the GPU's 32GB VRAM while the 20.3 GB engram table stays cached in system RAM, avoiding disk swap thrashing across long programming sessions.

### GPU Thermal Monitoring

The script installs a systemd thermal watchdog (`gpu-thermal-watchdog.service`) that monitors all B70 GPUs every 30 seconds. If any GPU package or VRAM temperature reaches 90°C, it automatically stops inference servers for thermal protection.

Observed temperatures under sustained load:
- Idle: 52-58°C package, 56-62°C VRAM
- Under load (2 parallel slots): 63-71°C package, 64-74°C VRAM
- Throttle point: ~95°C
- Thermal shutdown: ~110°C

```bash
# Check temperatures
sensors | grep -A3 'xe-pci'

# Check watchdog status
sudo systemctl status gpu-thermal-watchdog

# Check thermal log
cat /var/log/gpu_thermal.log
```

## Troubleshooting

| Problem | Solution |
|---------|----------|
| GPU not detected in `lspci` | Enable Above 4G Decoding + ReBAR in BIOS, set Primary Display to PEG/PCIe, disable CSM |
| `xe` driver not loading | Requires kernel 6.17+. Check with `lsmod \| grep xe` and verify `uname -r` |
| `FATAL: Unknown device: deviceId: e223` | Compute-runtime too old. Ensure v25.48+ / v26.09+ is installed |
| llama.cpp SYCL `SYCL device not found` | Source oneAPI environment: `source /opt/intel/oneapi/setvars.sh` |
| llama.cpp can't allocate full 32GB VRAM | Ensure `export UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1` is set |
| Qwen4 fails to allocate VRAM at 64K context | Ensure `-fa on`, `--lazy-mode on`, `--load-mode mmap`, and `-ot per_layer_token_embd=CPU` are set in `start_agent.sh` |
| Flash Attention issue on other models | Disable Flash Attention with `-fa off` (note: Qwen4 at 64K context requires `-fa on` on B70) |
| Continue cannot connect from VS Code | Verify UFW firewall (`sudo ufw allow 8000/tcp && sudo ufw allow 8001/tcp`) and check service status (`systemctl status llama-agent`) |
| Thermal watchdog triggers shutdown | Check chassis airflow and fan curves; inspect temps via `sensors \| grep -A3 'xe-pci'` |

## Credits & Acknowledgments

- **Lead Maintainer & Hardware Architecture:** [Bygren](https://github.com/Bygren)
- **AI Engineering & Pair Programming:** Co-developed, debugged, and optimized in continuous collaboration with **Google DeepMind Antigravity** (Advanced Agentic AI Coding Assistant).
- [Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server) — Original Ubuntu server inference setup
- [Hal9000AIML/arc-pro-b70-ubuntu-gpu-speedup-bugfixes](https://github.com/Hal9000AIML/arc-pro-b70-ubuntu-gpu-speedup-bugfixes) — Battlemage Xe2 patches & performance tuning kit
- [Level1Techs](https://forum.level1techs.com/t/intel-b70-launch-unboxed-and-tested/247873) — Intel Arc Pro B70 testing & benchmarks
- [vLLM Intel Arc Pro B-Series Blog](https://vllm.ai/blog/intel-arc-pro-b) — Intel's XPU architectural guidance
- [intel/compute-runtime](https://github.com/intel/compute-runtime) — Intel GPU drivers & runtime
- [ggerganov/llama.cpp](https://github.com/ggerganov/llama.cpp) — llama.cpp engine & SYCL backend

## License

MIT
