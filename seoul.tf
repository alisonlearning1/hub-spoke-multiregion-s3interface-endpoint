#############################################################
# SEOUL  (ap-northeast-2)
# Hub 10.20.0.0/16 | Spoke1 10.21.0.0/16 | Spoke2 10.22.0.0/16
#############################################################

data "aws_availability_zones" "kr_available" {
  provider = aws.seoul
  state    = "available"
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

data "aws_ami" "kr_ubuntu" {
  provider    = aws.seoul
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

resource "aws_vpc" "kr_hub_vpc" {
  provider             = aws.seoul
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "kr-hub-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "kr_hub_private_subnet" {
  count             = 3
  provider          = aws.seoul
  vpc_id            = aws_vpc.kr_hub_vpc.id
  cidr_block        = cidrsubnet("10.20.0.0/16", 8, count.index + 1)
  availability_zone = data.aws_availability_zones.kr_available.names[count.index]

  tags = {
    Name = "kr-hub-private-subnet0${count.index + 1}-ap-northeast-2"
  }
}

resource "aws_route_table" "kr_hub_private_rtb" {
  count    = 3
  provider = aws.seoul
  vpc_id   = aws_vpc.kr_hub_vpc.id

  tags = {
    Name = "kr-hub-private-rtb0${count.index + 1}"
  }
}

resource "aws_route_table_association" "kr_hub_private" {
  count          = 3
  provider       = aws.seoul
  subnet_id      = aws_subnet.kr_hub_private_subnet[count.index].id
  route_table_id = aws_route_table.kr_hub_private_rtb[count.index].id
}

########################
# Spoke1
########################

resource "aws_vpc" "kr_spoke1_vpc" {
  provider             = aws.seoul
  cidr_block           = "10.21.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "kr-spoke1-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "kr_spoke1_private_subnet01" {
  provider          = aws.seoul
  vpc_id            = aws_vpc.kr_spoke1_vpc.id
  cidr_block        = cidrsubnet("10.21.0.0/16", 8, 1)
  availability_zone = data.aws_availability_zones.kr_available.names[0]

  tags = {
    Name = "kr-spoke1-private-subnet01-ap-northeast-2"
  }
}

resource "aws_route_table" "kr_spoke1_private_rtb" {
  provider = aws.seoul
  vpc_id   = aws_vpc.kr_spoke1_vpc.id

  tags = {
    Name = "kr-spoke1-private-rtb"
  }
}

resource "aws_route_table_association" "kr_spoke1_private_subnet01" {
  provider       = aws.seoul
  subnet_id      = aws_subnet.kr_spoke1_private_subnet01.id
  route_table_id = aws_route_table.kr_spoke1_private_rtb.id
}

########################
# Spoke2
########################

resource "aws_vpc" "kr_spoke2_vpc" {
  provider             = aws.seoul
  cidr_block           = "10.22.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "kr-spoke2-vpc"
    environment = "dev"
  }
}

resource "aws_subnet" "kr_spoke2_private_subnet01" {
  provider          = aws.seoul
  vpc_id            = aws_vpc.kr_spoke2_vpc.id
  cidr_block        = cidrsubnet("10.22.0.0/16", 8, 1)
  availability_zone = data.aws_availability_zones.kr_available.names[0]

  tags = {
    Name = "kr-spoke2-private-subnet01-ap-northeast-2"
  }
}

resource "aws_route_table" "kr_spoke2_private_rtb" {
  provider = aws.seoul
  vpc_id   = aws_vpc.kr_spoke2_vpc.id

  tags = {
    Name = "kr-spoke2-private-rtb"
  }
}

resource "aws_route_table_association" "kr_spoke2_private_subnet01" {
  provider       = aws.seoul
  subnet_id      = aws_subnet.kr_spoke2_private_subnet01.id
  route_table_id = aws_route_table.kr_spoke2_private_rtb.id
}

#############################################################
# IAM for Session Manager (IAM is global: names must be unique)
#############################################################

resource "aws_iam_role" "kr_session_manager_role" {
  provider = aws.seoul
  name     = "kr-hub-session-manager-role"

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
    Name        = "kr-hub-session-manager-role"
    environment = "dev"
  }
}

resource "aws_iam_role_policy_attachment" "kr_session_manager_policy" {
  provider   = aws.seoul
  role       = aws_iam_role.kr_session_manager_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "kr_session_manager_profile" {
  provider = aws.seoul
  name     = "kr-hub-session-manager-profile"
  role     = aws_iam_role.kr_session_manager_role.name

  tags = {
    Name        = "kr-hub-profile"
    environment = "dev"
  }
}

#############################################################
# Security groups
#############################################################

resource "aws_security_group" "kr_vpc_endpoint_sg" {
  provider    = aws.seoul
  name        = "kr-hub-vpc-endpoint-sg"
  description = "Security group for VPC endpoints"
  vpc_id      = aws_vpc.kr_hub_vpc.id

  tags = {
    Name        = "kr-hub-vpc-endpoint-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "kr_endpoint_https_from_hub" {
  provider          = aws.seoul
  security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  cidr_ipv4         = "10.20.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from hub VPC"
}

resource "aws_vpc_security_group_ingress_rule" "kr_endpoint_https_from_spoke1" {
  provider          = aws.seoul
  security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  cidr_ipv4         = "10.21.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from spoke1 VPC"
}

resource "aws_vpc_security_group_ingress_rule" "kr_endpoint_https_from_spoke2" {
  provider          = aws.seoul
  security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  cidr_ipv4         = "10.22.0.0/16"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from spoke2 VPC"
}

resource "aws_vpc_security_group_egress_rule" "kr_endpoint_all_egress" {
  provider          = aws.seoul
  security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound traffic for VPC endpoint functionality"
}

resource "aws_security_group" "kr_hub_sg" {
  provider    = aws.seoul
  name        = "kr-hub-hub-sg"
  description = "Security group for hub access"
  vpc_id      = aws_vpc.kr_hub_vpc.id

  tags = {
    Name        = "kr-hub-hub-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_egress_rule" "kr_hub_https_egress" {
  provider                     = aws.seoul
  security_group_id            = aws_security_group.kr_hub_sg.id
  referenced_security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for hub to VPC endpoints"
}

resource "aws_security_group" "kr_spoke1_sg" {
  provider    = aws.seoul
  name        = "kr-spoke1-spoke1-sg"
  description = "Security group for spoke1 access"
  vpc_id      = aws_vpc.kr_spoke1_vpc.id

  tags = {
    Name        = "kr-spoke1-spoke1-sg"
    environment = "dev"
  }
}

# SG reference works only because the hub<->spoke peering is same-region
resource "aws_vpc_security_group_egress_rule" "kr_spoke1_https_egress" {
  provider                     = aws.seoul
  security_group_id            = aws_security_group.kr_spoke1_sg.id
  referenced_security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for spoke1 to VPC endpoints"
}

resource "aws_security_group" "kr_spoke2_sg" {
  provider    = aws.seoul
  name        = "kr-spoke2-spoke2-sg"
  description = "Security group for spoke2 access"
  vpc_id      = aws_vpc.kr_spoke2_vpc.id

  tags = {
    Name        = "kr-spoke2-spoke2-sg"
    environment = "dev"
  }
}

resource "aws_vpc_security_group_egress_rule" "kr_spoke2_https_egress" {
  provider                     = aws.seoul
  security_group_id            = aws_security_group.kr_spoke2_sg.id
  referenced_security_group_id = aws_security_group.kr_vpc_endpoint_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS outbound for spoke2 to VPC endpoints"
}

#############################################################
# VPC Endpoints in the hub
#############################################################

resource "aws_vpc_endpoint" "kr_ssm" {
  provider            = aws.seoul
  vpc_id              = aws_vpc.kr_hub_vpc.id
  service_name        = "com.amazonaws.ap-northeast-2.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.kr_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.kr_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "kr-hub-ssm-endpoint"
    environment = "dev"
  }
}

resource "aws_vpc_endpoint" "kr_ssm_messages" {
  provider            = aws.seoul
  vpc_id              = aws_vpc.kr_hub_vpc.id
  service_name        = "com.amazonaws.ap-northeast-2.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.kr_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.kr_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "kr-hub-ssm-messages-endpoint"
    environment = "dev"
  }
}

resource "aws_vpc_endpoint" "kr_ec2_messages" {
  provider            = aws.seoul
  vpc_id              = aws_vpc.kr_hub_vpc.id
  service_name        = "com.amazonaws.ap-northeast-2.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.kr_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.kr_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "kr-hub-ec2-messages-endpoint"
    environment = "dev"
  }
}

resource "aws_vpc_endpoint" "kr_s3" {
  provider            = aws.seoul
  vpc_id              = aws_vpc.kr_hub_vpc.id
  service_name        = "com.amazonaws.ap-northeast-2.s3"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.kr_hub_private_subnet[*].id
  security_group_ids  = [aws_security_group.kr_vpc_endpoint_sg.id]
  private_dns_enabled = false

  tags = {
    Name        = "kr-hub-s3-endpoint"
    environment = "dev"
  }
}

#############################################################
# Route 53 private hosted zones (hub + spoke1 + spoke2 of this region)
# Cross-region VPCs are attached in peering-cross-region.tf
#############################################################

resource "aws_route53_zone" "kr_ssm" {
  provider = aws.seoul
  name     = "ssm.ap-northeast-2.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.kr_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "kr-hub-ssm-zone"
    environment = "dev"
  }
}

resource "aws_route53_zone" "kr_ssm_messages" {
  provider = aws.seoul
  name     = "ssmmessages.ap-northeast-2.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.kr_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "kr-hub-ssm-messages-zone"
    environment = "dev"
  }
}

