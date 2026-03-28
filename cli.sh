#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="proxium"
CONTAINER_NAME="proxium"
ENV_FILE=".env.proxium"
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
    fnox export | sed 's/^export //' > "${ENV_FILE}"
    chmod 600 "${ENV_FILE}"

    # Start container
    echo "Starting ${CONTAINER_NAME} on port ${PORT}..."
    docker run -d \
        --restart unless-stopped \
        --name "${CONTAINER_NAME}" \
        --env-file "${ENV_FILE}" \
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
