#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
cd "${ROOT_DIR}"

"${ROOT_DIR}/scripts/setup.sh" >/dev/null

set -a
source .env
set +a

SIF_PATH="${1:-dist/cuda130-devel.sif}"
if [[ $# -gt 0 ]]; then
  shift
fi

export WORKSPACE_HOST_BIND="${WORKSPACE_HOST_BIND:-..}"
WORKSPACE_HOST_ABS="$(realpath -m "${WORKSPACE_HOST_BIND}")"
WORKSPACE_NAME="$(basename "${WORKSPACE_HOST_ABS}")"
export WORKSPACE_CONTAINER_DIR="${WORKSPACE_CONTAINER_DIR:-/workspace/${WORKSPACE_NAME}}"
export HF_CACHE_BIND="${HF_CACHE_BIND:-../.cache/huggingface}"
export UV_CACHE_BIND="${UV_CACHE_BIND:-../.cache/uv}"
export ROOT_CACHE_BIND="${ROOT_CACHE_BIND:-../.cache/root}"
export HF_CACHE_CONTAINER_PATH="${HF_CACHE_CONTAINER_PATH:-${WORKSPACE_CONTAINER_DIR}/.cache/huggingface}"
export UV_CACHE_CONTAINER_PATH="${UV_CACHE_CONTAINER_PATH:-${WORKSPACE_CONTAINER_DIR}/.cache/uv}"
export ROOT_CACHE_CONTAINER_PATH="${ROOT_CACHE_CONTAINER_PATH:-${WORKSPACE_CONTAINER_DIR}/.cache/root}"

mkdir -p "${HF_CACHE_BIND}" "${UV_CACHE_BIND}" "${ROOT_CACHE_BIND}"
mkdir -p \
  "${UV_CACHE_BIND}/python" \
  "${ROOT_CACHE_BIND}/matplotlib" \
  "${ROOT_CACHE_BIND}/warp" \
  "${ROOT_CACHE_BIND}/ov/texturecache" \
  "${ROOT_CACHE_BIND}/torch" \
  "${ROOT_CACHE_BIND}/wandb" \
  "${ROOT_CACHE_BIND}/wandb_config" \
  "${ROOT_CACHE_BIND}/xdg_data" \
  "${ROOT_CACHE_BIND}/tmp"

APPTAINER_BIN="${APPTAINER_BIN:-apptainer}"
BIND_ARGS=(
  --bind "${WORKSPACE_HOST_BIND}:${WORKSPACE_CONTAINER_DIR}"
  --bind "${HF_CACHE_BIND}:${HF_CACHE_CONTAINER_PATH}"
  --bind "${UV_CACHE_BIND}:${UV_CACHE_CONTAINER_PATH}"
  --bind "${ROOT_CACHE_BIND}:${ROOT_CACHE_CONTAINER_PATH}"
)

ENV_ARGS=()
while IFS= read -r key; do
  if [[ -n "${!key+x}" ]]; then
    ENV_ARGS+=(--env "${key}=${!key}")
  fi
done < <(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' .env | cut -d '=' -f 1)

# Keep all caches inside the mounted workspace (never read-only /root/.cache or host $HOME)
ENV_ARGS+=(--env "UV_CACHE_DIR=${UV_CACHE_CONTAINER_PATH}")
ENV_ARGS+=(--env "UV_PYTHON_INSTALL_DIR=${UV_CACHE_CONTAINER_PATH}/python")
ENV_ARGS+=(--env "HF_HOME=${HF_CACHE_CONTAINER_PATH}")
ENV_ARGS+=(--env "HUGGINGFACE_HUB_CACHE=${HF_CACHE_CONTAINER_PATH}/hub")
ENV_ARGS+=(--env "XDG_CACHE_HOME=${ROOT_CACHE_CONTAINER_PATH}")
ENV_ARGS+=(--env "XDG_DATA_HOME=${ROOT_CACHE_CONTAINER_PATH}/xdg_data")
ENV_ARGS+=(--env "MPLCONFIGDIR=${ROOT_CACHE_CONTAINER_PATH}/matplotlib")
ENV_ARGS+=(--env "WARP_CACHE_DIR=${ROOT_CACHE_CONTAINER_PATH}/warp")
ENV_ARGS+=(--env "OMNI_USER_CACHE_DIR=${ROOT_CACHE_CONTAINER_PATH}/ov")
ENV_ARGS+=(--env "TORCH_HOME=${ROOT_CACHE_CONTAINER_PATH}/torch")
ENV_ARGS+=(--env "WANDB_CACHE_DIR=${ROOT_CACHE_CONTAINER_PATH}/wandb")
ENV_ARGS+=(--env "WANDB_CONFIG_DIR=${ROOT_CACHE_CONTAINER_PATH}/wandb_config")
ENV_ARGS+=(--env "TMPDIR=${ROOT_CACHE_CONTAINER_PATH}/tmp")

if [[ $# -gt 0 ]]; then
  exec "${APPTAINER_BIN}" exec --nv "${ENV_ARGS[@]}" "${BIND_ARGS[@]}" "${SIF_PATH}" "$@"
fi

exec "${APPTAINER_BIN}" exec --nv "${ENV_ARGS[@]}" "${BIND_ARGS[@]}" "${SIF_PATH}" bash
