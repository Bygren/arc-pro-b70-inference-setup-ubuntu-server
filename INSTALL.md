# Installation and Configuration Guide: Intel Arc Pro B70 AI Coding Server

> 🇸🇪 **Svenska:** För en svensk version av denna installationsguide, se [INSTALL_SV.md](INSTALL_SV.md).

A comprehensive step-by-step guide to setting up a dedicated local AI coding server powered by the **Intel Arc Pro B70 (32GB VRAM)** and **Ubuntu Server 26.04 LTS (or 24.04 LTS)**, optimized for **VS Code with Continue**.

---

## Hardware Specification (Reference System)

* **GPU:** Intel Arc Pro B70 (32GB VRAM, Battlemage Xe2 architecture)
* **Processor (CPU):** AMD Ryzen 9 9900X (12 cores / 24 threads, 4.4 GHz base, 76MB cache)
* **Motherboard:** ASUS ROG Crosshair X870E Hero (PCIe 5.0)
* **Memory (RAM):** Kingston 64GB DDR5 6000MHz
* **Storage (SSD):** WD Black SN7100 1TB NVMe PCIe 4.0
* **Power Supply (PSU):** Phanteks 1000W Platinum
* **CPU Cooler:** be quiet! Pure Rock Pro 3 Black
* **Chassis:** Fractal Design North XL Black
* **Operating System:** Ubuntu Server 26.04 LTS (or 24.04 LTS)

> **Repository Background:** Maintained by [Bygren/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server) (forked from [Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server)), co-developed and debugged with **Google DeepMind Antigravity**, built on upstream `llama.cpp` (`b13274`, native Battlemage Xe2 & Gated DeltaNet SYCL kernels), native Intel oneAPI Base Toolkit support, Ubuntu 26.04 driver detection, and automated coding model provisioning for VS Code (Roo Code / Continue) and Open WebUI.

---

## Model Architecture for Continue & Roo Code

The system runs two isolated `llama-server` instances accelerated by Intel's hardware-optimized **SYCL backend**:

| Role | Model | Quantization | Port | Device | Memory Footprint | Function |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Agent / Chat / Vision** | **Qwen4-35B-A3B** | UD-Q4_K_XL + Q8_0 Engram + BF16 mmproj | `8000` | `SYCL0` | ~24 GB VRAM (+ ~20.3 GB RAM/NVMe engram) | Chatting, vision, thinking reasoning, and agentic code editing (64K context) |
| **Tab Autocomplete** | **Qwen2.5-Coder-1.5B** | Q8_0 | `8001` | `SYCL0`* | ~1.8 GB VRAM | Ultra-low-latency FIM line and block completion in real time (<10 ms per token) |

