#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="proxium"
CONTAINER_NAME="proxium"
NETWORK_NAME="proxium-net"
ENV_FILE=".env.proxium"
CONFIG_FILE="config.toml"
PORT="${PROXIUM_PORT:-8123}"

usage() {
    echo "Usage: $0 <command>"
    echo ""
    echo "Commands:"
    echo "  docker-build   Build the Docker image"
    echo "  docker-run     Resolve secrets, start container, then delete secrets file"
    echo "  docker-stop    Stop and remove the container"
    exit 1
}

docker_build() {
    echo "Building ${IMAGE_NAME} image..."
    docker build -t "${IMAGE_NAME}" .
    echo "Done."
}

docker_run() {
    # Stop existing container if running
    if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo "Removing existing container..."
        docker rm -f "${CONTAINER_NAME}" >/dev/null
    fi

    # Resolve secrets via fnox
    echo "Resolving secrets..."
    fnox export | sed "s/^export //; s/='\(.*\)'$/=\1/; s/=\"\(.*\)\"$/=\1/" > "${ENV_FILE}"
    chmod 600 "${ENV_FILE}"

    # Ensure the shared network exists
    if ! docker network inspect "${NETWORK_NAME}" >/dev/null 2>&1; then
        echo "Creating network ${NETWORK_NAME}..."
        docker network create "${NETWORK_NAME}"
    fi

    # Extract hostnames from config.toml as network aliases
    local aliases=()
    if [[ -f "${CONFIG_FILE}" ]]; then
        while IFS= read -r host; do
            aliases+=(--network-alias "${host}")
        done < <(grep '^hostname' "${CONFIG_FILE}" | sed 's/.*= *"\(.*\)"/\1/')
    fi

    # Start container
    echo "Starting ${CONTAINER_NAME} on port ${PORT}..."
    docker run -d \
        --restart unless-stopped \
        --name "${CONTAINER_NAME}" \
        --network "${NETWORK_NAME}" \
        "${aliases[@]}" \
        --env-file "${ENV_FILE}" \
        -v "$(pwd)/${CONFIG_FILE}:/etc/proxium/config.toml:ro" \
        -p "${PORT}:8123" \
        "${IMAGE_NAME}"

    # Delete secrets file
    rm -f "${ENV_FILE}"
    echo "Secrets file deleted."

    echo "Container ${CONTAINER_NAME} is running."
}

docker_stop() {
    echo "Stopping ${CONTAINER_NAME}..."
    docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
    echo "Done."
}

case "${1:-}" in
    docker-build) docker_build ;;
    docker-run)   docker_run ;;
    docker-stop)  docker_stop ;;
    *)            usage ;;
esac
