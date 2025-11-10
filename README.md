# Modular 3-Tier AWS Architecture with Docker

Production-grade 3-tier AWS architecture using modular design and Docker containers.

## Architecture

```
Internet → ALB → Nginx (Docker) → FastAPI (Docker) → PostgreSQL (Docker)
```

## Structure

```
├── config/
│   └── variables.sh          # Configuration
├── modules/
│   ├── vpc.sh                # VPC & Networking
│   ├── security.sh           # Security Groups & IAM
│   ├── compute.sh            # EC2 Instances
│   └── loadbalancer.sh       # ALB & Target Groups
├── userdata/
│   ├── web-userdata.sh       # Nginx + Docker
│   ├── app-userdata.sh       # FastAPI + Docker
│   └── db-userdata.sh        # PostgreSQL + Docker
├── docker/
│   ├── docker-compose.yml    # Local development
│   ├── nginx.conf            # Nginx configuration
│   └── app/                  # Application code
└── deploy-3tier-architecture.sh
```

## Quick Start

1. **Configure**:
   ```bash
   # Edit config/variables.sh
   export KEY_PAIR="your-key-pair-name"
   ```

2. **Deploy**:
   ```bash
   chmod +x *.sh
   ./deploy-3tier-architecture.sh
   ```

3. **Local Development**:
   ```bash
   cd docker
   docker-compose up -d
   ```

## Components

- **Web Tier**: Nginx reverse proxy (Docker)
- **App Tier**: FastAPI application (Docker)
- **Database Tier**: PostgreSQL 15 (Docker)
- **Load Balancer**: Application Load Balancer
- **Security**: Layered security groups + IAM roles

## Features

- Modular architecture
- Docker containerization
- Auto-scaling ready
- SSM access
- CloudWatch monitoring
- Production security

## Cleanup

```bash
./cleanup.sh
```