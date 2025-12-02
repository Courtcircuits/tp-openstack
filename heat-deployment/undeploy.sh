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
    print_error "OpenStack CLI is not installed. Please install python-openstackclient"
    exit 1
fi

# Check if authenticated
if ! openstack token issue --insecure &> /dev/null; then
    print_error "Not authenticated to OpenStack. Please source your OpenStack RC file."
    exit 1
fi

# Check if stack exists
if ! openstack stack show "$STACK_NAME" --insecure &> /dev/null; then
    print_error "Stack '$STACK_NAME' does not exist."
    exit 1
fi

print_warning "This will delete the stack: $STACK_NAME"
read -p "Are you sure you want to continue? (yes/no): " confirmation

if [ "$confirmation" != "yes" ]; then
    print_info "Deletion cancelled."
    exit 0
fi

print_info "Deleting stack: $STACK_NAME"
openstack stack delete "$STACK_NAME" --yes --insecure

# Wait for stack deletion
print_info "Waiting for stack deletion to complete..."
timeout=300
elapsed=0
while [ $elapsed -lt $timeout ]; do
    if ! openstack stack show "$STACK_NAME" --insecure &> /dev/null; then
        print_info "Stack deleted successfully!"
        exit 0
    fi

    echo -n "."
    sleep 5
    elapsed=$((elapsed + 5))
done
echo ""

print_error "Stack deletion timed out after $timeout seconds"
print_warning "Check stack status with: openstack stack show $STACK_NAME"
exit 1