*\*On single-GPU systems (standard setup), both models run concurrently on `SYCL0` leaving ~3.1–3.4 GB free VRAM headroom at 64K context with `mmproj-BF16` and MTP speculative decoding active (while Qwen4's 20.3 GB Q8_0 engram table streams on demand from system RAM/NVMe via `--lazy-mode on`). On multi-GPU systems, autocomplete automatically offloads to GPU 1 (`SYCL1`) so that typing flow is never impacted by heavy agent tasks.*

---

## Step 1: Configure BIOS / UEFI (Required)

Before installing the OS and drivers, the motherboard BIOS must be configured so the CPU can address the full 32GB of graphics memory:

1. Power on the system and press `DEL` or `F2` to enter BIOS (ASUS ROG UEFI).
2. Configure the following settings:
   * **Above 4G Decoding:** `ENABLED`
   * **Resizable BAR (ReBAR):** `ENABLED`
   * **CSM (Compatibility Support Module):** `DISABLED` (Pure UEFI mode only)
   * **Primary Display:** Set to `PEG / PCIe Slot` (Prioritizes the Arc Pro B70 over Ryzen 9900X integrated graphics)
   * **PCIe Link Speed:** Set to `Gen 4` or `Gen 5` (or `Auto`)
3. Save changes and reboot (`F10`).

---

## Step 2: Clean Up Legacy AI Services & Drivers

> [!NOTE]
> **Clean Ubuntu Server 26.04:** If installing on a fresh Ubuntu installation, you can skip this step and proceed directly to **Step 3**.

If the system was previously configured with Ollama or Nvidia drivers, remove them to prevent port and driver conflicts:

```bash
# Stop and remove Ollama if previously installed
sudo systemctl stop ollama.service 2>/dev/null || true
sudo systemctl disable ollama.service 2>/dev/null || true
sudo rm -f /etc/systemd/system/ollama.service
sudo systemctl daemon-reload

# Purge any legacy Nvidia drivers
sudo apt remove --purge '^nvidia-.*' -y 2>/dev/null || true
sudo apt autoremove -y

# Remove Docker Snap package if present (Snap blocks GPU access and ignores daemon.json)
if command -v snap &>/dev/null && snap list docker &>/dev/null; then
    sudo snap remove --purge docker
fi
```

---

## Step 3: Run the Automated Setup Script

All manual driver installations, oneAPI repository configurations, Docker subnet isolation, and compilation steps are consolidated into a single turnkey script.

### Clone the repository and execute:

```bash
# Clone the repository (HTTPS recommended for clean servers, or using your GitHub token)
git clone https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server.git
cd arc-pro-b70-inference-setup-ubuntu-server

# Grant execute permissions and run as root
chmod +x odin-b70-setup.sh
sudo ./odin-b70-setup.sh
```

### What the script automates:
1. **Linux Kernel 6.17+ & Drivers:** Installs the Intel Xe KMD driver, firmware, and Intel compute-runtime.
2. **Intel oneAPI Base Toolkit:** Installs the official DPC++ compiler (`icx`/`icpx`), oneMKL, and oneDNN.
3. **Mesa Detection for Ubuntu 26.04:** Utilizes Ubuntu 26.04's native, modern Mesa stack (avoiding broken third-party PPAs).
4. **Docker & Network Isolation:** Installs Docker CE and configures `/etc/docker/daemon.json` with `bip: 172.30.0.1/24` and address pool `172.30.0.0/16`, moving Docker's default bridge away from standard office/home LAN subnets (`172.17.0.0/16`).
5. **llama.cpp SYCL (`b13274`+):** Compiles `llama-server` with native SYCL acceleration for Battlemage (including upstream Xe2 MoE MMVQ kernels, Gated DeltaNet ESIMD kernels, Qwen4 PLE/Engram support, and MTP speculative decoding).
6. **Model Downloads:** Automatically downloads:
   * `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf`, `Qwen4-35B-A3B-engram-Q8_0.gguf_file`, and `mmproj-BF16.gguf` to `/mnt/models/Qwen4-35B-A3B`
   * `qwen2.5-coder-1.5b-instruct-q8_0.gguf` to `/mnt/models`
7. **Systemd Services:** Creates, registers, and starts `llama-agent.service` (port 8000) and `llama-autocomplete.service` (port 8001).
8. **Firewall (UFW):** Opens ports 22 (SSH), 80 (HTTP), 443 (HTTPS), 8000 (Agent), 8001 (Autocomplete), and 8765 (Inference Diagnostics).

---

## Step 4: Reboot the Server

Once the installation finishes, reboot the system to load the newly installed kernel and Intel Xe driver:

```bash
sudo reboot
```

---

## Step 5: Verify Hardware & Running Services

Log back into the server after reboot and check the operational status:

### 1. Quick system check via sysinfo
```bash
~/sysinfo.sh
```
*Provides an immediate dashboard showing your server IP, kernel version, GPU temperatures, Vulkan device enumeration, and endpoint health for Agent (port 8000) and Autocomplete (port 8001).*

### 2. Verify GPU Detection
```bash
# Verify B70 is enumerated on the PCIe bus
lspci -v | grep -i VGA
# Should output "Intel Corporation Battlemage G31" or device ID e223

# Verify the xe kernel module is loaded
lsmod | grep xe
```

### 3. Real-Time GPU Monitoring
```bash
# Interactive GPU monitor with VRAM, engine usage, and temperature (recommended):
nvtop

# Intel's official hardware engine monitor:
sudo intel_gpu_top

# Thermal and fan monitoring:
watch -n 1 sensors
```

### 4. Verify Systemd Services
```bash
# Check the Agent service (Qwen4-35B-A3B)
sudo systemctl status llama-agent

# Check the Autocomplete service (Qwen2.5-Coder)
sudo systemctl status llama-autocomplete
```

### 5. Test API Endpoints via curl
```bash
# Test Agent completion endpoint (port 8000)
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"Write a quick hello world in Python"}],"max_tokens":100}'

# Test Autocomplete completion endpoint (port 8001)
curl http://localhost:8001/v1/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen2.5-coder-1.5b","prompt":"def fibonacci(n):\n","max_tokens":30}'

# Test Inference Diagnostic HTTP status (port 8765)
curl -s http://localhost:8765/ | python3 -m json.tool
```

---

## Step 6: Configure Continue in VS Code

On your client development machine, open VS Code and configure Continue (`~/.continue/config.yaml` or `config.json`):

### Option A: Modern YAML Format (`~/.continue/config.yaml` — Recommended)

```yaml
name: Intel B70 Coding Server
version: 0.0.1
schema: v1

models:
  # 1. Primary Model for Chat, Edit, and Agent Reasoning
  - name: Qwen4 35B-A3B (Agent)
    provider: openai
    model: qwen4-35b-a3b
    apiBase: http://<SERVER-IP>:8000/v1
    roles:
      - chat
      - edit
      - apply

  # 2. Ultra-fast Tab Autocomplete
  - name: Qwen2.5-Coder 1.5B (Autocomplete)
    provider: openai
    model: qwen2.5-coder-1.5b
    apiBase: http://<SERVER-IP>:8001/v1
    roles:
      - autocomplete
```

### Option B: Legacy JSON Format (`~/.continue/config.json`)

```json
{
  "models": [
    {
      "title": "Qwen4-35B-A3B (Agent)",
      "provider": "openai",
      "model": "qwen4-35b-a3b",
      "apiBase": "http://<SERVER-IP>:8000/v1",
      "contextLength": 65536
    }
  ],
  "tabAutocompleteModel": {
    "title": "Qwen2.5 Coder 1.5B (Autocomplete)",
    "provider": "openai",
    "model": "qwen2.5-coder-1.5b",
    "apiBase": "http://<SERVER-IP>:8001/v1"
  },
  "allowAnonymousTelemetry": false
}
```

### Option C: Autonomous Agent with Roo Code (Recommended for Multi-File Edits)

For complex multi-file coding tasks, refactoring, and automated workspace editing without UI lockups, install **Roo Code** in VS Code (`code --install-extension RooVeterinaryInc.roo-cline`):

1. Click the **Roo Code** icon in the VS Code Activity Bar and open Settings (⚙️).
2. Configure the provider under **Providers**:
   * **API Provider:** `OpenAI Compatible`
   * **Base URL:** `http://<SERVER-IP>:8000/v1`
   * **API Key:** `none`
   * **Model ID:** `qwen4-35b-a3b`
   * **Context Window:** `65536`
   * **Supports Images:** Enabled (`mmproj-BF16.gguf` is loaded on port 8000)
   * **Supports Prompt Caching:** Enabled (keeps `llama.cpp` KV prefix cache warm)
   * **Use custom temperature:** `0.0`–`0.01` for strict tool calls (or `1.0` / unchecked for Qwen4 Thinking Mode defaults)
3. Under **Context**, disable **Include current time in context** and set **Max open tabs** to `0`–`1` so `llama-server` can reuse its KV prefix cache across tool calls instead of recomputing the full prompt every step.
4. Click **Done**. Roo Code will now inspect your repository, stream live thinking steps (`reasoning_content`), execute edits with interactive diff review, and run tests via terminal tools.

#### Adding MCP Servers (Context7 & Fetch for Live Docs / APIs)
Since the local `llama-server` runs offline, adding MCP servers in Roo Code lets Qwen4 fetch live API documentation and web endpoints directly from your workstation:

1. In **Roo Code**, open **Settings (⚙️) → MCP Servers**, make sure **Enable MCP Servers** is enabled, and click **Edit Global MCP** (opens `~/.config/Code/User/globalStorage/rooveterinaryinc.roo-cline/settings/mcp_settings.json` on Linux).
2. Add **Context7** (version-accurate library/framework docs) and **Fetch** (retrieve any URL/OpenAPI spec as Markdown, JSON, or text — requires Node.js/`npx`):
   ```json
   {
     "mcpServers": {
       "context7": {
         "type": "streamable-http",
         "url": "https://mcp.context7.com/mcp"
       },
       "fetch": {
         "command": "npx",
         "args": [
           "-y",
           "mcp-fetch-server"
         ]
       }
     }
   }
   ```
   *(If you prefer the Python `uvx` fetch server instead of `npx`, replace the `fetch` block with `"command": "uvx", "args": ["mcp-server-fetch"]`; for local Context7 instead of remote HTTP, use `"command": "npx", "args": ["-y", "@upstash/context7-mcp@latest"]`).*
3. Save the file (`Ctrl + S`) and confirm both servers turn green under **MCP Servers** (reload VS Code if needed).

#### Troubleshooting Roo Code on Linux ("Could not find ripgrep binary")
In recent VS Code updates on Linux, VS Code's internal bundled ripgrep package structure changed, which can cause newly installed or updated Roo Code extensions to fail silently without sending requests to the server (`tokensIn: 0`).
If Roo Code ever hangs silently after prompt submission, run our automated patch script:
```bash
./patch_roocode_ripgrep.sh
```
Then reload VS Code (`Ctrl + Shift + P` -> `Developer: Reload Window`).

> **Tip:** Replace `<SERVER-IP>` with the local network IP address of your server (e.g., `http://172.17.20.189:8000/v1`), or `http://localhost:8000/v1` if running VS Code directly on the host.

---

## Manual Execution & Troubleshooting

If you prefer running server instances interactively in a terminal rather than as systemd services, helper scripts are installed in your home directory:

```bash
# Stop background services first
sudo systemctl stop llama-agent llama-autocomplete

# Start Agent manually (port 8000)
~/start_agent.sh

# Start Autocomplete manually in another terminal (port 8001)
~/start_autocomplete.sh
```

### Critical Flags and Environment Variables Explained:
* `UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1`: Removes Level Zero's default memory restriction, allowing processes to allocate up to the full 32GB VRAM.
* `--ple ... --lazy-mode on --load-mode mmap -ot per_layer_token_embd=CPU`: Loads Qwen4's high-precision `Q8_0` n-gram table (~20.3 GB) on demand via Linux page cache / NVMe instead of consuming GPU VRAM.
* `-fa on`: Enables Flash Attention, saving ~3 GB VRAM on Battlemage so 64K context + `mmproj-BF16` + MTP fit cleanly alongside Autocomplete.
* `--spec-type draft-mtp --spec-draft-n-max 2`: Enables Qwen4's built-in Multi-Token Prediction (MTP) speculative decoding for ~89–125 tok/s generation on `SYCL0`.
* `-t 4`: Allocates 4 CPU threads for host-side engram row gathering, MTP coordination, and HTTP handling.
* `--reasoning auto` + `--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0`: Keeps Qwen4's live thinking stream active in Roo Code and Open WebUI (with Unsloth's recommended thinking sampling defaults).
* `--parallel 1` (or `-np 1`): Optimal for Agent and multi-file workflows with 64K context. Concurrently arriving queries are queued FIFO and processed at full ~89–125 tok/s.
* `-c 65536`: Total context window memory pool across allocated slots (`n_ctx_slot = -c / parallel`), dedicating 65,536 tokens (64K) while preserving >3 GB free VRAM headroom alongside Autocomplete.
* `--device SYCL0`: Binds the process to the target Intel Arc Pro GPU device.

