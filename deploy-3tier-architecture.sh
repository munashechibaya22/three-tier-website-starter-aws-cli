#!/bin/bash

set -e

source config/variables.sh
source modules/vpc.sh
source modules/security.sh
source modules/compute.sh
source modules/loadbalancer.sh

echo "=== Deploying 3-Tier Architecture ==="

echo "Creating VPC..."
VPC_ID=$(create_vpc)

echo "Creating Internet Gateway..."
IGW_ID=$(create_igw $VPC_ID)

echo "Creating Subnets..."
SUBNETS=$(create_subnets $VPC_ID)
read PUBLIC_SUBNET_1 PUBLIC_SUBNET_2 PRIVATE_SUBNET_1 PRIVATE_SUBNET_2 <<< "$SUBNETS"

echo "Creating NAT Gateway..."
NAT_GW_ID=$(create_nat_gateway $PUBLIC_SUBNET_1)

echo "Creating Route Tables..."
create_route_tables $VPC_ID $IGW_ID $NAT_GW_ID $PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2 $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2

echo "Creating Security Groups..."
SECURITY_GROUPS=$(create_security_groups $VPC_ID)
read ALB_SG_ID WEB_SG_ID APP_SG_ID DB_SG_ID <<< "$SECURITY_GROUPS"

echo "Configuring Security Rules..."
configure_security_rules $ALB_SG_ID $WEB_SG_ID $APP_SG_ID $DB_SG_ID

echo "Creating IAM Role..."
create_iam_role

echo "Getting AMI..."
AMI_ID=$(get_latest_ami)

echo "Launching Instances..."
INSTANCES=$(launch_instances $AMI_ID $WEB_SG_ID $APP_SG_ID $DB_SG_ID $PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2 $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2)
read WEB_INSTANCE_1 WEB_INSTANCE_2 APP_INSTANCE DB_INSTANCE <<< "$INSTANCES"

echo "Creating Load Balancer..."
ALB_INFO=$(create_alb $ALB_SG_ID $PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2)
read ALB_ARN ALB_DNS <<< "$ALB_INFO"

echo "Creating Target Group..."
TG_ARN=$(create_target_group $VPC_ID $WEB_INSTANCE_1 $WEB_INSTANCE_2)

echo "Creating Listener..."
create_listener $ALB_ARN $TG_ARN

echo "Getting Private IPs..."
APP_PRIVATE_IP=$(aws ec2 describe-instances --instance-ids $APP_INSTANCE --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text --region $REGION)
DB_PRIVATE_IP=$(aws ec2 describe-instances --instance-ids $DB_INSTANCE --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text --region $REGION)

echo "=== DEPLOYMENT COMPLETE ==="
echo "VPC ID: $VPC_ID"
echo "ALB DNS: $ALB_DNS"
echo "App IP: $APP_PRIVATE_IP"
echo "DB IP: $DB_PRIVATE_IP"
echo "Access: http://$ALB_DNS"_ID=$(aws ec2 create-security-group \
    --group-name "$PROJECT-app-sg" \
    --description "Security group for Application Servers" \
    --vpc-id $VPC_ID \
    --query 'GroupId' \
    --output text \
    --region $REGION)

aws ec2 create-tags \
    --resources $APP_SG_ID \
    --tags Key=Name,Value="$PROJECT-app-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT \
    --region $REGION

# Database Security Group
DB_SG_ID=$(aws ec2 create-security-group \
    --group-name "$PROJECT-db-sg" \
    --description "Security group for Database Servers" \
    --vpc-id $VPC_ID \
    --query 'GroupId' \
    --output text \
    --region $REGION)

aws ec2 create-tags \
    --resources $DB_SG_ID \
    --tags Key=Name,Value="$PROJECT-db-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT \
    --region $REGION

# 9. CONFIGURE SECURITY GROUP RULES
echo "Configuring Security Group Rules..."

# ALB Security Group Rules
aws ec2 authorize-security-group-ingress \
    --group-id $ALB_SG_ID \
    --protocol tcp \
    --port 80 \
    --cidr 0.0.0.0/0 \
    --region $REGION

aws ec2 authorize-security-group-ingress \
    --group-id $ALB_SG_ID \
    --protocol tcp \
    --port 443 \
    --cidr 0.0.0.0/0 \
    --region $REGION

