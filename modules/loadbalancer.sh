#!/bin/bash

create_alb() {
    local alb_sg=$1
    local public_subnet_1=$2
    local public_subnet_2=$3
    
    ALB_ARN=$(aws elbv2 create-load-balancer --name "$PROJECT-alb" --subnets $public_subnet_1 $public_subnet_2 --security-groups $alb_sg --tags Key=Name,Value="$PROJECT-alb" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --query 'LoadBalancers[0].LoadBalancerArn' --output text --region $REGION)
    
    ALB_DNS=$(aws elbv2 describe-load-balancers --load-balancer-arns $ALB_ARN --query 'LoadBalancers[0].DNSName' --output text --region $REGION)
    
    echo "$ALB_ARN $ALB_DNS"
}

create_target_group() {
    local vpc_id=$1
    local web_instance_1=$2
    local web_instance_2=$3
    
    TG_ARN=$(aws elbv2 create-target-group --name "$PROJECT-web-tg" --protocol HTTP --port 80 --vpc-id $vpc_id --health-check-path "/" --health-check-interval-seconds 30 --health-check-timeout-seconds 5 --healthy-threshold-count 2 --unhealthy-threshold-count 3 --tags Key=Name,Value="$PROJECT-web-tg" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --query 'TargetGroups[0].TargetGroupArn' --output text --region $REGION)
    
    aws elbv2 register-targets --target-group-arn $TG_ARN --targets Id=$web_instance_1 Id=$web_instance_2 --region $REGION
    
    echo $TG_ARN
}

create_listener() {
    local alb_arn=$1
    local tg_arn=$2
    
    aws elbv2 create-listener --load-balancer-arn $alb_arn --protocol HTTP --port 80 --default-actions Type=forward,TargetGroupArn=$tg_arn --region $REGION
}