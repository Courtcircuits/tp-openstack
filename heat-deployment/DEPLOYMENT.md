# Heat Deployment Guide for 3-Tier TODO Application

This guide explains how to deploy the TODO application using OpenStack Heat orchestration.

## Architecture Overview

The deployment creates a 3-tier architecture:

1. **Load Balancer (Nginx)** - Public-facing server hosting the frontend and proxying API requests
2. **Backend (FastAPI)** - Python web server handling API requests
3. **Database (PostgreSQL)** - Database server storing todo items

## Network Architecture

- **Private Network**: 10.0.0.0/24
  - Database: 10.0.0.10
  - Backend: 10.0.0.20
  - Load Balancer: 10.0.0.30 (+ floating IP)
- **Router**: Connects private network to public network
- **Security Groups**: Configured per tier for minimal exposure

## Prerequisites

### 1. OpenStack Environment

Ensure you have access to an OpenStack cloud with:
- Nova (Compute)
- Neutron (Networking)
- Heat (Orchestration)

### 2. OpenStack CLI Tools

Install the OpenStack CLI:

```bash
pip install python-openstackclient python-heatclient
```

### 3. OpenStack Credentials

Source your OpenStack RC file:

```bash
source openrc.sh
```

Or set environment variables manually:

```bash
export OS_AUTH_URL=https://your-openstack-url:5000/v3
export OS_PROJECT_NAME=your-project
export OS_USERNAME=your-username
export OS_PASSWORD=your-password
export OS_USER_DOMAIN_NAME=Default
export OS_PROJECT_DOMAIN_NAME=Default
```

### 4. SSH Keypair

Create or import an SSH keypair:

```bash
# Generate a new keypair
ssh-keygen -t rsa -b 4096 -f ~/.ssh/openstack_key

# Import to OpenStack
openstack keypair create --public-key ~/.ssh/openstack_key.pub my-key
```

## Configuration

### Environment Variables

Set these environment variables before deployment (optional):

```bash
export KEY_NAME="my-key"              # Your OpenStack keypair name
export IMAGE="ubuntu-22.04"           # Ubuntu 22.04 image name
export FLAVOR="m1.small"              # Instance flavor
export PUBLIC_NET="public"            # Public network name
export DB_PASSWORD="secure_password_123"  # Database password
```

### Verify Available Resources

Check available resources in your OpenStack environment:

```bash
# List available images
openstack image list

# List available flavors
openstack flavor list

# List available networks
openstack network list

# List keypairs
openstack keypair list
```

## Deployment

### Quick Deployment

Use the provided deployment script:

```bash
./deploy.sh
```

### Manual Deployment

#### 1. Validate the Heat Template

```bash
openstack orchestration template validate -t heat-templates/main.yaml
```

#### 2. Create the Stack

```bash
openstack stack create -t heat-templates/main.yaml \
    --parameter key_name=my-key \
    --parameter image=ubuntu-22.04 \
    --parameter flavor=m1.small \
    --parameter public_net=public \
    --parameter db_password=secure_password_123 \
    todo-3tier-stack
```

#### 3. Monitor Stack Creation

```bash
# Watch stack status
openstack stack show todo-3tier-stack

# Stream events
openstack stack event list todo-3tier-stack --follow

# Check for failures
openstack stack failures list todo-3tier-stack
```

#### 4. Get Stack Outputs

Once the stack is CREATE_COMPLETE:

```bash
# Get all outputs
openstack stack output list todo-3tier-stack

# Get specific output
openstack stack output show todo-3tier-stack loadbalancer_public_ip
```

## Post-Deployment Steps

### 1. Deploy Backend Application Code

The Heat template creates the infrastructure and installs dependencies, but you need to deploy the application code:

```bash
# Get the backend instance IP
BACKEND_IP=$(openstack stack output show todo-3tier-stack backend_ip -f value -c output_value)

# You may need to assign a temporary floating IP to the backend instance
TEMP_FLOAT_IP=$(openstack floating ip create public -f value -c floating_ip_address)
openstack server add floating ip todo-backend $TEMP_FLOAT_IP

# Create backend tarball
tar -czf backend.tar.gz -C backend app main.py

# Copy to backend server
scp backend.tar.gz ubuntu@$TEMP_FLOAT_IP:/tmp/

# Deploy and start service
ssh ubuntu@$TEMP_FLOAT_IP << 'EOF'
cd /opt/todo-app
tar -xzf /tmp/backend.tar.gz
sudo systemctl start todo-backend
sudo systemctl enable todo-backend
sudo systemctl status todo-backend
EOF

# Remove temporary floating IP (optional)
openstack server remove floating ip todo-backend $TEMP_FLOAT_IP
openstack floating ip delete $TEMP_FLOAT_IP
```

### 2. Deploy Frontend Code

```bash
# Get load balancer public IP
LB_IP=$(openstack stack output show todo-3tier-stack loadbalancer_public_ip -f value -c output_value)

# Update API URL in frontend
sed "s|http://localhost:8000|http://$LB_IP|g" frontend/index.html > /tmp/index.html

# Copy to load balancer
scp /tmp/index.html ubuntu@$LB_IP:/tmp/

# Deploy frontend
ssh ubuntu@$LB_IP 'sudo cp /tmp/index.html /var/www/todo-app/'
```

### 3. Verify Deployment

```bash
# Check if backend is running
curl http://$BACKEND_IP:8000/ (from within private network)

# Check load balancer
curl http://$LB_IP/

# Check database connection
ssh ubuntu@$LB_IP
curl http://10.0.0.20:8000/todos
```

