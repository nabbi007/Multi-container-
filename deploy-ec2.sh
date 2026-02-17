#!/bin/bash

set -euo pipefail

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

DB_PASSWORD_FILE_PATH="${DB_PASSWORD_FILE_PATH:-./secrets/db_password.txt}"
DB_ROOT_PASSWORD_FILE_PATH="${DB_ROOT_PASSWORD_FILE_PATH:-./secrets/db_root_password.txt}"

if [ ! -f "$DB_PASSWORD_FILE_PATH" ]; then
    log_error "Database password file not found: ${DB_PASSWORD_FILE_PATH}"
    exit 1
fi

if [ ! -f "$DB_ROOT_PASSWORD_FILE_PATH" ]; then
    log_error "Database root password file not found: ${DB_ROOT_PASSWORD_FILE_PATH}"
    exit 1
fi

log_info "Starting EC2 deployment..."
echo ""

# Install Docker
log_info "Installing Docker..."
sudo yum update -y
sudo yum install docker -y
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -a -G docker ec2-user
log_success "Docker installed"
echo ""

# Install Docker Compose
log_info "Installing Docker Compose..."
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
    -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose
log_success "Docker Compose installed"
echo ""

# Verify installations
log_info "Verifying installations..."
docker --version
docker-compose --version
echo ""

# Pull image
log_info "Pulling Docker image from DockerHub..."
docker pull "${DOCKERHUB_USERNAME}/multi-container-flask:latest"
log_success "Image pulled"
echo ""

# Start application
log_info "Starting application with Docker Compose..."
docker-compose up -d
log_success "Application started"
echo ""

# Wait for services
log_info "Waiting for services to be healthy..."
sleep 15
echo ""

# Show status
log_info "Container status:"
docker-compose ps
echo ""

echo "================================================================================"
echo "                        DEPLOYMENT COMPLETE"
echo "================================================================================"
echo "Application is running on port 5000"
echo ""
echo "Test endpoints:"
echo "  curl http://localhost:5000"
echo "  curl http://localhost:5000/health"
echo "  curl http://localhost:5000/users"
echo ""
echo "View logs:"
echo "  docker-compose logs -f"
echo "================================================================================"