### Scaling for Concurrent Users (Classrooms & Teams)

A single Arc Pro B70 server easily supports **5–15+ simultaneous developers or students**:

1. **How it works:** Coding is bursty. Requests take only ~1–3 seconds to complete at ~89–125 tok/s, leaving the GPU idle 90%+ of the time. If multiple users query at once, `llama-server` executes up to `--parallel` queries simultaneously and queues any excess requests for sub-second delivery.
2. **Recommended Sizing Profiles (adjusting `-c` / `mmproj` as needed):**
   * **Single dev / dedicated agent (Default):** `--parallel 1`, `-c 65536` (with `mmproj-BF16`).
   * **5–10 students/devs:** `--parallel 2`, `-c 32768` (16K/slot) for Agent, `--parallel 4` for Autocomplete.
   * **10–20 students/devs:** `--parallel 4`, `-c 32768` (8K/slot, omit `--mmproj` if extra VRAM headroom is needed) for Agent, `--parallel 6` for Autocomplete.
3. **To apply:** Edit `~/start_agent.sh`, change `--parallel` / `-c`, then restart: `sudo systemctl restart llama-agent llama-autocomplete`.

---

## How to Swap or Upgrade Models

Swapping models requires only three simple steps without reinstalling drivers or rebuilding `llama.cpp`.

