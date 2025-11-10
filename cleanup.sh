#!/bin/bash

set -e

source config/variables.sh

echo "=== CLEANING UP 3-TIER ARCHITECTURE ==="
read -p "Delete all resources? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Cleanup cancelled."
    exit 0
fi

VPC_ID=$(aws ec2 describe-vpcs --filters "Name=tag:Project,Values=$PROJECT" --query 'Vpcs[0].VpcId' --output text --region $REGION 2>/dev/null || echo "None")

if [ "$VPC_ID" = "None" ] || [ "$VPC_ID" = "null" ]; then
    echo "No resources found"
    exit 0
fi

ALB_ARN=$(aws elbv2 describe-load-balancers --names "$PROJECT-alb" --query 'LoadBalancers[0].LoadBalancerArn' --output text --region $REGION 2>/dev/null || echo "None")
if [ "$ALB_ARN" != "None" ] && [ "$ALB_ARN" != "null" ]; then
    aws elbv2 delete-load-balancer --load-balancer-arn $ALB_ARN --region $REGION
    aws elbv2 wait load-balancer-not-exists --load-balancer-arns $ALB_ARN --region $REGION
fi

TG_ARN=$(aws elbv2 describe-target-groups --names "$PROJECT-web-tg" --query 'TargetGroups[0].TargetGroupArn' --output text --region $REGION 2>/dev/null || echo "None")
if [ "$TG_ARN" != "None" ] && [ "$TG_ARN" != "null" ]; then
    aws elbv2 delete-target-group --target-group-arn $TG_ARN --region $REGION
fi

INSTANCE_IDS=$(aws ec2 describe-instances --filters "Name=tag:Project,Values=$PROJECT" "Name=instance-state-name,Values=running,stopped,stopping" --query 'Reservations[].Instances[].InstanceId' --output text --region $REGION)
if [ -n "$INSTANCE_IDS" ] && [ "$INSTANCE_IDS" != "None" ]; then
    aws ec2 terminate-instances --instance-ids $INSTANCE_IDS --region $REGION
    aws ec2 wait instance-terminated --instance-ids $INSTANCE_IDS --region $REGION
fi

NAT_GW_ID=$(aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$VPC_ID" "Name=state,Values=available" --query 'NatGateways[0].NatGatewayId' --output text --region $REGION 2>/dev/null || echo "None")
if [ "$NAT_GW_ID" != "None" ] && [ "$NAT_GW_ID" != "null" ]; then
    aws ec2 delete-nat-gateway --nat-gateway-id $NAT_GW_ID --region $REGION
    aws ec2 wait nat-gateway-deleted --nat-gateway-ids $NAT_GW_ID --region $REGION
fi

EIP_ALLOC_ID=$(aws ec2 describe-addresses --filters "Name=tag:Project,Values=$PROJECT" --query 'Addresses[0].AllocationId' --output text --region $REGION 2>/dev/null || echo "None")
if [ "$EIP_ALLOC_ID" != "None" ] && [ "$EIP_ALLOC_ID" != "null" ]; then
    aws ec2 release-address --allocation-id $EIP_ALLOC_ID --region $REGION
fi

SG_IDS=$(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=$PROJECT" --query 'SecurityGroups[].GroupId' --output text --region $REGION)
for SG_ID in $SG_IDS; do
    if [ "$SG_ID" != "None" ] && [ "$SG_ID" != "null" ]; then
        aws ec2 delete-security-group --group-id $SG_ID --region $REGION 2>/dev/null || true
    fi
done

RT_IDS=$(aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=$PROJECT" --query 'RouteTables[].RouteTableId' --output text --region $REGION)
for RT_ID in $RT_IDS; do
    if [ "$RT_ID" != "None" ] && [ "$RT_ID" != "null" ]; then
        aws ec2 delete-route-table --route-table-id $RT_ID --region $REGION 2>/dev/null || true
    fi
done

SUBNET_IDS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[].SubnetId' --output text --region $REGION)
for SUBNET_ID in $SUBNET_IDS; do
    if [ "$SUBNET_ID" != "None" ] && [ "$SUBNET_ID" != "null" ]; then
        aws ec2 delete-subnet --subnet-id $SUBNET_ID --region $REGION
    fi
done

IGW_ID=$(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query 'InternetGateways[0].InternetGatewayId' --output text --region $REGION 2>/dev/null || echo "None")
if [ "$IGW_ID" != "None" ] && [ "$IGW_ID" != "null" ]; then
    aws ec2 detach-internet-gateway --internet-gateway-id $IGW_ID --vpc-id $VPC_ID --region $REGION
    aws ec2 delete-internet-gateway --internet-gateway-id $IGW_ID --region $REGION
fi

aws ec2 delete-vpc --vpc-id $VPC_ID --region $REGION

aws iam remove-role-from-instance-profile --instance-profile-name "$PROJECT-ec2-profile" --role-name "$PROJECT-ec2-role" --region $REGION 2>/dev/null || true
aws iam delete-instance-profile --instance-profile-name "$PROJECT-ec2-profile" --region $REGION 2>/dev/null || true
aws iam detach-role-policy --role-name "$PROJECT-ec2-role" --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore --region $REGION 2>/dev/null || true
aws iam delete-role --role-name "$PROJECT-ec2-role" --region $REGION 2>/dev/null || true

echo "=== CLEANUP COMPLETE ==="