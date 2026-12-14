#!/usr/bin/env bash
# Qwen4-35B-A3B (UD-Q4_K_XL + Q8_0 Engram + mmproj-BF16) — llama.cpp SYCL0 (Card 0), port 8000
# Tailored for Roo Code, Continue & Open WebUI (64K context, Thinking ON, MTP speculative decoding)
source /opt/intel/oneapi/setvars.sh --force 2>/dev/null || true
export UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1
export ZES_ENABLE_SYSMAN=1

MODEL_DIR="/mnt/models/Qwen4-35B-A3B"
if [[ ! -d "$MODEL_DIR" && -d "${HOME}/models/Qwen4-35B-A3B" ]]; then
    MODEL_DIR="${HOME}/models/Qwen4-35B-A3B"
fi

MODEL_FILE="${MODEL_DIR}/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
ENGRAM_FILE="${MODEL_DIR}/engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file"
MMPROJ_FILE="${MODEL_DIR}/mmproj-BF16.gguf"

exec /opt/llama.cpp/llama-sycl-build/bin/llama-server \
    --model "${MODEL_FILE}" \
    --ple "${ENGRAM_FILE}" \
    --mmproj "${MMPROJ_FILE}" \
    --device SYCL0 \
    -ngl 999 \
    -ot per_layer_token_embd=CPU \
    --load-mode mmap \
    --lazy-mode on \
    -c 65536 \
    --parallel 1 \
    --batch-size 2048 \
    --ubatch-size 512 \
    -fa on \
    --spec-type draft-mtp \
    --spec-draft-n-max 2 \
    --host 0.0.0.0 --port 8000 \
    --alias qwen4-35b-a3b \
    -t 4 \
    --reasoning auto \
    --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0 \
    --no-warmup \
    --log-file /tmp/llama-agent.log
