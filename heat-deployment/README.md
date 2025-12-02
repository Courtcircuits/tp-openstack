# Heat 3-tier Architecture Deployment

## Infrastructure Overview

This project deploys a complete 3-tier architecture on OpenStack using Heat orchestration:

- **Load Balancer** - Nginx reverse proxy serving frontend and proxying API requests
- **Web Server** - Python FastAPI backend handling TODO API operations
- **Database** - PostgreSQL database storing TODO items
- **Frontend** - Single-page HTML application hosted by Nginx

The architecture is fully automated using OpenStack Heat templates and deployment scripts.

## Quick Start

```bash
# 1. Install OpenStack CLI
pip install python-openstackclient python-heatclient

# 2. Authenticate to OpenStack
source openrc.sh

# 3. Deploy infrastructure
./deploy.sh

# 4. Deploy application code
./deploy-app.sh

# 5. Access your application
# URL will be displayed after deployment
```

See [QUICKSTART.md](QUICKSTART.md) for more details.

## Project Structure

```
.
├── heat-templates/
│   ├── main.yaml                    # Main Heat orchestration template
│   ├── parameters.yaml.example      # Example parameters file
│   └── README.md                    # Template documentation
├── backend/
│   └── app/                         # FastAPI application code
├── frontend/
│   └── index.html                   # Frontend application
├── deploy.sh                        # Infrastructure deployment script
├── deploy-app.sh                    # Application deployment script
├── undeploy.sh                      # Stack deletion script
├── status.sh                        # Check deployment status
├── DEPLOYMENT.md                    # Detailed deployment guide
└── QUICKSTART.md                    # Quick start guide
```

## Architecture

```
                    Internet
                        |
                [Floating IP]
                        |
            +-----------------------+
            |   Load Balancer       |
            |   (Nginx)             |
            |   10.0.0.30           |
            |   - Static Frontend   |
            |   - API Proxy         |
            +-----------------------+
                        |
                   10.0.0.0/24
                        |
          +-------------+-------------+
          |                           |
    +-----------+             +-------------+
    | Backend   |             | Database    |
    | (FastAPI) |------------>| (PostgreSQL)|
    | 10.0.0.20 |             | 10.0.0.10   |
    +-----------+             +-------------+
```

## Features

- Fully automated infrastructure provisioning
- Secure network isolation with private network
- Security groups configured per tier
- Floating IP for public access
- Automated service configuration
- Easy deployment and cleanup scripts

## Documentation

- [QUICKSTART.md](QUICKSTART.md) - Get started in 5 minutes
- [DEPLOYMENT.md](DEPLOYMENT.md) - Complete deployment guide with troubleshooting
- [heat-templates/README.md](heat-templates/README.md) - Heat template documentation

## Usage

### Deploy Infrastructure

```bash
# Basic deployment with defaults
./deploy.sh

# Custom configuration
export KEY_NAME="my-key"
export DB_PASSWORD="my_secure_password"
export FLAVOR="m1.medium"
./deploy.sh
```

### Deploy Application Code

```bash
./deploy-app.sh
```

### Check Status

```bash
./status.sh
```

### Access Application

```bash
# Get the application URL
openstack stack output show todo-3tier-stack loadbalancer_url -f value -c output_value
```

### Cleanup

```bash
./undeploy.sh
```

## Requirements

- OpenStack environment with Heat, Nova, and Neutron
- Python 3.8+
- OpenStack CLI tools (`python-openstackclient`, `python-heatclient`)
- SSH keypair registered in OpenStack
- Valid OpenStack credentials

## Configuration

Key parameters (set via environment variables or modify in scripts):

- `KEY_NAME` - Your SSH keypair name (default: my-key)
- `IMAGE` - OS image name (default: ubuntu-22.04)
- `FLAVOR` - Instance flavor (default: m1.small)
- `PUBLIC_NET` - Public network name (default: public)
- `DB_PASSWORD` - Database password (default: secure_password_123)

## Stack Resources

The Heat stack creates:

**Networking:**
- 1 Private network (10.0.0.0/24)
- 1 Subnet with DHCP
- 1 Router with external gateway
- 3 Security groups

**Compute:**
- 3 Instances (database, backend, load balancer)
- 3 Ports (one per instance)
- 1 Floating IP (for load balancer)

## Security

- Database accessible only from private network
- Backend accessible only from private network
- Load balancer is the only public-facing component
- Security groups enforce network isolation
- SSH access available for administration

## Troubleshooting

Check deployment status:
```bash
./status.sh
```

View stack events:
```bash
openstack stack event list todo-3tier-stack
```

Check for failures:
```bash
openstack stack failures list todo-3tier-stack
```

View instance console:
```bash
openstack console log show todo-backend
```

For detailed troubleshooting, see [DEPLOYMENT.md](DEPLOYMENT.md).

## Contributing

This is an educational/demonstration project for OpenStack Heat deployment.

## License

This project is provided as-is for educational purposes.
