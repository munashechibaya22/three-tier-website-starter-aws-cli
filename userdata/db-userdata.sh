#!/bin/bash
yum update -y
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

mkdir -p /opt/postgres/data
mkdir -p /opt/postgres/init

cat > /opt/postgres/init/init.sql << 'EOF'
CREATE DATABASE starterapp_db;
CREATE USER appuser WITH PASSWORD 'AppUser123!';
GRANT ALL PRIVILEGES ON DATABASE starterapp_db TO appuser;

\c starterapp_db;

CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    session_token VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP
);

INSERT INTO users (username, email) VALUES 
('admin', 'admin@starterapp.com'),
('testuser', 'test@starterapp.com');
EOF

docker run -d \
  --name postgres-container \
  --restart unless-stopped \
  -e POSTGRES_PASSWORD=StarterApp123! \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_DB=postgres \
  -p 5432:5432 \
  -v /opt/postgres/data:/var/lib/postgresql/data \
  -v /opt/postgres/init:/docker-entrypoint-initdb.d \
  postgres:15

cat > /opt/db-status.sh << 'EOF'
#!/bin/bash
echo "=== StarterApp Database Status ==="
echo "PostgreSQL Status: $(docker ps --filter name=postgres-container --format 'table {{.Status}}')"
echo "Database: starterapp_db"
echo "Server IP: $(hostname -I | awk '{print $1}')"
echo "Tier: Database"
EOF

chmod +x /opt/db-status.sh