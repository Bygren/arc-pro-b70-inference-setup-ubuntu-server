# Installations- och Konfigurationsguide: Intel Arc Pro B70 AI-Kodserver

> 🇬🇧 **English:** For the English version of this installation guide, see [INSTALL.md](INSTALL.md).

En komplett steg-för-steg-guide för att sätta upp en lokal AI-kodserver baserad på **Intel Arc Pro B70 (32GB VRAM)** och **Ubuntu Server 26.04 LTS (eller 24.04 LTS)**, optimerad för **VS Code (Roo Code & Continue)** samt **Open WebUI**.

---

## Maskinvaruspecifikation (Referenssystem)

* **GPU:** Intel Arc Pro B70 (32GB VRAM, Battlemage Xe2-arkitektur)
* **Processor (CPU):** AMD Ryzen 9 9900X (12 kärnor / 24 trådar, 4.4 GHz basklock, 76MB cache)
* **Moderkort:** ASUS ROG Crosshair X870E Hero (PCIe 5.0)
* **Primärminne (RAM):** Kingston 64GB DDR5 6000MHz
* **Lagring (SSD):** WD Black SN7100 1TB NVMe PCIe 4.0
* **Nätaggregat (PSU):** Phanteks 1000W Platinum
* **CPU-kylning:** be quiet! Pure Rock Pro 3 Black
* **Chassi:** Fractal Design North XL Svart
* **Operativsystem:** Ubuntu Server 26.04 LTS

