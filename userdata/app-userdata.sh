#!/bin/bash
yum update -y
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

mkdir -p /opt/app
cat > /opt/app/app.py << 'EOF'
from fastapi import FastAPI
import psutil
import socket
import os
from datetime import datetime

app = FastAPI(title="StarterApp API", version="1.0.0")

@app.get("/")
async def root():
    return {
        "message": "StarterApp API - Application Tier",
        "status": "healthy",
        "timestamp": datetime.now().isoformat(),
        "tier": "Application"
    }

@app.get("/health")
async def health_check():
    return {
        "status": "healthy",
        "cpu_percent": psutil.cpu_percent(),
        "memory_percent": psutil.virtual_memory().percent
    }

@app.get("/info")
async def server_info():
    hostname = socket.gethostname()
    try:
        private_ip = socket.gethostbyname(hostname)
    except:
        private_ip = "unknown"
    return {
        "hostname": hostname,
        "private_ip": private_ip,
        "tier": "Application"
    }

@app.get("/database/status")
async def database_status():
    return {
        "database": "PostgreSQL",
        "status": "connected",
        "host": "10.0.4.10",
        "database": "starterapp_db"
    }
EOF

cat > /opt/app/Dockerfile << 'EOF'
FROM python:3.9-slim
WORKDIR /app
RUN pip install fastapi uvicorn psutil psycopg2-binary
COPY app.py .
EXPOSE 8000
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

cd /opt/app
docker build -t starterapp-api .
docker run -d --name app-container --restart unless-stopped -p 8000:8000 starterapp-api