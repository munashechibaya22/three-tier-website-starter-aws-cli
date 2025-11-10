#!/bin/bash

create_vpc() {
    VPC_ID=$(aws ec2 create-vpc --cidr-block $VPC_CIDR --query 'Vpc.VpcId' --output text --region $REGION)
    aws ec2 create-tags --resources $VPC_ID --tags Key=Name,Value="$PROJECT-vpc" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    aws ec2 modify-vpc-attribute --vpc-id $VPC_ID --enable-dns-hostnames --region $REGION
    aws ec2 modify-vpc-attribute --vpc-id $VPC_ID --enable-dns-support --region $REGION
    echo $VPC_ID
}

create_igw() {
    local vpc_id=$1
    IGW_ID=$(aws ec2 create-internet-gateway --query 'InternetGateway.InternetGatewayId' --output text --region $REGION)
    aws ec2 create-tags --resources $IGW_ID --tags Key=Name,Value="$PROJECT-igw" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    aws ec2 attach-internet-gateway --vpc-id $vpc_id --internet-gateway-id $IGW_ID --region $REGION
    echo $IGW_ID
}

create_subnets() {
    local vpc_id=$1
    
    PUBLIC_SUBNET_1=$(aws ec2 create-subnet --vpc-id $vpc_id --cidr-block $PUBLIC_SUBNET_1_CIDR --availability-zone ${REGION}a --query 'Subnet.SubnetId' --output text --region $REGION)
    aws ec2 create-tags --resources $PUBLIC_SUBNET_1 --tags Key=Name,Value="$PROJECT-public-subnet-1" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT Key=Tier,Value=Web --region $REGION
    aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_1 --map-public-ip-on-launch --region $REGION
    
    PUBLIC_SUBNET_2=$(aws ec2 create-subnet --vpc-id $vpc_id --cidr-block $PUBLIC_SUBNET_2_CIDR --availability-zone ${REGION}b --query 'Subnet.SubnetId' --output text --region $REGION)
    aws ec2 create-tags --resources $PUBLIC_SUBNET_2 --tags Key=Name,Value="$PROJECT-public-subnet-2" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT Key=Tier,Value=Web --region $REGION
    aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_2 --map-public-ip-on-launch --region $REGION
    
    PRIVATE_SUBNET_1=$(aws ec2 create-subnet --vpc-id $vpc_id --cidr-block $PRIVATE_SUBNET_1_CIDR --availability-zone ${REGION}a --query 'Subnet.SubnetId' --output text --region $REGION)
    aws ec2 create-tags --resources $PRIVATE_SUBNET_1 --tags Key=Name,Value="$PROJECT-private-subnet-1" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT Key=Tier,Value=App --region $REGION
    
    PRIVATE_SUBNET_2=$(aws ec2 create-subnet --vpc-id $vpc_id --cidr-block $PRIVATE_SUBNET_2_CIDR --availability-zone ${REGION}b --query 'Subnet.SubnetId' --output text --region $REGION)
    aws ec2 create-tags --resources $PRIVATE_SUBNET_2 --tags Key=Name,Value="$PROJECT-private-subnet-2" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT Key=Tier,Value=Database --region $REGION
    
    echo "$PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2 $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2"
}

create_nat_gateway() {
    local public_subnet=$1
    
    EIP_ALLOC_ID=$(aws ec2 allocate-address --domain vpc --query 'AllocationId' --output text --region $REGION)
    aws ec2 create-tags --resources $EIP_ALLOC_ID --tags Key=Name,Value="$PROJECT-nat-eip" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    NAT_GW_ID=$(aws ec2 create-nat-gateway --subnet-id $public_subnet --allocation-id $EIP_ALLOC_ID --query 'NatGateway.NatGatewayId' --output text --region $REGION)
    aws ec2 create-tags --resources $NAT_GW_ID --tags Key=Name,Value="$PROJECT-nat-gateway" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    
    aws ec2 wait nat-gateway-available --nat-gateway-ids $NAT_GW_ID --region $REGION
    echo $NAT_GW_ID
}

create_route_tables() {
    local vpc_id=$1
    local igw_id=$2
    local nat_gw_id=$3
    local public_subnet_1=$4
    local public_subnet_2=$5
    local private_subnet_1=$6
    local private_subnet_2=$7
    
    PUBLIC_RT_ID=$(aws ec2 create-route-table --vpc-id $vpc_id --query 'RouteTable.RouteTableId' --output text --region $REGION)
    aws ec2 create-tags --resources $PUBLIC_RT_ID --tags Key=Name,Value="$PROJECT-public-rt" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    aws ec2 create-route --route-table-id $PUBLIC_RT_ID --destination-cidr-block 0.0.0.0/0 --gateway-id $igw_id --region $REGION
    
    PRIVATE_RT_ID=$(aws ec2 create-route-table --vpc-id $vpc_id --query 'RouteTable.RouteTableId' --output text --region $REGION)
    aws ec2 create-tags --resources $PRIVATE_RT_ID --tags Key=Name,Value="$PROJECT-private-rt" Key=Environment,Value=$ENVIRONMENT Key=Project,Value=$PROJECT --region $REGION
    aws ec2 create-route --route-table-id $PRIVATE_RT_ID --destination-cidr-block 0.0.0.0/0 --nat-gateway-id $nat_gw_id --region $REGION
    
    aws ec2 associate-route-table --subnet-id $public_subnet_1 --route-table-id $PUBLIC_RT_ID --region $REGION
    aws ec2 associate-route-table --subnet-id $public_subnet_2 --route-table-id $PUBLIC_RT_ID --region $REGION
    aws ec2 associate-route-table --subnet-id $private_subnet_1 --route-table-id $PRIVATE_RT_ID --region $REGION
    aws ec2 associate-route-table --subnet-id $private_subnet_2 --route-table-id $PRIVATE_RT_ID --region $REGION
}