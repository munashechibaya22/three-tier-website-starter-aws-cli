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