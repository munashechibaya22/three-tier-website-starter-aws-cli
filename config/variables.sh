#!/bin/bash

export REGION="us-east-1"
export PROJECT="StarterApp"
export ENVIRONMENT="Dev"
export KEY_PAIR="starter-app-key"

export VPC_CIDR="10.0.0.0/16"
export PUBLIC_SUBNET_1_CIDR="10.0.1.0/24"
export PUBLIC_SUBNET_2_CIDR="10.0.2.0/24"
export PRIVATE_SUBNET_1_CIDR="10.0.3.0/24"
export PRIVATE_SUBNET_2_CIDR="10.0.4.0/24"

export INSTANCE_TYPE="t3.micro"
export DB_PASSWORD="StarterApp123!"
export DB_USER="appuser"
export DB_NAME="starterapp_db"