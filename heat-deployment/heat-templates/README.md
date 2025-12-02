# Heat Templates

This directory contains OpenStack Heat templates for deploying the 3-tier TODO application.

## Files

- **main.yaml** - Main Heat orchestration template that defines the entire 3-tier architecture

## Architecture Components

The template creates:

### Network Infrastructure
- Private network (10.0.0.0/24)
- Subnet with DHCP
- Router connecting to public network
- Security groups for each tier

### Compute Instances
1. **Database Server** (10.0.0.10)
   - PostgreSQL database
   - Accessible only from private network
   - Pre-configured with todo database and user

2. **Backend Server** (10.0.0.20)
   - FastAPI application server
   - Python 3 with virtual environment
   - Configured to connect to database
   - Systemd service ready

3. **Load Balancer** (10.0.0.30 + Floating IP)
   - Nginx reverse proxy
   - Serves static frontend
   - Proxies API requests to backend
   - Public-facing with floating IP

## Usage

### Basic Deployment

```bash
openstack stack create -t main.yaml \
    --parameter key_name=my-key \
    --parameter image=ubuntu-22.04 \
    --parameter flavor=m1.small \
    --parameter public_net=public \
    --parameter db_password=your_password \
    todo-stack
```

### Using Parameters File

Copy `parameters.yaml.example` to `parameters.yaml` and customize:

```bash
cp parameters.yaml.example parameters.yaml
# Edit parameters.yaml

openstack stack create -t main.yaml \
    -e parameters.yaml \
    todo-stack
```

### Validation

Validate the template before deployment:

```bash
openstack orchestration template validate -t main.yaml
```

## Parameters

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| key_name | SSH keypair name | my-key | Yes |
| image | OS image name | ubuntu-22.04 | Yes |
| flavor | Instance flavor | m1.small | Yes |
| public_net | Public network | public | Yes |
| db_password | Database password | secure_password_123 | Yes |

## Outputs

The stack provides these outputs:

- **loadbalancer_public_ip** - Public IP of the load balancer
- **loadbalancer_url** - Full URL to access the application
- **backend_ip** - Private IP of backend server
- **database_ip** - Private IP of database server
- **network_id** - ID of the private network

Access outputs:

```bash
openstack stack output list todo-stack
openstack stack output show todo-stack loadbalancer_public_ip
```

## Security Groups

### Database Security Group
- Port 5432 (PostgreSQL) from 10.0.0.0/24
- Port 22 (SSH) from 0.0.0.0/0

### Backend Security Group
- Port 8000 (FastAPI) from 10.0.0.0/24
- Port 22 (SSH) from 0.0.0.0/0

### Load Balancer Security Group
- Port 80 (HTTP) from 0.0.0.0/0
- Port 443 (HTTPS) from 0.0.0.0/0
- Port 22 (SSH) from 0.0.0.0/0

## Customization

### Changing Instance Flavors

Modify the flavor parameter for different sizes:

```bash
--parameter flavor=m1.medium
```

### Multiple Backend Instances

To add more backend instances, modify the template to:
1. Create additional backend server resources
2. Update nginx upstream configuration
3. Adjust security group rules if needed

### Adding SSL/TLS

To enable HTTPS:
1. Obtain SSL certificates
2. Update nginx configuration in user_data
3. Security group already allows port 443

## Troubleshooting

### Template Validation Errors

```bash
# Check template syntax
openstack orchestration template validate -t main.yaml

# Common issues:
# - Invalid YAML syntax
# - Unknown resource types
# - Invalid parameter references
```

### Stack Creation Failures

```bash
# View failures
openstack stack failures list todo-stack

# Check events
openstack stack event list todo-stack

# Common issues:
# - Keypair doesn't exist
# - Image not found
# - Insufficient quota
# - Network not available
```

### Resource Issues

```bash
# List all resources
openstack stack resource list todo-stack

# Show specific resource
openstack stack resource show todo-stack database_instance

# View resource metadata
openstack stack resource metadata todo-stack database_instance
```

## Template Structure

```yaml
heat_template_version: 2021-04-16

parameters:
  # Input parameters

resources:
  # Network resources
  - private_net
  - private_subnet
  - router
  - router_interface

  # Security groups
  - database_secgroup
  - backend_secgroup
  - loadbalancer_secgroup

  # Instances
  - database_instance (+ port)
  - backend_instance (+ port)
  - loadbalancer_instance (+ port + floating_ip)

outputs:
  # Stack outputs
```

## Best Practices

1. **Always validate** templates before deployment
2. **Use parameters files** for different environments
3. **Keep secrets secure** - never commit passwords
4. **Test in stages** - validate → create → test
5. **Monitor events** during stack creation
6. **Clean up** failed stacks to avoid resource leaks

## Related Files

- `../deploy.sh` - Automated deployment script
- `../undeploy.sh` - Stack deletion script
- `../status.sh` - Check stack status
- `../DEPLOYMENT.md` - Full deployment guide
- `../QUICKSTART.md` - Quick start guide

## References

- [Heat Template Guide](https://docs.openstack.org/heat/latest/template_guide/)
- [Resource Types](https://docs.openstack.org/heat/latest/template_guide/openstack.html)
- [HOT Specification](https://docs.openstack.org/heat/latest/template_guide/hot_spec.html)