# Web Server Security Group Rules
aws ec2 authorize-security-group-ingress \
    --group-id $WEB_SG_ID \
    --protocol tcp \
    --port 80 \
    --source-group $ALB_SG_ID \
    --region $REGION

aws ec2 authorize-security-group-ingress \
    --group-id $WEB_SG_ID \
    --protocol tcp \
    --port 22 \
    --cidr 10.0.0.0/16 \
    --region $REGION

# App Server Security Group Rules
aws ec2 authorize-security-group-ingress \
    --group-id $APP_SG_ID \
    --protocol tcp \
    --port 8000 \
    --source-group $WEB_SG_ID \
    --region $REGION

aws ec2 authorize-security-group-ingress \
    --group-id $APP_SG_ID \
    --protocol tcp \
    --port 22 \
    --cidr 10.0.0.0/16 \
    --region $REGION

# Database Security Group Rules
aws ec2 authorize-security-group-ingress \
    --group-id $DB_SG_ID \
    --protocol tcp \
    --port 3306 \
    --source-group $APP_SG_ID \
    --region $REGION

aws ec2 authorize-security-group-ingress \
    --group-id $DB_SG_ID \
    --protocol tcp \
    --port 22 \
    --cidr 10.0.0.0/16 \
    --region $REGION

# 10. CREATE IAM ROLE FOR EC2 INSTANCES
echo "Creating IAM Role..."

# Create trust policy
cat > trust-policy.json << EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": {
                "Service": "ec2.amazonaws.com"
            },
            "Action": "sts:AssumeRole"
        }
    ]
}
EOF

# Create IAM role
aws iam create-role \
    --role-name "$PROJECT-ec2-role" \
    --assume-role-policy-document file://trust-policy.json \
    --region $REGION

# Attach SSM managed policy
aws iam attach-role-policy \
    --role-name "$PROJECT-ec2-role" \
    --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore \
    --region $REGION

# Create instance profile
aws iam create-instance-profile \
    --instance-profile-name "$PROJECT-ec2-profile" \
    --region $REGION

# Add role to instance profile
aws iam add-role-to-instance-profile \
    --instance-profile-name "$PROJECT-ec2-profile" \
    --role-name "$PROJECT-ec2-role" \
    --region $REGION

# Wait for instance profile to be ready
sleep 10

# 11. GET LATEST AMAZON LINUX 2 AMI
echo "Getting latest AMI..."
AMI_ID=$(aws ec2 describe-images \
    --owners amazon \
    --filters "Name=name,Values=amzn2-ami-hvm-*-x86_64-gp2" "Name=state,Values=available" \
    --query 'Images | sort_by(@, &CreationDate) | [-1].ImageId' \
    --output text \
    --region $REGION)

# 12. LAUNCH EC2 INSTANCES
echo "Launching EC2 Instances..."

# Web Server 1
WEB_INSTANCE_1=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --count 1 \
    --instance-type t3.micro \
    --key-name $KEY_PAIR \
    --security-group-ids $WEB_SG_ID \
    --subnet-id $PUBLIC_SUBNET_1 \
    --iam-instance-profile Name="$PROJECT-ec2-profile" \
    --user-data file://web-userdata.sh \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-web-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Web}]" \
    --query 'Instances[0].InstanceId' \
    --output text \
    --region $REGION)

# Web Server 2
WEB_INSTANCE_2=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --count 1 \
    --instance-type t3.micro \
    --key-name $KEY_PAIR \
    --security-group-ids $WEB_SG_ID \
    --subnet-id $PUBLIC_SUBNET_2 \
    --iam-instance-profile Name="$PROJECT-ec2-profile" \
    --user-data file://web-userdata.sh \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-web-2},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Web}]" \
    --query 'Instances[0].InstanceId' \
    --output text \
    --region $REGION)

# App Server
APP_INSTANCE=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --count 1 \
    --instance-type t3.micro \
    --key-name $KEY_PAIR \
    --security-group-ids $APP_SG_ID \
    --subnet-id $PRIVATE_SUBNET_1 \
    --iam-instance-profile Name="$PROJECT-ec2-profile" \
    --user-data file://app-userdata.sh \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-app-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=App}]" \
    --query 'Instances[0].InstanceId' \
    --output text \
    --region $REGION)