> **Repogrund:** Baserat på [Bygren/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server) (förgrenat från [Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server](https://github.com/Hal9000AIML/arc-pro-b70-inference-setup-ubuntu-server)), utvecklat och djupfelsökt i parprogrammeringssamarbete med **Google DeepMind Antigravity**, med uppströms `llama.cpp` (`b13274` med inbyggda Battlemage Xe2- & Gated DeltaNet SYCL-kernels), fullt stöd för Intel oneAPI Base Toolkit, Ubuntu 26.04-drivrutinsdetektering samt automatisk installation av kodmodeller för VS Code och Open WebUI.

---

## Modellarkitektur för Continue & Roo Code

Systemet kör två oberoende `llama-server`-processer med Intels hårdvaruoptimerade **SYCL-backend**:

| Roll | Modell | Kvantisering | Port | Enhet | Minnesåtgång | Funktion |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Agent / Chat / Vision** | **Qwen4-35B-A3B** | UD-Q4_K_XL + Q8_0 Engram + BF16 mmproj | `8000` | `SYCL0` | ~24 GB VRAM (+ ~20.3 GB RAM/NVMe engram) | Chatta, resonera (live thinking), tolka bilder och redigera kod (64K kontext) |
| **Tab Autocomplete** | **Qwen2.5-Coder-1.5B** | Q8_0 | `8001` | `SYCL0`* | ~1.8 GB VRAM | Blixtsnabb rad- och blockkomplettering i realtid (<10 ms per token) |

*\*På system med 1 st GPU (standard) körs båda modellerna samtidigt på `SYCL0`, vilket lämnar ~3.1–3.4 GB ledigt VRAM kvar även vid 64K kontext, `mmproj-BF16` och MTP speculative decoding (samtidigt som Qwen4:s 20.3 GB Q8_0-engram strömmas från system-RAM/NVMe via `--lazy-mode on`). Vid multi-GPU flyttas autocomplete automatiskt till GPU 1 (`SYCL1`) så att skrivflödet aldrig störs av tunga agentkörningar.*

---

## Steg 1: Förbered BIOS / UEFI (Kritiskt)

Innan installation av operativsystem och drivrutiner måste moderkortet konfigureras så att processorn kan adressera hela grafikminnet på 32GB:

1. Starta datorn och tryck `DEL` eller `F2` för att gå in i BIOS (ASUS ROG UEFI).
2. Ställ in följande:
   * **Above 4G Decoding:** `ENABLED`
   * **Resizable BAR (ReBAR):** `ENABLED`
   * **CSM (Compatibility Support Module):** `DISABLED` (Kör enbart ren UEFI)
   * **Primary Display:** Sätt till `PEG / PCIe Slot` (Prioriterar Arc Pro B70 framför Ryzen 9900X inbyggda grafik)
   * **PCIe Link Speed:** Sätt till `Gen 4` eller `Gen 5` (eller `Auto`)
3. Spara och starta om (`F10`).

---

## Steg 2: Rensa eventuella gamla AI-tjänster och drivrutiner

> [!NOTE]
> **Ny / ren Ubuntu Server 26.04:** Om du installerar på en helt nyinstallerad server kan du hoppa över detta steg och gå direkt till **Steg 3**.

Om systemet har använts tidigare med Ollama eller Nvidia-grafikkort, städa bort dessa så att portar och drivrutiner inte krockar:

```bash
# Stoppa och ta bort Ollama om den installerats tidigare
sudo systemctl stop ollama.service 2>/dev/null || true
sudo systemctl disable ollama.service 2>/dev/null || true
sudo rm -f /etc/systemd/system/ollama.service
sudo systemctl daemon-reload

# Rensa eventuella Nvidia-drivrutiner
sudo apt remove --purge '^nvidia-.*' -y 2>/dev/null || true
sudo apt autoremove -y

# Rensa Snap-versionen av Docker om den finns (Snap blockerar GPU och ignorerar daemon.json)
if command -v snap &>/dev/null && snap list docker &>/dev/null; then
    sudo snap remove --purge docker
fi
```

---

## Steg 3: Kör installationsskriptet

Allt som tidigare krävde manuella kloningar, PPA-tillägg och egna kompileringar är nu samlat i installationsskriptet.

### Klona repot och kör:

```bash
# Klona repot (HTTPS rekommenderas för ren server, eller med din GitHub-token)
git clone https://github.com/Bygren/arc-pro-b70-inference-setup-ubuntu-server.git
cd arc-pro-b70-inference-setup-ubuntu-server

# Ge körrättighet och kör som root
chmod +x odin-b70-setup.sh
sudo ./odin-b70-setup.sh
```

### Vad skriptet gör automatiskt:
1. **Linux-kärna 6.17+ & Drivrutiner:** Installerar Intel Xe KMD-drivrutin, firmware och Intel compute-runtime.
2. **Intel oneAPI Base Toolkit:** Installerar Intels officiella DPC++-kompilator (`icx`/`icpx`), oneMKL och oneDNN.
3. **Mesa-detektering för Ubuntu 26.04:** Använder Ubuntu 26.04:s inbyggda moderna Mesa-stack (och undviker instabila externa PPA-arkiv).
4. **Docker & Nätverkskonfiguration:** Installerar Docker och konfigurerar automatiskt `/etc/docker/daemon.json` med `bip: 172.30.0.1/24` och adresspool `172.30.0.0/16` så att Dockers standardbrygga (`docker0`) flyttas bort från ditt LAN-subnät (`172.17.0.0/16`).
5. **llama.cpp SYCL (`b13274`+):** Kompilerar `llama-server` med native SYCL-acceleration för Battlemage (inklusive uppströms Xe2 MoE MMVQ-kernels, Gated DeltaNet ESIMD-kernels, Qwen4 PLE/Engram-stöd och MTP speculative decoding).
6. **Modellnedladdning:** Hämtar automatiskt:
   * `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf`, `Qwen4-35B-A3B-engram-Q8_0.gguf_file` samt `mmproj-BF16.gguf` till `/mnt/models/Qwen4-35B-A3B`
   * `qwen2.5-coder-1.5b-instruct-q8_0.gguf` till `/mnt/models`
7. **Systemd-tjänster:** Skapar och aktiverar automatiskt `llama-agent.service` (port 8000) och `llama-autocomplete.service` (port 8001).
8. **Brandvägg:** Öppnar portarna 22 (SSH), 80 (HTTP), 443 (HTTPS), 8000 (Agent), 8001 (Autocomplete) och 8765 (Inference Diagnostic HTTP) i UFW.

---

## Steg 4: Starta om servern

Efter att skriptet har körts klart krävs en omstart för att den nya Linux-kärnan och Xe-drivrutinen ska laddas:

```bash
sudo reboot
```

---

## Steg 5: Verifiera att hårdvara och tjänster fungerar

Logga in på servern igen efter omstarten och kontrollera statusen:

### 1. Snabb systemstatus via sysinfo
```bash
~/sysinfo.sh
```
*Detta skript ger dig en direkt översikt av IP-adress, kärna, GPU-temperaturer, Vulkan-enheter och hälsostatus för Continue Agent (port 8000) och Autocomplete (port 8001).*

### 2. Kontrollera grafikkortet
```bash
# Verifiera att B70 identifieras på PCIe-bussen
lspci -v | grep -i VGA
# Ska visa "Intel Corporation Battlemage G31" eller enhet e223

# Verifiera att xe-drivrutinen är aktiv
lsmod | grep xe
```

### 3. Övervaka GPU i realtid
```bash
# Snygg realtidsgraf med VRAM, GPU-belastning och temperatur (rekommenderas):
nvtop

# Intels officiella motorövervakare:
sudo intel_gpu_top

# Temperaturer och fläktar:
watch -n 1 sensors
```

### 4. Kontrollera AI-tjänsterna
```bash
# Kontrollera Agent-tjänsten (Qwen4-35B-A3B)
sudo systemctl status llama-agent

# Kontrollera Autocomplete-tjänsten (Qwen2.5-Coder)
sudo systemctl status llama-autocomplete
```

### 5. Testa endpointsen via curl
```bash
# Testa Agent-endpointen (port 8000)
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"Skriv en hej-värld i Python"}],"max_tokens":100}'

# Testa Autocomplete-endpointen (port 8001)
curl http://localhost:8001/v1/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"qwen2.5-coder-1.5b","prompt":"def fibonacci(n):\n","max_tokens":30}'

# Testa hälsosidan för diagnos (port 8765)
curl -s http://localhost:8765/ | python3 -m json.tool
```

---

## Steg 6: Konfigurera Continue i VS Code

Öppna VS Code på din utvecklingsdator och konfigurera Continue (öppna `~/.continue/config.yaml` eller `config.json`):

### Alternativ A: Modernt YAML-format (`~/.continue/config.yaml` - Rekommenderas)

```yaml
name: Intel B70 Coding Server
version: 0.0.1
schema: v1

models:
  # 1. Huvudmodell för Chat, Redigering och Frågor
  - name: Qwen4 35B-A3B (Agent)
    provider: openai
    model: qwen4-35b-a3b
    apiBase: http://<SERVER-IP>:8000/v1
    roles:
      - chat
      - edit
      - apply

  # 2. Blixtsnabb Tab-autocomplete under skrivande
  - name: Qwen2.5-Coder 1.5B (Autocomplete)
    provider: openai
    model: qwen2.5-coder-1.5b
    apiBase: http://<SERVER-IP>:8001/v1
    roles:
      - autocomplete
```

### Alternativ B: Äldre JSON-format (`~/.continue/config.json`)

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

### Alternativ C: Autonom Agent med Roo Code (Rekommenderas för flerfilsredigering)

För avancerad flerfilsredigering, refaktorisering och autonoma agentuppgifter utan att gränssnittet hänger sig, installera **Roo Code** i VS Code (`code --install-extension RooVeterinaryInc.roo-cline`):

1. Klicka på **Roo Code**-ikonen i sidomenyn i VS Code och öppna inställningarna (kugghjulet ⚙️).
2. Konfigurera anslutningen under **Providers**:
   * **API Provider:** `OpenAI Compatible`
   * **Base URL:** `http://<SERVER-IP>:8000/v1`
   * **API Key:** `none`
   * **Model ID:** `qwen4-35b-a3b`
   * **Context Window:** `65536`
   * **Supports Images:** På (`mmproj-BF16.gguf` är laddad på port 8000)
   * **Supports Prompt Caching:** På (så att `llama.cpp` återanvänder KV-cachen)
   * **Use custom temperature:** `0.0`–`0.01` för strikta verktygsanrop (eller `1.0` / avmarkera custom temperature för Qwen4:s standardvärden i Thinking Mode)
3. Under **Context**, slå av **Include current time in context** och sätt **Max open tabs** till `0`–`1` så att serverns KV prefix-cache inte bryts mellan varje verktygsanrop.
4. Klicka på **Done**. Roo Code strömmar nu både live-tänkande (`reasoning_content`) och kodändringar med interaktiva diffar och terminaltester.

#### Lägg till MCP-servrar (Context7 & Fetch för aktuell dokumentation och API:er)
Eftersom din lokala `llama-server` saknar egen internetåtkomst kan du via MCP ge Roo Code verktyg för att hämta färsk API-dokumentation och webbsidor från din dator:

1. Öppna **Settings (⚙️) → MCP Servers** i **Roo Code**, se till att **Enable MCP Servers** är aktiverat och klicka på **Edit Global MCP** (öppnar `~/.config/Code/User/globalStorage/rooveterinaryinc.roo-cline/settings/mcp_settings.json` på Linux).
2. Lägg in **Context7** (uppdaterad dokumentation för bibliotek och ramverk) och **Fetch** (hämtar valfri URL eller OpenAPI/JSON-specifikation – kräver Node.js/`npx`):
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
   *(Om du hellre kör Pythons `uvx`-variant för Fetch byter du `fetch`-blocket mot `"command": "uvx", "args": ["mcp-server-fetch"]`; vill du köra Context7 lokalt istället för via HTTP använder du `"command": "npx", "args": ["-y", "@upstash/context7-mcp@latest"]`).*
3. Spara filen (`Ctrl + S`) och kontrollera att båda servrarna lyser grönt under **MCP Servers** (ladda om VS Code vid behov).

#### Felsökning av Roo Code på Linux ("Could not find ripgrep binary")
I nyare versioner av VS Code på Linux har sökvägen till den inbyggda `ripgrep`-modulen ändrats, vilket kan göra att nyligen installerade eller uppdaterade Roo Code-tillägg stannar tyst utan att skicka anrop till servern (`tokensIn: 0`).
Om Roo Code någonsin stannar utan att svara, kör vårt automatiska patch-skript:
```bash
./patch_roocode_ripgrep.sh
```
Ladda därefter om VS Code (`Ctrl + Shift + P` $\rightarrow$ `Developer: Reload Window`).

> **Tips:** Ersätt `<SERVER-IP>` med IP-adressen till din server i det lokala nätverket (t.ex. `http://172.17.20.189:8000/v1`), eller `http://localhost:8000/v1` om du kör VS Code direkt på servern.

---

## Manuell drift och felsökning

Om du föredrar att köra serverprocesserna manuellt i en terminal istället för som systemd-bakgrundstjänster finns färdiga startskript installerade i din hemkatalog:

```bash
# Stoppa bakgrundstjänsterna först
sudo systemctl stop llama-agent llama-autocomplete

# Starta Agent manuellt (port 8000)
~/start_agent.sh

# Starta Autocomplete manuellt (port 8001 i en ny terminal)
~/start_autocomplete.sh
```

### Förklaring av de kritiska miljövariablerna och flaggorna:
* `UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1`: Tar bort Level Zeros standardspärr och låter programmet allokera upp till hela kortets 32GB minne.
* `--ple ... --lazy-mode on --load-mode mmap -ot per_layer_token_embd=CPU`: Läser Qwen4:s högprecisions-engram (`Q8_0`, ~20.3 GB) direkt från system-RAM/NVMe vid behov istället för att belasta GPU:ns VRAM.
* `-fa on`: Slår på Flash Attention, vilket sparar ~3 GB VRAM på B70 så att 64K kontext + `mmproj-BF16` + MTP ryms med god marginal bredvid Autocomplete.
* `--spec-type draft-mtp --spec-draft-n-max 2`: Aktiverar Qwen4:s inbyggda Multi-Token Prediction (MTP) för ~89–125 tok/s generering på `SYCL0`.
* `-t 4`: Använder 4 CPU-trådar för RAM-engram-uppslag, MTP-orkestrering och HTTP-hantering.
* `--reasoning auto` + `--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0`: Visar modellens tänkande i realtid i Roo Code och Open WebUI med Unsloths rekommenderade sampling-värden.
* `--parallel 1` (eller `-np 1`): Optimalt för Agent- och flerfilsredigering med full 64K-kontext. Samtidiga förfrågningar köas FIFO och körs i full fart (~89–125 tok/s).
* `-c 65536`: Total kontextminnespool (`n_ctx_slot = -c / parallel`). Med `--parallel 1` tilldelas hela 65 536 tokens (64K) till platsen samtidigt som över 3 GB VRAM hålls fritt bredvid Autocomplete.
* `--device SYCL0`: Binder processen till specifik Intel Arc Pro-GPU.

### Skala upp för fler samtidiga användare (Klassrum & Team)

En enda server med Intel Arc Pro B70 hanterar enkelt **5–15+ samtidiga utvecklare eller elever**:

1. **Varför det fungerar:** Kodning sker i korta stötar. Ett kodsvar tar bara 1–3 sekunder att generera i ~89–125 tok/s, så GPU:n är ledig över 90 % av lektionstiden. Om flera elever frågar exakt samtidigt körs upp till `--parallel` förfrågningar parallellt, och eventuella övriga ställs i en mikroskopisk kö och besvaras direkt efteråt.
2. **Rekommenderade profiler (justera `-c` / `mmproj` vid behov):**
   * **Enskild utvecklare / dedikerad agent (Standard):** `--parallel 1`, `-c 65536` (med `mmproj-BF16`).
   * **5–10 elever/utvecklare:** `--parallel 2`, `-c 32768` (16K/plats) för Agent, `--parallel 4` för Autocomplete.
   * **10–20 elever/utvecklare:** `--parallel 4`, `-c 32768` (8K/plats, ta bort `--mmproj` för extra VRAM-marginal vid behov) för Agent, `--parallel 6` i `~/start_autocomplete.sh`.
3. **Aktivera:** Ändra i `~/start_agent.sh`, ändra `--parallel` / `-c`, och starta om: `sudo systemctl restart llama-agent llama-autocomplete`.

---

## Hur du byter eller uppgraderar en modell

Att byta ut en modell görs i tre snabba steg utan att du behöver installera om eller bygga om AI-motorn. 

Här är ett konkret exempel där vi byter ut Agent-modellen från **Qwen4-35B-A3B** till **Devstral Small 2 24B Instruct 2512** (utvecklad av Mistral AI & All Hands AI, ca 14.5 GB VRAM i Q4_K_M-format).

### Steg 1: Ladda ner den nya modellen till `/mnt/models`

Kör följande Python-kommando på servern för att hämta GGUF-filen via `huggingface_hub`:

```bash
python3 - << 'EOF'
from huggingface_hub import hf_hub_download

repo = "unsloth/Devstral-Small-2-24B-Instruct-2512-GGUF"
filename = "Devstral-Small-2-24B-Instruct-2512-Q4_K_M.gguf"
dest = "/mnt/models"

print(f"Laddar ner {filename} från {repo}...")
hf_hub_download(repo_id=repo, filename=filename, local_dir=dest)
print("Nedladdning klar!")
EOF
```

### Steg 2: Uppdatera startskriptet (`~/start_agent.sh`)

Ta först en säkerhetskopia av ditt nuvarande skript så du alltid kan backa tillbaka, och öppna det sedan i nano:

```bash
cp ~/start_agent.sh ~/start_agent.sh.bak
nano ~/start_agent.sh
```

Ändra följande rader:
1. Peka på den nya modellfilen:
   ```bash
   MODEL_FILE="/mnt/models/Devstral-Small-2-24B-Instruct-2512-Q4_K_M.gguf"
   ```
2. Ändra modellens alias:
   ```bash
   --alias devstral-small-24b
   ```
3. Ta bort de Qwen4-specifika flaggorna (`--ple`, `--mmproj`, `-ot per_layer_token_embd=CPU`, `--spec-type draft-mtp`, `--spec-draft-n-max 2`) om den nya modellen är en vanlig ensam GGUF-fil.

Spara filen (`Ctrl+O`, tryck `Enter`) och stäng nano (`Ctrl+X`).

> **💡 Behövs det några nya inställningar för SYCL eller omkompilering?**
>
> **Nej!** Du behöver varken kompilera om eller göra nya SYCL-installationer:
> 1. **Motorn är universell:** `llama-server`-binären i `/opt/llama.cpp/llama-sycl-build/bin/llama-server` är redan färdigkompilerad med oneAPI DPC++/SYCL och stöder alla GGUF-arkitekturer (Mistral, Devstral, Qwen, Llama, Gemma m.fl.).
> 2. **SYCL-inställningarna ärvs automatiskt:** Eftersom `~/start_agent.sh` redan innehåller:
>    - `source /opt/intel/oneapi/setvars.sh` (Initierar oneAPI-miljön)
>    - `--device SYCL0` (Styr körningen till Intel Arc Pro-grafikkortet)
>    - `-ngl 999` (Lägger alla modellens lager direkt i B70:s snabba VRAM)
>    - `export UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1` (Låter SYCL allokera upp till 32GB VRAM)
>    ...kommer den nya modellen automatiskt att köras med full SYCL-acceleration på ditt Arc-kort!
> 3. **Modellspecifika flaggor:**
>    - `--ple`, `--mmproj` och `-ot per_layer_token_embd=CPU`: Specifika för Qwen4:s externa engram-tabell och vision-projektor – ta bort dessa rader när du byter till en enskild GGUF-fil som Devstral.
>    - `--spec-type draft-mtp`: Bara för modeller med inbyggt MTP-lager (som Qwen4); ta bort för Devstral.
>    - `--reasoning auto`: Aktiverar tänkande i modeller som stöder det; ignoreras harmlöst av modeller utan thinking-block.

Starta sedan om agent-tjänsten så att den laddar den nya modellen:

```bash
sudo systemctl restart llama-agent
```

Verifiera att den nya modellen körs och svarar:

```bash
sudo systemctl status llama-agent

# Testa anrop mot nya modellen
curl http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"devstral-small-24b","messages":[{"role":"user","content":"Hej Devstral!"}],"max_tokens":30}'
```

### Steg 3: Uppdatera dina klienter (VS Code & Open WebUI)

1. **Continue (`~/.continue/config.yaml`):** Byt namn på agentmodellen:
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
2. **Roo Code (VS Code):** Öppna **Settings → Providers** och byt **Model** till `devstral-small-24b` (samt anpassa **Context Window** och **Image Support** efter den nya modellen).
3. **Open WebUI (Webbläsaren):** Ladda om sidan (`Ctrl+Shift+R`) och välj den nya modellen i listan. Använder du en egen modellprofil (under **Workspace → Models**), peka om dess **Base Model** till `devstral-small-24b`.

> **Tips — Uppgradera `llama.cpp` säkert vid behov (bredvid-bygge):**
> Om en helt ny framtida modellarkitektur kräver en nyare version av `llama.cpp`, kompilera den nya versionen i `/opt/llama.cpp/llama-sycl-build-latest`, spara det gamla bygget som `/opt/llama.cpp/llama-sycl-build.bak` och peka om symlinken `/opt/llama.cpp/llama-sycl-build` innan du startar om `llama-agent` och `llama-autocomplete`.

Klart! Nu använder dina klienter den nya modellen för agentkodning och chat, medan Qwen2.5-Coder 1.5B fortsätter att sköta autocomplete i bakgrunden.
