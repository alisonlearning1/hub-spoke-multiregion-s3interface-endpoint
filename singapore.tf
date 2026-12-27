#############################################################
# SINGAPORE  (ap-southeast-1)
# Hub 10.0.0.0/16 | Spoke1 10.1.0.0/16 | Spoke2 10.2.0.0/16
#############################################################

data "aws_availability_zones" "sg_available" {
  provider = aws.singapore
  state    = "available"
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

data "aws_ami" "sg_ubuntu" {
  provider    = aws.singapore
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

########################
# Hub VPC
########################

resource "aws_vpc" "sg_hub_vpc" {
  provider             = aws.singapore
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "sg-hub-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "sg_hub_private_subnet" {
  count             = 3
  provider          = aws.singapore
  vpc_id            = aws_vpc.sg_hub_vpc.id
  cidr_block        = cidrsubnet("10.0.0.0/16", 8, count.index + 1)
  availability_zone = data.aws_availability_zones.sg_available.names[count.index]

  tags = {
    Name = "sg-hub-private-subnet0${count.index + 1}-ap-southeast-1"
  }
}

resource "aws_route_table" "sg_hub_private_rtb" {
  count    = 3
  provider = aws.singapore
  vpc_id   = aws_vpc.sg_hub_vpc.id

  tags = {
    Name = "sg-hub-private-rtb0${count.index + 1}"
  }
}

resource "aws_route_table_association" "sg_hub_private" {
  count          = 3
  provider       = aws.singapore
  subnet_id      = aws_subnet.sg_hub_private_subnet[count.index].id
  route_table_id = aws_route_table.sg_hub_private_rtb[count.index].id
}

########################
# Spoke1
########################

resource "aws_vpc" "sg_spoke1_vpc" {
  provider             = aws.singapore
  cidr_block           = "10.1.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "sg-spoke1-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "sg_spoke1_private_subnet01" {
  provider          = aws.singapore
  vpc_id            = aws_vpc.sg_spoke1_vpc.id
  cidr_block        = cidrsubnet("10.1.0.0/16", 8, 1)
  availability_zone = data.aws_availability_zones.sg_available.names[0]

  tags = {
    Name = "sg-spoke1-private-subnet01-ap-southeast-1"
  }
}

resource "aws_route_table" "sg_spoke1_private_rtb" {
  provider = aws.singapore
  vpc_id   = aws_vpc.sg_spoke1_vpc.id

  tags = {
    Name = "sg-spoke1-private-rtb"
  }
}

resource "aws_route_table_association" "sg_spoke1_private_subnet01" {
  provider       = aws.singapore
  subnet_id      = aws_subnet.sg_spoke1_private_subnet01.id
  route_table_id = aws_route_table.sg_spoke1_private_rtb.id
}

########################
# Spoke2
########################

resource "aws_vpc" "sg_spoke2_vpc" {
  provider             = aws.singapore
  cidr_block           = "10.2.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "sg-spoke2-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "sg_spoke2_private_subnet01" {
  provider          = aws.singapore
  vpc_id            = aws_vpc.sg_spoke2_vpc.id
  cidr_block        = cidrsubnet("10.2.0.0/16", 8, 1)
  availability_zone = data.aws_availability_zones.sg_available.names[0]

  tags = {
    Name = "sg-spoke2-private-subnet01-ap-southeast-1"
  }
}

resource "aws_route_table" "sg_spoke2_private_rtb" {
  provider = aws.singapore
  vpc_id   = aws_vpc.sg_spoke2_vpc.id

  tags = {
    Name = "sg-spoke2-private-rtb"
  }
}

resource "aws_route_table_association" "sg_spoke2_private_subnet01" {
  provider       = aws.singapore
  subnet_id      = aws_subnet.sg_spoke2_private_subnet01.id
  route_table_id = aws_route_table.sg_spoke2_private_rtb.id
}

#############################################################
# IAM for Session Manager (IAM is global: names must be unique)
#############################################################

resource "aws_iam_role" "sg_session_manager_role" {
  provider = aws.singapore
  name     = "sg-hub-session-manager-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
      }
    ]
  })

  tags = {
    Name        = "sg-hub-session-manager-role"
    environment = "dev"
  }
}

