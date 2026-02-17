#!/bin/bash


set -euo pipefail

IMAGE_NAME="multi-container-flask"
TAG="latest"
DRY_RUN=""

# Parse arguments
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN="true"
    echo "[DRY RUN MODE] No images will be built or pushed"
    echo ""
fi

# Logging functions
log_info() { echo "[INFO] $1"; }
log_success() { echo "[SUCCESS] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

# Load .env values if present
if [ -f ".env" ]; then
    set -a
    # shellcheck disable=SC1091
    source .env
    set +a
fi

# Validate DockerHub username
if [ -z "${DOCKERHUB_USERNAME:-}" ]; then
    log_error "DOCKERHUB_USERNAME environment variable not set"
    echo "Set it in .env or export DOCKERHUB_USERNAME=your_username"
    exit 1
fi

# Validate Docker
if ! command -v docker &> /dev/null; then
    log_error "Docker not found. Please install Docker first."
    exit 1
fi

FULL_IMAGE="${DOCKERHUB_USERNAME}/${IMAGE_NAME}:${TAG}"

log_info "Starting Docker build and push process..."
log_info "Image: ${FULL_IMAGE}"
echo ""

# Build Docker image
log_info "Building Docker image..."
if [ -z "$DRY_RUN" ]; then
    docker build -t "${FULL_IMAGE}" ./web
    log_success "Image built successfully"
else
    log_info "Would build: docker build -t ${FULL_IMAGE} ./web"
fi
echo ""

# Login to DockerHub
log_info "Logging into DockerHub..."
if [ -z "$DRY_RUN" ]; then
    docker login -u "${DOCKERHUB_USERNAME}"
    log_success "Logged in to DockerHub"
else
    log_info "Would login: docker login -u ${DOCKERHUB_USERNAME}"
fi
echo ""

# Push to DockerHub
log_info "Pushing image to DockerHub..."
if [ -z "$DRY_RUN" ]; then
    docker push "${FULL_IMAGE}"
    log_success "Image pushed successfully"
else
    log_info "Would push: docker push ${FULL_IMAGE}"
fi
echo ""

echo "================================================================================"
echo "                        BUILD AND PUSH COMPLETE"
echo "================================================================================"
echo "Image:     ${FULL_IMAGE}"
echo "Registry:  DockerHub"
echo ""
echo "Next Steps:"
echo "  1. ./provision-ec2.sh"
echo "  2. Deploy to EC2 using deploy-ec2.sh"
echo "================================================================================"
