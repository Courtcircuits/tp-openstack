#!/bin/bash
set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
STACK_NAME="${1:-todo-3tier-stack}"

# Function to print colored messages
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if OpenStack CLI is installed
if ! command -v openstack &> /dev/null; then
    print_error "OpenStack CLI is not installed."
    exit 1
fi

# Check if authenticated
if ! openstack token issue --insecure &> /dev/null; then
    print_error "Not authenticated to OpenStack."
    exit 1
fi

# Check if stack exists
if ! openstack stack show "$STACK_NAME" --insecure &> /dev/null; then
    print_error "Stack '$STACK_NAME' does not exist."
    exit 1
fi

print_info "Deploying application code to stack: $STACK_NAME"

# Get stack outputs
LB_IP=$(openstack stack output show "$STACK_NAME" loadbalancer_public_ip -f value -c output_value --insecure 2>/dev/null)
BACKEND_IP=$(openstack stack output show "$STACK_NAME" backend_ip -f value -c output_value --insecure 2>/dev/null)

if [ -z "$LB_IP" ] || [ -z "$BACKEND_IP" ]; then
    print_error "Could not retrieve stack outputs. Is the stack CREATE_COMPLETE?"
    exit 1
fi

print_info "Load Balancer IP: $LB_IP"
print_info "Backend IP: $BACKEND_IP"

# Deploy Backend
print_info "Deploying backend application..."


# Wait for SSH to be ready
print_info "Waiting for SSH to be ready on backend..."
sleep 10
MAX_RETRIES=30
RETRY=0
while ! ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 -J debian@"$LB_IP" debian@"$BACKEND_IP" "echo 'SSH ready'" &>/dev/null; do
    RETRY=$((RETRY + 1))
    if [ $RETRY -ge $MAX_RETRIES ]; then
        print_error "SSH connection timeout"
        exit 1
    fi
    echo -n "."
    sleep 5
done
echo ""

# Package backend code
print_info "Packaging backend application..."
tar -czf /tmp/backend-code.tar.gz -C backend app main.py alembic 2>/dev/null || \
    tar -czf /tmp/backend-code.tar.gz -C backend app

# Copy to backend
print_info "Copying backend code to server..."
scp -o StrictHostKeyChecking=no -oProxyJump=debian@"$LB_IP" /tmp/backend-code.tar.gz debian@"$BACKEND_IP":/tmp/

# Deploy and start backend service
print_info "Deploying backend application..."
ssh -J debian@$LB_IP debian@$BACKEND_IP << 'EOF'
set -e
cd /opt/todo-app
sudo tar -xzf /tmp/backend.tar.gz 2>/dev/null || sudo tar -xzf /tmp/backend-code.tar.gz
sudo systemctl start todo-backend || echo "Service start failed - may need to be configured"
sudo systemctl enable todo-backend || echo "Service enable failed"
sleep 2
sudo systemctl status todo-backend || echo "Service not running yet"
EOF

print_info "Backend deployment complete"

# Deploy Frontend
print_info "Deploying frontend application..."

if [ ! -f "frontend/index.html" ]; then
    print_warning "Frontend file not found at frontend/index.html"
else
    # Update API URL in frontend
    print_info "Updating API URL in frontend..."
    sed "s|http://localhost:8000|http://$LB_IP|g" frontend/index.html > /tmp/index.html

    # Wait for SSH on load balancer
    print_info "Waiting for SSH to be ready on load balancer..."
    sleep 5
    RETRY=0
    while ! ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 debian@"$LB_IP" "echo 'SSH ready'" &>/dev/null; do
        RETRY=$((RETRY + 1))
        if [ $RETRY -ge 20 ]; then
            print_error "SSH connection timeout to load balancer"
            exit 1
        fi
        echo -n "."
        sleep 5
    done
    echo ""

    # Copy to load balancer
    print_info "Copying frontend to load balancer..."
    scp -o StrictHostKeyChecking=no /tmp/index.html debian@"$LB_IP":/tmp/

    # Deploy frontend
    ssh -o StrictHostKeyChecking=no debian@"$LB_IP" << 'EOF'
sudo mkdir -p /var/www/todo-app
sudo cp /tmp/index.html /var/www/todo-app/
sudo chown -R www-data:www-data /var/www/todo-app
sudo systemctl reload nginx || sudo systemctl restart nginx
EOF

    print_info "Frontend deployment complete"
fi

# Clean up
rm -f /tmp/backend-code.tar.gz /tmp/index.html

print_info "Application deployment completed successfully!"
echo ""
print_info "Access your application at: http://$LB_IP/"
print_info "API documentation at: http://$LB_IP/docs"
echo ""
print_info "Testing connectivity..."
if curl -s -o /dev/null -w "%{http_code}" "http://$LB_IP/" | grep -q "200"; then
    print_info "Application is responding!"
else
    print_warning "Application may not be fully ready yet. Wait a minute and try again."
fi