Here is an example swapping the Agent model from **Qwen4-35B-A3B** to **Devstral Small 2 24B Instruct 2512** (by Mistral AI & All Hands AI, ~14.5 GB VRAM in Q4_K_M).

### Step 1: Download the new model to `/mnt/models`

Run this quick Python command to download the GGUF file via `huggingface_hub`:

```bash
python3 - << 'EOF'
from huggingface_hub import hf_hub_download

repo = "unsloth/Devstral-Small-2-24B-Instruct-2512-GGUF"
filename = "Devstral-Small-2-24B-Instruct-2512-Q4_K_M.gguf"
dest = "/mnt/models"

print(f"Downloading {filename} from {repo}...")
hf_hub_download(repo_id=repo, filename=filename, local_dir=dest)
print("Download complete!")
EOF
```

### Step 2: Update the Start Script (`~/start_agent.sh`)

Back up your current script first so you can roll back anytime, then open it in an editor:

```bash
cp ~/start_agent.sh ~/start_agent.sh.bak
nano ~/start_agent.sh
```

Update the following values:
1. Point to the new model file:
   ```bash
   MODEL_FILE="/mnt/models/Devstral-Small-2-24B-Instruct-2512-Q4_K_M.gguf"
   ```
2. Update the model alias:
   ```bash
   --alias devstral-small-24b
   ```
