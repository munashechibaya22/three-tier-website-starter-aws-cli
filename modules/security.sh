#!/bin/bash

create_security_groups() {
    local vpc_id=$1
    
    ALB_SG_ID=$(aws ec2 create-security-group --group-name "$PROJECT-alb-sg" --description "ALB Security Group" --vpc-id $vpc_id --query 'GroupId' --output text --region $REGION)
    aws ec2 create-tags --resources $ALB_SG_ID --tags Key=Name,Value="$PROJECT-alb-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    WEB_SG_ID=$(aws ec2 create-security-group --group-name "$PROJECT-web-sg" --description "Web Security Group" --vpc-id $vpc_id --query 'GroupId' --output text --region $REGION)
    aws ec2 create-tags --resources $WEB_SG_ID --tags Key=Name,Value="$PROJECT-web-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    APP_SG_ID=$(aws ec2 create-security-group --group-name "$PROJECT-app-sg" --description "App Security Group" --vpc-id $vpc_id --query 'GroupId' --output text --region $REGION)
    aws ec2 create-tags --resources $APP_SG_ID --tags Key=Name,Value="$PROJECT-app-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    DB_SG_ID=$(aws ec2 create-security-group --group-name "$PROJECT-db-sg" --description "DB Security Group" --vpc-id $vpc_id --query 'GroupId' --output text --region $REGION)
    aws ec2 create-tags --resources $DB_SG_ID --tags Key=Name,Value="$PROJECT-db-sg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    echo "$ALB_SG_ID $WEB_SG_ID $APP_SG_ID $DB_SG_ID"
}

configure_security_rules() {
    local alb_sg=$1
    local web_sg=$2
    local app_sg=$3
    local db_sg=$4
    
    aws ec2 authorize-security-group-ingress --group-id $alb_sg --protocol tcp --port 80 --cidr 0.0.0.0/0 --region $REGION
    aws ec2 authorize-security-group-ingress --group-id $alb_sg --protocol tcp --port 443 --cidr 0.0.0.0/0 --region $REGION
    
    aws ec2 authorize-security-group-ingress --group-id $web_sg --protocol tcp --port 80 --source-group $alb_sg --region $REGION
    aws ec2 authorize-security-group-ingress --group-id $web_sg --protocol tcp --port 22 --cidr 10.0.0.0/16 --region $REGION
    
    aws ec2 authorize-security-group-ingress --group-id $app_sg --protocol tcp --port 8000 --source-group $web_sg --region $REGION
    aws ec2 authorize-security-group-ingress --group-id $app_sg --protocol tcp --port 22 --cidr 10.0.0.0/16 --region $REGION
    
    aws ec2 authorize-security-group-ingress --group-id $db_sg --protocol tcp --port 5432 --source-group $app_sg --region $REGION
    aws ec2 authorize-security-group-ingress --group-id $db_sg --protocol tcp --port 22 --cidr 10.0.0.0/16 --region $REGION
}

create_iam_role() {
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

    aws iam create-role --role-name "$PROJECT-ec2-role" --assume-role-policy-document file://trust-policy.json --region $REGION
    aws iam attach-role-policy --role-name "$PROJECT-ec2-role" --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore --region $REGION
    aws iam create-instance-profile --instance-profile-name "$PROJECT-ec2-profile" --region $REGION
    aws iam add-role-to-instance-profile --instance-profile-name "$PROJECT-ec2-profile" --role-name "$PROJECT-ec2-role" --region $REGION
    
    sleep 10
    rm -f trust-policy.json
}