resource "aws_iam_role_policy_attachment" "sg_session_manager_policy" {
  provider   = aws.singapore
  role       = aws_iam_role.sg_session_manager_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "sg_session_manager_profile" {
  provider = aws.singapore
  name     = "sg-hub-session-manager-profile"
  role     = aws_iam_role.sg_session_manager_role.name

  tags = {
    Name        = "sg-hub-profile"
    environment = "dev"
  }
}

#############################################################
# Security groups
#############################################################

resource "aws_security_group" "sg_vpc_endpoint_sg" {
  provider    = aws.singapore
  name        = "hub-sg-vpc-endpoint-sg"
  description = "Security group for VPC endpoints"
  vpc_id      = aws_vpc.sg_hub_vpc.id

  tags = {
    Name        = "sg-hub-vpc-endpoint-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "sg_endpoint_https_from_hub" {
  provider          = aws.singapore
  security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  cidr_ipv4         = "10.0.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from hub VPC"
}

resource "aws_vpc_security_group_ingress_rule" "sg_endpoint_https_from_spoke1" {
  provider          = aws.singapore
  security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  cidr_ipv4         = "10.1.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from spoke1 VPC"
}

resource "aws_vpc_security_group_ingress_rule" "sg_endpoint_https_from_spoke2" {
  provider          = aws.singapore
  security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  cidr_ipv4         = "10.2.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from spoke2 VPC"
}

resource "aws_vpc_security_group_egress_rule" "sg_endpoint_all_egress" {
  provider          = aws.singapore
  security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound traffic for VPC endpoint functionality"
}

###############################################
### For s3 sg from tokyo spoke1 & Seoul spoke1
##############################################

resource "aws_security_group" "hub_cross_region_s3_sg" {
  provider    = aws.singapore
  name        = "hub_cross_region_s3_sg"
  description = "Security group for S3 singapore"
  vpc_id      = aws_vpc.sg_hub_vpc.id

  tags = {
    Name        = "hub_cross_region_s3_sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "sg_s3_https_from_tokyo_spoke1" {
  provider          = aws.singapore
  security_group_id = aws_security_group.hub_cross_region_s3_sg.id
  cidr_ipv4         = "10.11.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from hub Singapore VPC to tokyo Spoke1"
}

resource "aws_vpc_security_group_ingress_rule" "sg_s3_https_from_seoul_spoke1" {
  provider          = aws.singapore
  security_group_id = aws_security_group.hub_cross_region_s3_sg.id
  cidr_ipv4         = "10.21.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from hub Singapore VPC to Seoul Spoke1"
}


########################
#For Different Acc:
########################

resource "aws_vpc_security_group_ingress_rule" "sg_s3_https_from_tokyo_diff_acc" {
  provider          = aws.singapore
  security_group_id = aws_security_group.hub_cross_region_s3_sg.id
  cidr_ipv4         = "10.13.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from hub Singapore VPC to tokyo diff acc"
}

################################
# For Hub outbound 
###############################

resource "aws_security_group" "sg_hub_sg" {
  provider    = aws.singapore
  name        = "hub-sg-sg"
  description = "Security group for hub access"
  vpc_id      = aws_vpc.sg_hub_vpc.id

  tags = {
    Name        = "hub-sg-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_egress_rule" "sg_hub_https_egress" {
  provider                     = aws.singapore
  security_group_id            = aws_security_group.sg_hub_sg.id
  referenced_security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for hub to VPC endpoints"
}

resource "aws_security_group" "sg_spoke1_sg" {
  provider    = aws.singapore
  name        = "spoke1-sg-sg"
  description = "Security group for spoke1 access"
  vpc_id      = aws_vpc.sg_spoke1_vpc.id

  tags = {
    Name        = "spoke1-sg-sg"
    environment = "dev"
  }
}

# SG reference works only because the hub<->spoke peering is same-region
resource "aws_vpc_security_group_egress_rule" "sg_spoke1_https_egress" {
  provider                     = aws.singapore
  security_group_id            = aws_security_group.sg_spoke1_sg.id
  referenced_security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for spoke1 to VPC endpoints"
}

resource "aws_security_group" "sg_spoke2_sg" {
  provider    = aws.singapore
  name        = "spoke2-sg-sg"
  description = "Security group for spoke2 access"
  vpc_id      = aws_vpc.sg_spoke2_vpc.id

  tags = {
    Name        = "spoke2-sg-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_egress_rule" "sg_spoke2_https_egress" {
  provider                     = aws.singapore
  security_group_id            = aws_security_group.sg_spoke2_sg.id
  referenced_security_group_id = aws_security_group.sg_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for spoke2 to VPC endpoints"
}

#############################################################
# VPC Endpoints in the hub
#############################################################

resource "aws_vpc_endpoint" "sg_ssm" {
  provider            = aws.singapore
  vpc_id              = aws_vpc.sg_hub_vpc.id
  service_name        = "com.amazonaws.ap-southeast-1.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.sg_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.sg_vpc_endpoint_sg.id]
  private_dns_enabled = false ### for end-points [s3,vpc-endpoints]

  tags = {
    Name        = "sg-hub-ssm-endpoint"
    environment = "dev"
  }
}

resource "aws_vpc_endpoint" "sg_ssm_messages" {
  provider            = aws.singapore
  vpc_id              = aws_vpc.sg_hub_vpc.id
  service_name        = "com.amazonaws.ap-southeast-1.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.sg_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.sg_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "sg-hub-ssm-messages-endpoint"
    environment = "dev"
  }
}

resource "aws_vpc_endpoint" "sg_ec2_messages" {
  provider            = aws.singapore
  vpc_id              = aws_vpc.sg_hub_vpc.id
  service_name        = "com.amazonaws.ap-southeast-1.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.sg_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.sg_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "sg-hub-ec2-messages-endpoint"
    environment = "dev"
  }
}

###############################################
### For s3 sg 
##############################################

resource "aws_vpc_endpoint" "sg_s3" {
  provider            = aws.singapore
  vpc_id              = aws_vpc.sg_hub_vpc.id
  service_name        = "com.amazonaws.ap-southeast-1.s3"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.sg_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.hub_cross_region_s3_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "sg-hub-s3-endpoint"
    environment = "dev"
  }
}

#############################################################
# Route 53 private hosted zones (hub + spoke1 + spoke2 for same region)
#############################################################

resource "aws_route53_zone" "sg_ssm" {
  provider = aws.singapore
  name     = "ssm.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "sg-hub-ssm-zone"
    environment = "dev"
  }
}

resource "aws_route53_zone" "sg_ssm_messages" {
  provider = aws.singapore
  name     = "ssmmessages.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "sg-hub-ssm-messages-zone"
    environment = "dev"
  }
}

resource "aws_route53_zone" "sg_ec2_messages" {
  provider = aws.singapore
  name     = "ec2messages.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "sg-hub-ec2-messages-zone"
    environment = "dev"
  }
}

resource "aws_route53_zone" "sg_s3" {
  provider = aws.singapore
  name     = "s3.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.sg_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "sg-hub-s3-zone"
    environment = "dev"
  }
}

