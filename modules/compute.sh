#!/bin/bash

get_latest_ami() {
    AMI_ID=$(aws ec2 describe-images --owners amazon --filters "Name=name,Values=amzn2-ami-hvm-*-x86_64-gp2" "Name=state,Values=available" --query 'Images | sort_by(@, &CreationDate) | [-1].ImageId' --output text --region $REGION)
    echo $AMI_ID
}

launch_instances() {
    local ami_id=$1
    local web_sg=$2
    local app_sg=$3
    local db_sg=$4
    local public_subnet_1=$5
    local public_subnet_2=$6
    local private_subnet_1=$7
    local private_subnet_2=$8
    
    WEB_INSTANCE_1=$(aws ec2 run-instances --image-id $ami_id --count 1 --instance-type $INSTANCE_TYPE --key-name $KEY_PAIR --security-group-ids $web_sg --subnet-id $public_subnet_1 --iam-instance-profile Name="$PROJECT-ec2-profile" --user-data file://userdata/web-userdata.sh --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-web-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Web}]" --query 'Instances[0].InstanceId' --output text --region $REGION)
    
    WEB_INSTANCE_2=$(aws ec2 run-instances --image-id $ami_id --count 1 --instance-type $INSTANCE_TYPE --key-name $KEY_PAIR --security-group-ids $web_sg --subnet-id $public_subnet_2 --iam-instance-profile Name="$PROJECT-ec2-profile" --user-data file://userdata/web-userdata.sh --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-web-2},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Web}]" --query 'Instances[0].InstanceId' --output text --region $REGION)
    
    APP_INSTANCE=$(aws ec2 run-instances --image-id $ami_id --count 1 --instance-type $INSTANCE_TYPE --key-name $KEY_PAIR --security-group-ids $app_sg --subnet-id $private_subnet_1 --iam-instance-profile Name="$PROJECT-ec2-profile" --user-data file://userdata/app-userdata.sh --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-app-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=App}]" --query 'Instances[0].InstanceId' --output text --region $REGION)
    
    DB_INSTANCE=$(aws ec2 run-instances --image-id $ami_id --count 1 --instance-type $INSTANCE_TYPE --key-name $KEY_PAIR --security-group-ids $db_sg --subnet-id $private_subnet_2 --iam-instance-profile Name="$PROJECT-ec2-profile" --user-data file://userdata/db-userdata.sh --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$PROJECT-db-1},{Key=Environment,Value=$ENVIRONMENT},{Key=Project,Value=$PROJECT},{Key=Tier,Value=Database}]" --query 'Instances[0].InstanceId' --output text --region $REGION)
    
    aws ec2 wait instance-running --instance-ids $WEB_INSTANCE_1 $WEB_INSTANCE_2 $APP_INSTANCE $DB_INSTANCE --region $REGION
    echo "$WEB_INSTANCE_1 $WEB_INSTANCE_2 $APP_INSTANCE $DB_INSTANCE"
}