3. Remove Qwen4-specific flags (`--ple`, `--mmproj`, `-ot per_layer_token_embd=CPU`, `--spec-type draft-mtp`, `--spec-draft-n-max 2`) if the new model is a standard single-file GGUF.

Save (`Ctrl+O`, `Enter`) and exit (`Ctrl+X`).

> **💡 Are new SYCL settings or recompilations required?**
>
> **No.** 
> 1. **Universal Engine:** The `llama-server` binary in `/opt/llama.cpp/llama-sycl-build/bin/llama-server` is built with oneAPI DPC++/SYCL and natively supports all standard GGUF architectures (Mistral, Devstral, Qwen, Llama, Gemma, etc.).
> 2. **Inherited SYCL Flags:** Because `~/start_agent.sh` already loads `source /opt/intel/oneapi/setvars.sh`, `--device SYCL0`, `-ngl 999`, and `UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1`, the new model automatically leverages full SYCL acceleration.
> 3. **Model-Specific Flags:**
>    - `--ple`, `--mmproj`, and `-ot per_layer_token_embd=CPU`: Specific to Qwen4's external engram and vision projector — remove those flags when switching to a standard single-file GGUF like Devstral.
>    - `--spec-type draft-mtp`: Only for models with a built-in MTP layer (like Qwen4); remove when switching to Devstral.
>    - `--reasoning auto`: Enables thinking tags on reasoning-capable models; ignored by models that don't output reasoning blocks.

Restart the agent service:

```bash
sudo systemctl restart llama-agent
```

Verify service status and query the new model:

```bash
sudo systemctl status llama-agent

# Test the new model
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"devstral-small-24b","messages":[{"role":"user","content":"Hello Devstral!"}],"max_tokens":30}'
```

### Step 3: Update Your Clients (VS Code & Open WebUI)

1. **Continue (`~/.continue/config.yaml`):** Update the agent model name:
   ```yaml
   models:
     - name: Devstral Small 2 24B (Agent)
       provider: openai
       model: devstral-small-24b
       apiBase: http://<SERVER-IP>:8000/v1
       roles:
         - chat
         - edit
         - apply
   ```
2. **Roo Code (VS Code):** Open **Settings → Providers** and change **Model** to `devstral-small-24b` (and adjust **Context Window** / **Image Support** to match the new model).
3. **Open WebUI (Web Browser):** Reload the page (`Ctrl+Shift+R`) and select the new model from the dropdown. If you use a custom Workspace model profile (under **Workspace → Models**), update its **Base Model** to `devstral-small-24b`.

> **Tip — Upgrading `llama.cpp` for future model architectures (zero-risk side-by-side build):**
> If a brand-new model architecture ever requires a newer `llama.cpp`, compile it into `/opt/llama.cpp/llama-sycl-build-latest` while keeping the old build backed up at `/opt/llama.cpp/llama-sycl-build.bak`, then switch the `/opt/llama.cpp/llama-sycl-build` symlink before restarting `llama-agent` and `llama-autocomplete`.

Your setup is ready! Agent, chat, and editing requests now route to the new model while Qwen2.5-Coder 1.5B continues handling tab autocompletions in the background.