# Database Server
DB_INSTANCE=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --count 1 \
    --instance-type t3.micro \
    --key-name $KEY_PAIR \
    --security-group-ids $DB_SG_ID \
    --subnet-id $PRIVATE_SUBNET_2 \
    --iam-instance-profile Name="$PROJECT-ec2-profile" \
    --user-data file://db-userdata.sh \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-db-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Database}]" \
    --query 'Instances[0].InstanceId' \
    --output text \
    --region $REGION)

echo "Waiting for instances to be running..."
aws ec2 wait instance-running --instance-ids $WEB_INSTANCE_1 $WEB_INSTANCE_2 $APP_INSTANCE $DB_INSTANCE --region $REGION

# 13. CREATE APPLICATION LOAD BALANCER
echo "Creating Application Load Balancer..."

ALB_ARN=$(aws elbv2 create-load-balancer \
    --name "$PROJECT-alb" \
    --subnets $PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2 \
    --security-groups $ALB_SG_ID \
    --tags Key=Name,Value="$PROJECT-alb" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT \
    --query 'LoadBalancers[0].LoadBalancerArn' \
    --output text \
    --region $REGION)

# Get ALB DNS name
ALB_DNS=$(aws elbv2 describe-load-balancers \
    --load-balancer-arns $ALB_ARN \
    --query 'LoadBalancers[0].DNSName' \
    --output text \
    --region $REGION)

# 14. CREATE TARGET GROUP
echo "Creating Target Group..."

TG_ARN=$(aws elbv2 create-target-group \
    --name "$PROJECT-web-tg" \
    --protocol HTTP \
    --port 80 \
    --vpc-id $VPC_ID \
    --health-check-path "/" \
    --health-check-interval-seconds 30 \
    --health-check-timeout-seconds 5 \
    --healthy-threshold-count 2 \
    --unhealthy-threshold-count 3 \
    --tags Key=Name,Value="$PROJECT-web-tg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text \
    --region $REGION)

# 15. REGISTER TARGETS
echo "Registering Targets..."

aws elbv2 register-targets \
    --target-group-arn $TG_ARN \
    --targets Id=$WEB_INSTANCE_1 Id=$WEB_INSTANCE_2 \
    --region $REGION

# 16. CREATE LISTENER
echo "Creating Listener..."

aws elbv2 create-listener \
    --load-balancer-arn $ALB_ARN \
    --protocol HTTP \
    --port 80 \
    --default-actions Type=forward,TargetGroupArn=$TG_ARN \
    --region $REGION

# 17. GET PRIVATE IPs
echo "Getting Private IPs..."

APP_PRIVATE_IP=$(aws ec2 describe-instances \
    --instance-ids $APP_INSTANCE \
    --query 'Reservations[0].Instances[0].PrivateIpAddress' \
    --output text \
    --region $REGION)

DB_PRIVATE_IP=$(aws ec2 describe-instances \
    --instance-ids $DB_INSTANCE \
    --query 'Reservations[0].Instances[0].PrivateIpAddress' \
    --output text \
    --region $REGION)

# Clean up temporary files
rm -f trust-policy.json

echo "=== DEPLOYMENT COMPLETE ==="
echo ""
echo "OUTPUTS:"
echo "========="
echo "VPC ID: $VPC_ID"
echo "Public Subnet 1 ID: $PUBLIC_SUBNET_1"
echo "Public Subnet 2 ID: $PUBLIC_SUBNET_2"
echo "Private Subnet 1 ID: $PRIVATE_SUBNET_1"
echo "Private Subnet 2 ID: $PRIVATE_SUBNET_2"
echo "ALB DNS Name: $ALB_DNS"
echo "App Server Private IP: $APP_PRIVATE_IP"
echo "Database Server Private IP: $DB_PRIVATE_IP"
echo "Web Instance 1 ID: $WEB_INSTANCE_1"
echo "Web Instance 2 ID: $WEB_INSTANCE_2"
echo "App Instance ID: $APP_INSTANCE"
echo "DB Instance ID: $DB_INSTANCE"
echo ""
echo "Access your application at: http://$ALB_DNS"