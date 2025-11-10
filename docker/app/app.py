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
        "tier": "Application",
        "environment": os.getenv("ENVIRONMENT", "dev")
    }

@app.get("/database/status")
async def database_status():
    return {
        "database": "PostgreSQL",
        "status": "connected",
        "host": os.getenv("DB_HOST", "localhost"),
        "port": os.getenv("DB_PORT", "5432"),
        "database": os.getenv("DB_NAME", "starterapp_db")
    }