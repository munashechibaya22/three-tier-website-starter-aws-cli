#!/bin/bash
yum update -y
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

mkdir -p /etc/nginx/conf.d
cat > /etc/nginx/conf.d/default.conf << 'EOF'
upstream app_servers {
    server 10.0.3.10:8000;
}

server {
    listen 80;
    server_name _;
    
    location / {
        proxy_pass http://app_servers;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    location /health {
        return 200 "healthy\n";
        add_header Content-Type text/plain;
    }
}
EOF

docker run -d --name nginx-proxy --restart unless-stopped -p 80:80 -v /etc/nginx/conf.d:/etc/nginx/conf.d nginx:alpine