resource "aws_route53_zone" "kr_ec2_messages" {
  provider = aws.seoul
  name     = "ec2messages.ap-northeast-2.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.kr_hub_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke1_vpc.id
  }
  vpc {
    vpc_id = aws_vpc.kr_spoke2_vpc.id
  }

  lifecycle {
    ignore_changes = [vpc]
  }

  tags = {
    Name        = "kr-hub-ec2-messages-zone"
    environment = "dev"
  }
}

# resource "aws_route53_zone" "kr_s3" {
#   provider = aws.seoul
#   name     = "s3.ap-northeast-2.amazonaws.com"

#   vpc {
#     vpc_id = aws_vpc.kr_hub_vpc.id
#   }
#   vpc {
#     vpc_id = aws_vpc.kr_spoke1_vpc.id
#   }
#   vpc {
#     vpc_id = aws_vpc.kr_spoke2_vpc.id
#   }

#   lifecycle {
#     ignore_changes = [vpc]
#   }

#   tags = {
#     Name        = "kr-hub-s3-zone"
#     environment = "dev"
#   }
# }

resource "aws_route53_record" "kr_ssm_endpoint" {
  provider = aws.seoul
  zone_id  = aws_route53_zone.kr_ssm.zone_id
  name     = "ssm.ap-northeast-2.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.kr_ssm.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.kr_ssm.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "kr_ssm_messages_endpoint" {
  provider = aws.seoul
  zone_id  = aws_route53_zone.kr_ssm_messages.zone_id
  name     = "ssmmessages.ap-northeast-2.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.kr_ssm_messages.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.kr_ssm_messages.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "kr_ec2_messages_endpoint" {
  provider = aws.seoul
  zone_id  = aws_route53_zone.kr_ec2_messages.zone_id
  name     = "ec2messages.ap-northeast-2.amazonaws.com"
  type     = "A"

  alias {
    name                   = aws_vpc_endpoint.kr_ec2_messages.dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.kr_ec2_messages.dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}

# resource "aws_route53_record" "kr_s3_endpoint" {
#   provider = aws.seoul
#   zone_id  = aws_route53_zone.kr_s3.zone_id
#   name     = "s3.ap-northeast-2.amazonaws.com"
#   type     = "A"

#   alias {
#     name                   = aws_vpc_endpoint.kr_s3.dns_entry[0].dns_name
#     zone_id                = aws_vpc_endpoint.kr_s3.dns_entry[0].hosted_zone_id
#     evaluate_target_health = false
#   }
# }

#############################################################
# Same-region peering: hub <-> spoke1, hub <-> spoke2
#############################################################

resource "aws_vpc_peering_connection" "kr_hub_to_spoke1" {
  provider    = aws.seoul
  vpc_id      = aws_vpc.kr_hub_vpc.id
  peer_vpc_id = aws_vpc.kr_spoke1_vpc.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = { Name = "kr-hub-to-kr-spoke1" }
}

resource "aws_vpc_peering_connection" "kr_hub_to_spoke2" {
  provider    = aws.seoul
  vpc_id      = aws_vpc.kr_hub_vpc.id
  peer_vpc_id = aws_vpc.kr_spoke2_vpc.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = { Name = "kr-hub-to-kr-spoke2" }
}

resource "aws_route" "kr_hub_to_spoke1" {
  count                     = 3
  provider                  = aws.seoul
  route_table_id            = aws_route_table.kr_hub_private_rtb[count.index].id
  destination_cidr_block    = "10.21.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.kr_hub_to_spoke1.id
}

resource "aws_route" "kr_hub_to_spoke2" {
  count                     = 3
  provider                  = aws.seoul
  route_table_id            = aws_route_table.kr_hub_private_rtb[count.index].id
  destination_cidr_block    = "10.22.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.kr_hub_to_spoke2.id
}

resource "aws_route" "kr_spoke1_to_hub" {
  provider                  = aws.seoul
  route_table_id            = aws_route_table.kr_spoke1_private_rtb.id
  destination_cidr_block    = "10.20.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.kr_hub_to_spoke1.id
}

resource "aws_route" "kr_spoke2_to_hub" {
  provider                  = aws.seoul
  route_table_id            = aws_route_table.kr_spoke2_private_rtb.id
  destination_cidr_block    = "10.20.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.kr_hub_to_spoke2.id
}

#############################################################
# Spoke instances
#############################################################

resource "aws_instance" "kr_spoke1_private_instance" {
  provider               = aws.seoul
  ami                    = data.aws_ami.kr_ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.kr_spoke1_private_subnet01.id
  iam_instance_profile   = aws_iam_instance_profile.kr_session_manager_profile.name
  vpc_security_group_ids = [aws_security_group.kr_spoke1_sg.id]

  tags = {
    Name        = "kr-spoke1-private-instance"
    environment = "dev"
  }
}

resource "aws_instance" "kr_spoke2_private_instance" {
  provider               = aws.seoul
  ami                    = data.aws_ami.kr_ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.kr_spoke2_private_subnet01.id
  iam_instance_profile   = aws_iam_instance_profile.kr_session_manager_profile.name
  vpc_security_group_ids = [aws_security_group.kr_spoke2_sg.id]

  tags = {
    Name        = "kr-spoke2-private-instance"
    environment = "dev"
  }
}
