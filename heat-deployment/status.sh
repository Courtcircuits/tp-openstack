#!/bin/bash

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
STACK_NAME="${1:-todo-3tier-stack}"

# Function to print colored messages
print_header() {
    echo -e "${BLUE}==================== $1 ====================${NC}"
}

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

# Stack status
print_header "Stack Status"
STACK_STATUS=$(openstack stack show "$STACK_NAME" -f value -c stack_status --insecure)
echo "Stack Name: $STACK_NAME"
echo "Status: $STACK_STATUS"

if [[ "$STACK_STATUS" == *"FAILED"* ]]; then
    print_error "Stack is in a failed state!"
    echo ""
    print_header "Stack Failures"
    openstack stack failures list "$STACK_NAME" --insecure
fi

# Stack outputs
print_header "Stack Outputs"
if openstack stack output list "$STACK_NAME" --insecure &> /dev/null; then
    LB_IP=$(openstack stack output show "$STACK_NAME" loadbalancer_public_ip -f value -c output_value --insecure 2>/dev/null || echo "N/A")
    BACKEND_IP=$(openstack stack output show "$STACK_NAME" backend_ip -f value -c output_value --insecure 2>/dev/null || echo "N/A")
    DATABASE_IP=$(openstack stack output show "$STACK_NAME" database_ip -f value -c output_value --insecure 2>/dev/null || echo "N/A")

    echo "Load Balancer Public IP: $LB_IP"
    echo "Backend Private IP: $BACKEND_IP"
    echo "Database Private IP: $DATABASE_IP"

    if [ "$LB_IP" != "N/A" ]; then
        echo ""
        print_info "Application URL: http://$LB_IP/"
        print_info "API Documentation: http://$LB_IP/docs"
    fi
else
    print_warning "Stack outputs not available yet."
fi

# Resources status
print_header "Resources Status"
openstack stack resource list "$STACK_NAME" -c resource_name -c resource_type -c resource_status --insecure

# Instance status
print_header "Instance Details"
for instance in todo-database todo-backend todo-loadbalancer; do
    if openstack server show "$instance" --insecure &> /dev/null; then
        STATUS=$(openstack server show "$instance" -f value -c status --insecure)
        IP=$(openstack server show "$instance" -f value -c addresses --insecure | cut -d'=' -f2 | cut -d',' -f1)
        echo "$instance: $STATUS ($IP)"
    fi
done

# Check if instances are reachable
if [ "$LB_IP" != "N/A" ]; then
    echo ""
    print_header "Connectivity Tests"

    # Test load balancer
    if timeout 5 curl -s -o /dev/null -w "%{http_code}" "http://$LB_IP/" | grep -q "200\|301\|302"; then
        print_info "Load balancer is responding"
    else
        print_warning "Load balancer is not responding on port 80"
    fi

    # Test if backend API is accessible through load balancer
    if timeout 5 curl -s "http://$LB_IP/todos" &> /dev/null; then
        print_info "Backend API is accessible"
    else
        print_warning "Backend API is not accessible through load balancer"
    fi
fi

# Recent events
print_header "Recent Stack Events (Last 10)"
openstack stack event list "$STACK_NAME" --limit 10 -c resource_name -c resource_status -c event_time --insecure

echo ""
print_info "For detailed logs, SSH to instances and check:"
echo "  Load Balancer: tail -f /var/log/nginx/error.log"
echo "  Backend: sudo journalctl -u todo-backend -f"
echo "  Database: tail -f /var/log/postgresql/postgresql-*.log"
