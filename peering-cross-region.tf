#############################################################
# Handy lookups per region
#############################################################

locals {
  sg = {
    hub_vpc_id            = aws_vpc.sg_hub_vpc.id
    hub_vpc_cidr          = aws_vpc.sg_hub_vpc.cidr_block
    hub_private_rtb_ids   = aws_route_table.sg_hub_private_rtb[*].id
    hub_endpoint_sg_id    = aws_security_group.sg_vpc_endpoint_sg.id
    s3_zone_id            = aws_route53_zone.sg_s3.zone_id
    spoke1_vpc_id         = aws_vpc.sg_spoke1_vpc.id
    spoke1_vpc_cidr       = aws_vpc.sg_spoke1_vpc.cidr_block
    spoke1_private_rtb_id = aws_route_table.sg_spoke1_private_rtb.id
    spoke1_sg_id          = aws_security_group.sg_spoke1_sg.id
  }
  tk = {
    hub_vpc_id          = aws_vpc.jp_hub_vpc.id
    hub_vpc_cidr        = aws_vpc.jp_hub_vpc.cidr_block
    hub_private_rtb_ids = aws_route_table.jp_hub_private_rtb[*].id
    hub_endpoint_sg_id  = aws_security_group.jp_vpc_endpoint_sg.id
    #s3_zone_id            = aws_route53_zone.jp_s3.zone_id
    spoke1_vpc_id         = aws_vpc.jp_spoke1_vpc.id
    spoke1_vpc_cidr       = aws_vpc.jp_spoke1_vpc.cidr_block
    spoke1_private_rtb_id = aws_route_table.jp_spoke1_private_rtb.id
    spoke1_sg_id          = aws_security_group.jp_spoke1_sg.id
  }

  se = {
    hub_vpc_id          = aws_vpc.kr_hub_vpc.id
    hub_vpc_cidr        = aws_vpc.kr_hub_vpc.cidr_block
    hub_private_rtb_ids = aws_route_table.kr_hub_private_rtb[*].id
    hub_endpoint_sg_id  = aws_security_group.kr_vpc_endpoint_sg.id
    #s3_zone_id            = aws_route53_zone.kr_s3.zone_id
    spoke1_vpc_id         = aws_vpc.kr_spoke1_vpc.id
    spoke1_vpc_cidr       = aws_vpc.kr_spoke1_vpc.cidr_block
    spoke1_private_rtb_id = aws_route_table.kr_spoke1_private_rtb.id
    spoke1_sg_id          = aws_security_group.kr_spoke1_sg.id
  }
}

#############################################################
# Peering 1: Singapore HUB (requester) <-> tokyo SPOKE1 (accepter)
#############################################################
resource "aws_vpc_peering_connection" "sg_hub_to_tokyo_spoke1" {
  provider    = aws.singapore
  vpc_id      = local.sg.hub_vpc_id
  peer_vpc_id = local.tk.spoke1_vpc_id
  peer_region = "ap-northeast-1"
  # auto_accept is not allowed for cross-region; use the accepter resource

  tags = { Name = "hub-sg-to-tokyo-spoke1" }
}

resource "aws_vpc_peering_connection_accepter" "tokyo_spoke1_accept" {
  provider                  = aws.tokyo
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo_spoke1.id
  auto_accept               = true

  tags = { Name = "sg-hub-to-tokyo-spoke1" }
}

