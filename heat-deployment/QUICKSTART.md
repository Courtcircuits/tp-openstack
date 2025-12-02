# Quick Start Guide

## Prerequisites Check

```bash
# Install OpenStack CLI
pip install python-openstackclient python-heatclient

# Source your credentials
source openrc.sh

# Verify connection
openstack token issue

# Create SSH keypair if needed
openstack keypair create --public-key ~/.ssh/id_rsa.pub my-key
```

## Deploy in 3 Commands

```bash
# 1. Set configuration (optional)
export KEY_NAME="my-key"
export DB_PASSWORD="your_secure_password"

# 2. Deploy
./deploy.sh

# 3. Get the application URL
openstack stack output show todo-3tier-stack loadbalancer_url -f value -c output_value
```

## Post-Deployment

### Deploy Backend Code

```bash
# Get backend access (assign temporary floating IP)
TEMP_IP=$(openstack floating ip create public -f value -c floating_ip_address)
openstack server add floating ip todo-backend $TEMP_IP

# Package and deploy
tar -czf backend.tar.gz -C backend app main.py
scp backend.tar.gz ubuntu@$TEMP_IP:/tmp/
ssh ubuntu@$TEMP_IP 'cd /opt/todo-app && tar -xzf /tmp/backend.tar.gz && sudo systemctl start todo-backend'

# Cleanup
openstack server remove floating ip todo-backend $TEMP_IP
openstack floating ip delete $TEMP_IP
```

### Deploy Frontend

```bash
# Get load balancer IP
LB_IP=$(openstack stack output show todo-3tier-stack loadbalancer_public_ip -f value -c output_value)

# Update and deploy
sed "s|http://localhost:8000|http://$LB_IP|g" frontend/index.html > /tmp/index.html
scp /tmp/index.html ubuntu@$LB_IP:/tmp/
ssh ubuntu@$LB_IP 'sudo cp /tmp/index.html /var/www/todo-app/'
```

## Verify

```bash
# Get application URL
LB_IP=$(openstack stack output show todo-3tier-stack loadbalancer_public_ip -f value -c output_value)

# Test
curl http://$LB_IP/
```

## Cleanup

```bash
./undeploy.sh
```

## Troubleshooting

```bash
# Check stack status
openstack stack show todo-3tier-stack

# View failures
openstack stack failures list todo-3tier-stack

# Check resources
openstack stack resource list todo-3tier-stack

# View instance console
openstack console log show todo-backend
```

For detailed documentation, see [DEPLOYMENT.md](DEPLOYMENT.md)
