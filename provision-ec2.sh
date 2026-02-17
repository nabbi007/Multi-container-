#!/bin/bash



set -euo pipefail

# Configuration
REGION="eu-west-1"
INSTANCE_TYPE="t3.micro"
KEY_NAME="multi-container-key"
SECURITY_GROUP_NAME="multi-container-sg"
SSH_PORT="22"
APP_PORT="5000"
INGRESS_CIDR="0.0.0.0/0"
AMI_ID="ami-0d71ea30463e0ff8d"  # Amazon Linux 2 in eu-west-1
DRY_RUN=""

# Parse arguments
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN="--dry-run"
    echo "[DRY RUN MODE] No resources will be created"
    echo ""
fi

# Logging functions
log_info() { echo "[INFO] $1"; }
log_success() { echo "[SUCCESS] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

ensure_ingress_rule() {
    local group_id="$1"
    local port="$2"
    local cidr="$3"

    if [ -n "$DRY_RUN" ]; then
        log_info "Would ensure TCP ${port} is open to ${cidr} on ${group_id}"
        return 0
    fi

    local aws_output
    if ! aws_output=$(aws ec2 authorize-security-group-ingress \
        --group-id "$group_id" \
        --protocol tcp \
        --port "$port" \
        --cidr "$cidr" \
        --region "$REGION" 2>&1); then
        if echo "$aws_output" | grep -q "InvalidPermission.Duplicate"; then
            log_info "Ingress rule already exists: TCP ${port} from ${cidr}"
            return 0
        fi
        log_error "Failed to set ingress rule for TCP ${port}: ${aws_output}"
        exit 1
    fi

    log_success "Enabled ingress: TCP ${port} from ${cidr}"
}

# Validate AWS CLI
if ! command -v aws &> /dev/null; then
    log_error "AWS CLI not found. Please install it first."
    exit 1
fi

# Validate AWS credentials
if ! aws sts get-caller-identity &> /dev/null; then
    log_error "AWS credentials not configured. Run 'aws configure'"
    exit 1
fi

log_info "Starting EC2 provisioning in ${REGION}..."
echo ""

# Create Key Pair
log_info "Checking for existing key pair: ${KEY_NAME}"
if [ ! -f "${KEY_NAME}.pem" ]; then
    if [ -z "$DRY_RUN" ]; then
        aws ec2 create-key-pair \
            --key-name "$KEY_NAME" \
            --region "$REGION" \
            --query 'KeyMaterial' \
            --output text > "${KEY_NAME}.pem"
        chmod 400 "${KEY_NAME}.pem"
        log_success "Key pair created: ${KEY_NAME}.pem"
    else
        log_info "Would create key pair: ${KEY_NAME}.pem"
    fi
else
    log_info "Key pair already exists: ${KEY_NAME}.pem"
fi
echo ""

# Create Security Group
log_info "Checking for existing security group: ${SECURITY_GROUP_NAME}"
SG_ID=$(aws ec2 describe-security-groups \
    --region "$REGION" \
    --filters "Name=group-name,Values=$SECURITY_GROUP_NAME" \
    --query 'SecurityGroups[0].GroupId' \
    --output text 2>/dev/null || echo "None")

if [ "$SG_ID" == "None" ]; then
    if [ -z "$DRY_RUN" ]; then
        SG_ID=$(aws ec2 create-security-group \
            --group-name "$SECURITY_GROUP_NAME" \
            --description "Security group for multi-container app" \
            --region "$REGION" \
            --query 'GroupId' \
            --output text)
        
        log_success "Security group created: $SG_ID"
    else
        log_info "Would create security group: ${SECURITY_GROUP_NAME} (ports ${SSH_PORT}, ${APP_PORT})"
        SG_ID="sg-dryrun123"
    fi
else
    log_info "Security group already exists: $SG_ID"
fi

ensure_ingress_rule "$SG_ID" "$SSH_PORT" "$INGRESS_CIDR"
ensure_ingress_rule "$SG_ID" "$APP_PORT" "$INGRESS_CIDR"
echo ""

# Launch EC2 Instance
log_info "Launching EC2 instance: ${INSTANCE_TYPE}"
if [ -z "$DRY_RUN" ]; then
    INSTANCE_ID=$(aws ec2 run-instances \
        --image-id "$AMI_ID" \
        --instance-type "$INSTANCE_TYPE" \
        --key-name "$KEY_NAME" \
        --security-group-ids "$SG_ID" \
        --region "$REGION" \
        --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=multi-container-app}]" \
        --query 'Instances[0].InstanceId' \
        --output text)
    
    log_success "Instance launched: $INSTANCE_ID"
    log_info "Waiting for instance to be running..."
    
    aws ec2 wait instance-running \
        --instance-ids "$INSTANCE_ID" \
        --region "$REGION"
    
    PUBLIC_IP=$(aws ec2 describe-instances \
        --instance-ids "$INSTANCE_ID" \
        --region "$REGION" \
        --query 'Reservations[0].Instances[0].PublicIpAddress' \
        --output text)
    
    log_success "Instance is running"
else
    log_info "Would launch instance: ${INSTANCE_TYPE} with AMI ${AMI_ID}"
    INSTANCE_ID="i-dryrun123456"
    PUBLIC_IP="1.2.3.4"
fi
echo ""

# Output summary
echo "================================================================================"
echo "                        EC2 PROVISIONING COMPLETE"
echo "================================================================================"
echo "Instance ID:    $INSTANCE_ID"
echo "Public IP:      $PUBLIC_IP"
echo "Instance Type:  $INSTANCE_TYPE"
echo "Region:         $REGION"
echo "Key File:       ${KEY_NAME}.pem"
echo "Key Pair Name:  ${KEY_NAME}"
echo "Security Group: $SG_ID"
echo "App Access:     TCP ${APP_PORT} (${INGRESS_CIDR})"
echo ""
echo "SSH Command:"
echo "  ssh -i ${KEY_NAME}.pem ec2-user@${PUBLIC_IP}"
echo ""
echo "Next Steps:"
echo "  1. source ec2-details.txt"
echo "  2. scp -i ${KEY_NAME}.pem .env ec2-user@\${PUBLIC_IP}:~/"
echo "  3. scp -i ${KEY_NAME}.pem docker-compose.yml ec2-user@\${PUBLIC_IP}:~/"
echo "  4. scp -i ${KEY_NAME}.pem -r db secrets ec2-user@\${PUBLIC_IP}:~/"
echo "  5. scp -i ${KEY_NAME}.pem deploy-ec2.sh ec2-user@\${PUBLIC_IP}:~/"
echo "  6. ssh -i ${KEY_NAME}.pem ec2-user@\${PUBLIC_IP}"
echo "  7. chmod 600 ~/secrets/*.txt"
echo "================================================================================"

if [ -z "$DRY_RUN" ]; then
    cat > ec2-details.txt <<EOF
INSTANCE_ID=$INSTANCE_ID
PUBLIC_IP=$PUBLIC_IP
KEY_FILE=${KEY_NAME}.pem
KEY_PAIR_NAME=${KEY_NAME}
SECURITY_GROUP_ID=$SG_ID
SECURITY_GROUP_NAME=$SECURITY_GROUP_NAME
REGION=$REGION
EOF
    log_success "Instance details saved to ec2-details.txt"
fi
