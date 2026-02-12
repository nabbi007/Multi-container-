#!/bin/bash

################################################################################
# EC2 Cleanup Script
# 
# Description: Terminates EC2 instance and associated resources
# Usage: ./cleanup-ec2.sh [--force]
################################################################################

set -euo pipefail

REGION="eu-west-1"
DEFAULT_SECURITY_GROUP_NAME="multi-container-sg"
DEFAULT_KEY_PAIR_NAME="multi-container-key"
DEFAULT_KEY_FILE="multi-container-key.pem"
FORCE=""

# Parse arguments
if [[ "${1:-}" == "--force" ]]; then
    FORCE="true"
fi

# Logging functions
log_info() { echo "[INFO] $1"; }
log_success() { echo "[SUCCESS] $1"; }
log_error() { echo "[ERROR] $1" >&2; }
log_warn() { echo "[WARN] $1"; }

# Check for ec2-details.txt
if [ ! -f "ec2-details.txt" ]; then
    log_error "ec2-details.txt not found"
    log_info "Please provide instance details manually or run from project directory"
    exit 1
fi

source ec2-details.txt

if [ -z "${INSTANCE_ID:-}" ]; then
    log_error "INSTANCE_ID not found in ec2-details.txt"
    exit 1
fi

REGION="${REGION:-eu-west-1}"
SECURITY_GROUP_ID="${SECURITY_GROUP_ID:-}"
SECURITY_GROUP_NAME="${SECURITY_GROUP_NAME:-$DEFAULT_SECURITY_GROUP_NAME}"
KEY_PAIR_NAME="${KEY_PAIR_NAME:-$DEFAULT_KEY_PAIR_NAME}"
KEY_FILE="${KEY_FILE:-${KEY_NAME:-$DEFAULT_KEY_FILE}}"

instance_state=$(aws ec2 describe-instances \
    --instance-ids "${INSTANCE_ID}" \
    --region "${REGION}" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text 2>/dev/null || echo "not-found")

log_info "EC2 Cleanup Process"
echo "================================================================================"
echo "Instance ID: ${INSTANCE_ID}"
echo "Region:      ${REGION}"
echo "================================================================================"
echo ""

# Confirmation
if [ -z "$FORCE" ]; then
    log_warn "This will terminate the EC2 instance and all data will be lost!"
    read -p "Are you sure you want to continue? (yes/no): " confirm
    if [ "$confirm" != "yes" ]; then
        log_info "Cleanup cancelled"
        exit 0
    fi
fi

echo ""
log_info "Terminating EC2 instance: ${INSTANCE_ID}"
if [ "$instance_state" == "terminated" ] || [ "$instance_state" == "not-found" ]; then
    log_info "Instance already terminated or not found. Skipping termination."
else
    aws ec2 terminate-instances \
        --instance-ids "${INSTANCE_ID}" \
        --region "${REGION}" \
        --output text > /dev/null

    log_success "Termination initiated"
    log_info "Waiting for instance to terminate..."

    aws ec2 wait instance-terminated \
        --instance-ids "${INSTANCE_ID}" \
        --region "${REGION}"

    log_success "Instance terminated successfully"
fi
echo ""

log_info "Deleting security group..."
sg_deleted="false"
if [ -n "$SECURITY_GROUP_ID" ]; then
    if aws ec2 delete-security-group --group-id "${SECURITY_GROUP_ID}" --region "${REGION}" 2>/dev/null; then
        log_success "Security group deleted: ${SECURITY_GROUP_ID}"
        sg_deleted="true"
    else
        log_warn "Could not delete security group by ID (${SECURITY_GROUP_ID}); trying by name."
    fi
fi

if [ "$sg_deleted" != "true" ]; then
    if aws ec2 delete-security-group --group-name "${SECURITY_GROUP_NAME}" --region "${REGION}" 2>/dev/null; then
        log_success "Security group deleted: ${SECURITY_GROUP_NAME}"
    else
        log_warn "Security group not deleted (already removed or still attached): ${SECURITY_GROUP_NAME}"
    fi
fi
echo ""

log_info "Deleting key pair..."
if aws ec2 delete-key-pair --key-name "${KEY_PAIR_NAME}" --region "${REGION}" 2>/dev/null; then
    log_success "Key pair deleted in AWS: ${KEY_PAIR_NAME}"
else
    log_warn "Key pair not deleted in AWS (already removed or not found): ${KEY_PAIR_NAME}"
fi

if [ -f "${KEY_FILE}" ]; then
    rm -f "${KEY_FILE}"
    log_success "Local key file removed: ${KEY_FILE}"
else
    log_warn "Local key file not found: ${KEY_FILE}"
fi

rm -f ec2-details.txt
log_success "Removed local ec2-details.txt"
echo ""

echo "================================================================================"
echo "                        CLEANUP COMPLETE"
echo "================================================================================"
echo "Instance:       ${INSTANCE_ID}"
echo "Security Group: ${SECURITY_GROUP_ID:-$SECURITY_GROUP_NAME}"
echo "Key Pair:       ${KEY_PAIR_NAME}"
echo "Local Key File: ${KEY_FILE}"
echo "State:          Cleanup actions completed"
echo "================================================================================"
