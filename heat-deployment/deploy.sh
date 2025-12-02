#!/bin/bash
set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
STACK_NAME="todo-3tier-stack"
TEMPLATE_FILE="heat-templates/main.yaml"
KEY_NAME="${KEY_NAME:-tmradulesc}"
IMAGE="${IMAGE:-debian-13}"
FLAVOR="${FLAVOR:-m1.small}"
PUBLIC_NET="${PUBLIC_NET:-public}"
DB_PASSWORD="${DB_PASSWORD:-secure_password_123}"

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
    print_error "OpenStack CLI is not installed. Please install python-openstackclient"
    exit 1
fi

# Check if authenticated
if ! openstack token issue --insecure &> /dev/null; then
    print_error "Not authenticated to OpenStack. Please source your OpenStack RC file."
    exit 1
fi

print_info "Starting deployment of 3-tier TODO application..."

# Create the stack
print_info "Creating Heat stack: $STACK_NAME"
openstack stack create -t "$TEMPLATE_FILE" \
    --parameter key_name="$KEY_NAME" \
    --parameter image="$IMAGE" \
    --parameter flavor="$FLAVOR" \
    --parameter public_net="$PUBLIC_NET" \
    --parameter db_password="$DB_PASSWORD" \
    "$STACK_NAME" \
	--insecure

# Wait for stack creation
print_info "Waiting for stack creation to complete..."
timeout=600
elapsed=0
while [ $elapsed -lt $timeout ]; do
    status=$(openstack stack show "$STACK_NAME" -f value -c stack_status --insecure 2>/dev/null || echo "UNKNOWN")

    case "$status" in
        "CREATE_COMPLETE")
            print_info "Stack created successfully!"
            break
            ;;
        "CREATE_FAILED")
            print_error "Stack creation failed!"
            openstack stack show "$STACK_NAME" --insecure
            openstack stack failures list "$STACK_NAME" --insecure
            exit 1
            ;;
        "CREATE_IN_PROGRESS")
            echo -n "."
            sleep 10
            elapsed=$((elapsed + 10))
            ;;
        *)
            print_warning "Unknown status: $status"
            sleep 10
            elapsed=$((elapsed + 10))
            ;;
    esac
done
echo ""

if [ $elapsed -ge $timeout ]; then
    print_error "Stack creation timed out after $timeout seconds"
    exit 1
fi

# Get stack outputs
print_info "Retrieving stack information..."
LOADBALANCER_IP=$(openstack stack output show "$STACK_NAME" loadbalancer_public_ip -f value -c output_value --insecure)
BACKEND_IP=$(openstack stack output show "$STACK_NAME" backend_ip -f value -c output_value --insecure)
DATABASE_IP=$(openstack stack output show "$STACK_NAME" database_ip -f value -c output_value --insecure)

print_info "Deployment Information:"
echo "  Stack Name: $STACK_NAME"
echo "  Load Balancer (Public): $LOADBALANCER_IP"
echo "  Backend (Private): $BACKEND_IP"
echo "  Database (Private): $DATABASE_IP"
echo ""

# Deploy application code
print_info "Deploying application code..."

# Get the floating IP for SSH access
LOADBALANCER_FLOATING_IP="$LOADBALANCER_IP"

print_warning "Waiting for instances to be fully ready (60 seconds)..."
sleep 60

# Deploy backend code
print_info "Deploying backend application code..."
if [ -d "backend" ]; then
    # Create a tarball of backend code
    tar -czf /tmp/backend.tar.gz -C backend app main.py

    # Find backend instance floating IP (you may need to assign one temporarily)
    print_info "Backend code needs to be deployed to: $BACKEND_IP"
    print_warning "You may need to assign a temporary floating IP to the backend instance for deployment"
    print_warning "Run: openstack server add floating ip todo-backend <floating-ip>"

    # Commands to run after getting SSH access:
    echo ""
    print_info "After assigning floating IP, run these commands:"
    echo "  scp /tmp/backend.tar.gz debian@<backend-floating-ip>:/tmp/"
    echo "  ssh debian@<backend-floating-ip> 'cd /opt/todo-app && tar -xzf /tmp/backend.tar.gz'"
    echo "  ssh debian@<backend-floating-ip> 'sudo systemctl start todo-backend'"
    echo "  ssh debian@<backend-floating-ip> 'sudo systemctl enable todo-backend'"
fi

# Deploy frontend code
print_info "Deploying frontend application code..."
if [ -f "frontend/index.html" ]; then
    print_info "Frontend code needs to be deployed to load balancer: $LOADBALANCER_FLOATING_IP"

    echo ""
    print_info "Run these commands to deploy frontend:"
    echo "  scp frontend/index.html debian@$LOADBALANCER_FLOATING_IP:/tmp/"
    echo "  ssh debian@$LOADBALANCER_FLOATING_IP 'sudo cp /tmp/index.html /var/www/todo-app/'"

    # Update API URL in frontend
    print_info "Updating API URL in frontend..."
    echo "  ssh debian@$LOADBALANCER_FLOATING_IP 'sudo sed -i \"s|http://localhost:8000|http://$LOADBALANCER_FLOATING_IP|g\" /var/www/todo-app/index.html'"
fi

echo ""
print_info "Deployment script completed!"
print_info "Access your application at: http://$LOADBALANCER_FLOATING_IP"
print_warning "Remember to complete the manual deployment steps listed above."

echo ""
print_info "To view stack details: openstack stack show $STACK_NAME"
print_info "To delete stack: openstack stack delete $STACK_NAME"