## Accessing the Application

Once deployed, access the application at:

```
http://<LOADBALANCER_PUBLIC_IP>/
```

API documentation is available at:

```
http://<LOADBALANCER_PUBLIC_IP>/docs
```

## Management Commands

### View Stack Details

```bash
# Show stack information
openstack stack show todo-3tier-stack

# List all resources
openstack stack resource list todo-3tier-stack

# Show specific resource
openstack stack resource show todo-3tier-stack database_instance

# View stack outputs
openstack stack output list todo-3tier-stack
```

### View Logs

```bash
# SSH to load balancer
ssh ubuntu@<LOADBALANCER_IP>

# Nginx logs
sudo tail -f /var/log/nginx/access.log
sudo tail -f /var/log/nginx/error.log

# SSH to backend
ssh ubuntu@<BACKEND_IP>

# Backend logs
sudo journalctl -u todo-backend -f

# SSH to database
ssh ubuntu@<DATABASE_IP>

# PostgreSQL logs
sudo tail -f /var/log/postgresql/postgresql-*.log
```

### Update Stack

To update the stack with modified parameters:

```bash
openstack stack update -t heat-templates/main.yaml \
    --parameter key_name=my-key \
    --parameter db_password=new_password \
    todo-3tier-stack
```

## Cleanup

### Using the Script

```bash
./undeploy.sh
```

### Manual Cleanup

```bash
# Delete the stack
openstack stack delete todo-3tier-stack --yes

# Monitor deletion
openstack stack show todo-3tier-stack

# Verify all resources are cleaned up
openstack server list
openstack network list
openstack floating ip list
```

## Troubleshooting

### Stack Creation Fails

Check the failures:

```bash
openstack stack failures list todo-3tier-stack
openstack stack event list todo-3tier-stack
```

Common issues:
- **Invalid keypair**: Ensure the keypair exists
- **Invalid image**: Check image name with `openstack image list`
- **Invalid flavor**: Check flavor name with `openstack flavor list`
- **Network issues**: Verify public network exists
- **Quota exceeded**: Check your project quotas

### Instance Not Accessible

```bash
# Check instance status
openstack server show todo-loadbalancer

# Check console log
openstack console log show todo-loadbalancer

# Check security groups
openstack security group rule list loadbalancer-secgroup
```

### Backend Not Responding

```bash
# SSH to backend instance
ssh ubuntu@<BACKEND_IP>

# Check if service is running
sudo systemctl status todo-backend

# Check logs
sudo journalctl -u todo-backend -n 50

# Check if port is listening
sudo netstat -tlnp | grep 8000

# Test database connection
psql -h 10.0.0.10 -U todouser -d todo_db
```

### Database Connection Issues

```bash
# SSH to database instance
ssh ubuntu@<DATABASE_IP>

# Check PostgreSQL status
sudo systemctl status postgresql

# Check if PostgreSQL is listening
sudo netstat -tlnp | grep 5432

# Check pg_hba.conf
sudo cat /etc/postgresql/*/main/pg_hba.conf

# Test local connection
sudo -u postgres psql -c "\l"
```

### Network Connectivity Issues

```bash
# Check if instances can reach each other
ssh ubuntu@<BACKEND_IP>
ping 10.0.0.10  # Database
ping 10.0.0.30  # Load balancer

# Check router
openstack router show todo-router

# Check port status
openstack port list --server todo-backend
```

## Architecture Diagram

```
                                    Internet
                                        |
                                        |
                               [Floating IP]
                                        |
                                        |
                               +------------------+
                               | Load Balancer    |
                               | (Nginx)          |
                               | 10.0.0.30        |
                               | - Frontend Host  |
                               | - API Proxy      |
                               +------------------+
                                        |
                                        |
                                   10.0.0.0/24
                                   Private Net
                                        |
                            +-----------+-----------+
                            |                       |
                   +-----------------+    +-------------------+
                   | Backend Server  |    | Database Server   |
                   | (FastAPI)       |    | (PostgreSQL)      |
                   | 10.0.0.20       |    | 10.0.0.10         |
                   | - Todo API      |----| - Todo Data       |
                   +-----------------+    +-------------------+
```

## Security Considerations

1. **Database Password**: Change the default database password in production
2. **SSH Keys**: Use secure SSH keys and never commit private keys
3. **Security Groups**: Review and adjust security group rules as needed
4. **HTTPS**: Consider adding SSL/TLS certificates for production
5. **Firewall**: The database is only accessible from the private network
6. **Updates**: Regularly update packages on all instances

## Customization

### Using Different Images

If you want to use a different OS image, update the user_data scripts accordingly:

```bash
# For CentOS/RHEL
# Replace apt-get with yum/dnf
# Adjust package names
# Modify systemd service paths
```

### Adding More Backend Instances

Modify the template to create multiple backend instances and update the nginx upstream configuration.

### Enabling HTTPS

1. Obtain SSL certificates
2. Update nginx configuration in the template
3. Open port 443 in security group

## Support

For issues related to:
- **Heat Templates**: Check OpenStack Heat documentation
- **Application Code**: Refer to backend/README.md
- **OpenStack CLI**: Check OpenStack client documentation

## References

- [OpenStack Heat Documentation](https://docs.openstack.org/heat/latest/)
- [Heat Template Guide](https://docs.openstack.org/heat/latest/template_guide/index.html)
- [OpenStack CLI Reference](https://docs.openstack.org/python-openstackclient/latest/)