resource "aws_vpc_peering_connection_options" "sg_hub_requester" {
  provider                  = aws.singapore
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.tokyo_spoke1_accept.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_vpc_peering_connection_options" "tokyo_spoke1_accepter" {
  provider                  = aws.tokyo
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.tokyo_spoke1_accept.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

###############################
# For routes: Different Region
###############################

resource "aws_route" "sg_hub_to_tokyo_spoke1" {
  count                     = 3
  provider                  = aws.singapore
  route_table_id            = local.sg.hub_private_rtb_ids[count.index]
  destination_cidr_block    = local.tk.spoke1_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo_spoke1.id
  depends_on                = [aws_vpc_peering_connection_accepter.tokyo_spoke1_accept]
}

resource "aws_route" "tokyo_spoke1_to_sg_hub" {
  provider                  = aws.tokyo
  route_table_id            = local.tk.spoke1_private_rtb_id
  destination_cidr_block    = local.sg.hub_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo_spoke1.id
  depends_on                = [aws_vpc_peering_connection_accepter.tokyo_spoke1_accept]
}

# Security groups cannot be referenced across regions -> use CIDRs
resource "aws_vpc_security_group_ingress_rule" "sg_endpoint_from_tokyo_spoke1" {
  provider          = aws.singapore
  security_group_id = local.sg.hub_endpoint_sg_id
  cidr_ipv4         = local.tk.spoke1_vpc_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from tokyo spoke1"
}

resource "aws_vpc_security_group_egress_rule" "tokyo_spoke1_to_sg_hub" {
  provider          = aws.tokyo
  security_group_id = local.tk.spoke1_sg_id
  cidr_ipv4         = local.sg.hub_vpc_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS to Singapore hub endpoints"
}

#############################################################
# Peering 2 Outside: Singapore HUB (requester) <-> seoul SPOKE1 (accepter)
#############################################################
resource "aws_vpc_peering_connection" "sg_hub_to_seoul_spoke1" {
  provider    = aws.singapore
  vpc_id      = local.sg.hub_vpc_id
  peer_vpc_id = local.se.spoke1_vpc_id
  peer_region = "ap-northeast-2"
  # auto_accept is not allowed for cross-region; use the accepter resource

  tags = { Name = "hub-sg-to-seoul-spoke1" }
}

resource "aws_vpc_peering_connection_accepter" "seoul_spoke1_accept" {
  provider                  = aws.seoul
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_seoul_spoke1.id
  auto_accept               = true

  tags = { Name = "sg-hub-to-seoul-spoke1" }
}

resource "aws_vpc_peering_connection_options" "singapore_hub_requester" {
  provider                  = aws.singapore
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.seoul_spoke1_accept.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_vpc_peering_connection_options" "seoul_spoke1_accepter" {
  provider                  = aws.seoul
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.seoul_spoke1_accept.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

#######################
# For routes
#######################

resource "aws_route" "sg_hub_to_seoul_spoke1" {
  count                     = 3
  provider                  = aws.singapore
  route_table_id            = local.sg.hub_private_rtb_ids[count.index]
  destination_cidr_block    = local.se.spoke1_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_seoul_spoke1.id
  depends_on                = [aws_vpc_peering_connection_accepter.seoul_spoke1_accept]
}

resource "aws_route" "seoul_spoke1_to_sg_hub" {
  provider                  = aws.seoul
  route_table_id            = local.se.spoke1_private_rtb_id
  destination_cidr_block    = local.sg.hub_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_seoul_spoke1.id
  depends_on                = [aws_vpc_peering_connection_accepter.seoul_spoke1_accept]
}

# Security groups cannot be referenced across regions -> use CIDRs
resource "aws_vpc_security_group_ingress_rule" "sg_endpoint_from_seoul_spoke1" {
  provider          = aws.singapore
  security_group_id = local.sg.hub_endpoint_sg_id
  cidr_ipv4         = local.se.spoke1_vpc_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from seoul spoke1"
}

resource "aws_vpc_security_group_egress_rule" "seoul_spoke1_to_sg_hub" {
  provider          = aws.seoul
  security_group_id = local.se.spoke1_sg_id
  cidr_ipv4         = local.sg.hub_vpc_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS to Singapore hub endpoints"
}

#################################
#For Different Account Testing
#################################

#############################################################
# ACCOUNT A: SINGAPORE HUB
# Requester: Singapore Hub
# Accepter : Tokyo Spoke 1
#############################################################

resource "aws_vpc_peering_connection" "sg_hub_to_tokyo" {

  provider = aws.singapore

  vpc_id        = aws_vpc.sg_hub_vpc.id
  peer_vpc_id   = var.tokyo_spoke1_vpc_id
  peer_owner_id = var.tokyo_account_id
  peer_region   = "ap-northeast-1"

  auto_accept = false

  tags = {
    Name    = "sg-hub-to-tokyo-spoke1"
    Purpose = "Cross-account S3 access"
  }
}

#############################################################
# SINGAPORE REQUESTER DNS OPTIONS 
#############################################################

resource "aws_vpc_peering_connection_options" "sg_requester" {

  provider = aws.singapore

  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

# resource "aws_vpc_peering_connection_accepter" "tokyo" {
#   provider                  = aws.tokyo
#   vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo.id
#   auto_accept               = true

#   accepter {
#     allow_remote_vpc_dns_resolution = true
#   }
# }

#############################################################
# SINGAPORE HUB ROUTES TO TOKYO
# Deploy after Tokyo accepts the peering request
#############################################################

resource "aws_route" "sg_to_tokyo" {

  count = length(aws_route_table.sg_hub_private_rtb)

  provider = aws.singapore

  route_table_id = aws_route_table.sg_hub_private_rtb[count.index].id

  destination_cidr_block = var.tokyo_spoke1_vpc_cidr

  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_tokyo.id

  depends_on = [
    aws_vpc_peering_connection_options.sg_requester
  ]
}

#############################################################
# ALLOW HTTPS FROM TOKYO TO SINGAPORE S3 ENDPOINT
#############################################################

resource "aws_vpc_security_group_ingress_rule" "sg_s3_from_tokyo" {

  provider = aws.singapore

  security_group_id = aws_security_group.sg_vpc_endpoint_sg.id

  cidr_ipv4 = var.tokyo_spoke1_vpc_cidr

  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"

  description = "HTTPS from Tokyo Spoke 1"
}