###############################################
#Associate with SG and Toyko for S3
###############################################

resource "aws_route53_zone_association" "vpc_zone_association_s3_to_spoke1_tokyo" {
  zone_id  = aws_route53_zone.sg_s3.zone_id
  vpc_id   = aws_vpc.jp_spoke1_vpc.id
  provider = aws.tokyo
}

resource "aws_route53_zone_association" "vpc_zone_association_s3_to_spoke1_seoul" {
  zone_id  = aws_route53_zone.sg_s3.zone_id
  vpc_id   = aws_vpc.kr_spoke1_vpc.id
  provider = aws.seoul
}

#####################
# For records ssm
#####################

resource "aws_route53_record" "sg_ssm_endpoint" {
  provider = aws.singapore
  zone_id  = aws_route53_zone.sg_ssm.zone_id
  name     = "ssm.ap-southeast-1.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.sg_ssm.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.sg_ssm.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "sg_ssm_messages_endpoint" {
  provider = aws.singapore
  zone_id  = aws_route53_zone.sg_ssm_messages.zone_id
  name     = "ssmmessages.ap-southeast-1.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.sg_ssm_messages.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.sg_ssm_messages.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "sg_ec2_messages_endpoint" {
  provider = aws.singapore
  zone_id  = aws_route53_zone.sg_ec2_messages.zone_id
  name     = "ec2messages.ap-southeast-1.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.sg_ec2_messages.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.sg_ec2_messages.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "sg_s3_endpoint" {
  provider = aws.singapore
  zone_id  = aws_route53_zone.sg_s3.zone_id
  name     = "s3.ap-southeast-1.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.sg_s3.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.sg_s3.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}


#############################################################
# Same-region peering: hub <-> spoke1, hub <-> spoke2
#############################################################

resource "aws_vpc_peering_connection" "sg_hub_to_spoke1" {
  provider    = aws.singapore
  vpc_id      = aws_vpc.sg_hub_vpc.id
  peer_vpc_id = aws_vpc.sg_spoke1_vpc.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = { Name = "sg-hub-to-sg-spoke1" }
}

resource "aws_vpc_peering_connection" "sg_hub_to_spoke2" {
  provider    = aws.singapore
  vpc_id      = aws_vpc.sg_hub_vpc.id
  peer_vpc_id = aws_vpc.sg_spoke2_vpc.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = { Name = "sg-hub-to-sg-spoke2" }
}

resource "aws_route" "sg_hub_to_spoke1" {
  count                     = 3
  provider                  = aws.singapore
  route_table_id            = aws_route_table.sg_hub_private_rtb[count.index].id
  destination_cidr_block    = "10.1.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke1.id
}

resource "aws_route" "sg_hub_to_spoke2" {
  count                     = 3
  provider                  = aws.singapore
  route_table_id            = aws_route_table.sg_hub_private_rtb[count.index].id
  destination_cidr_block    = "10.2.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke2.id
}

resource "aws_route" "sg_spoke1_to_hub" {
  provider                  = aws.singapore
  route_table_id            = aws_route_table.sg_spoke1_private_rtb.id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke1.id
}

resource "aws_route" "sg_spoke2_to_hub" {
  provider                  = aws.singapore
  route_table_id            = aws_route_table.sg_spoke2_private_rtb.id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke2.id
}

#############################################################
# Spoke instances
#############################################################

resource "aws_instance" "sg_spoke1_private_instance" {
  provider               = aws.singapore
  ami                    = data.aws_ami.sg_ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.sg_spoke1_private_subnet01.id
  iam_instance_profile   = aws_iam_instance_profile.sg_session_manager_profile.name
  vpc_security_group_ids = [aws_security_group.sg_spoke1_sg.id]

  tags = {
    Name        = "sg-spoke1-private-instance"
    environment = "dev"
  }
}

resource "aws_instance" "sg_spoke2_private_instance" {
  provider               = aws.singapore
  ami                    = data.aws_ami.sg_ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.sg_spoke2_private_subnet01.id
  iam_instance_profile   = aws_iam_instance_profile.sg_session_manager_profile.name
  vpc_security_group_ids = [aws_security_group.sg_spoke2_sg.id]

  tags = {
    Name        = "sg-spoke2-private-instance"
    environment = "dev"
  }
}
