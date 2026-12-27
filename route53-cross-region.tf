##############################
#For Different Account Testing
##############################

#############################################################
# AUTHORIZE TOKYO VPC TO ASSOCIATE SINGAPORE PRIVATE ZONE
#############################################################

#First path
resource "aws_route53_vpc_association_authorization" "tokyo_spoke1" {

  provider = aws.singapore

  zone_id = aws_route53_zone.sg_s3.zone_id

  vpc_id     = var.tokyo_spoke1_vpc_id #From other account id
  vpc_region = "ap-northeast-1"
}

#Secound Path
#############################################################
# GET SINGAPORE S3 INTERFACE ENDPOINT ENI PRIVATE IPs # WRONG
#############################################################

# data "aws_network_interface" "sg_s3_eni" {

#   provider = aws.singapore

#   for_each = toset(
#     aws_vpc_endpoint.sg_s3_interface.network_interface_ids
#   )

#   id = each.value
# }

# #############################################################
# # REGIONAL S3 DNS RECORD
# #############################################################

# resource "aws_route53_record" "sg_s3_regional" {

#   provider = aws.singapore

#   zone_id = aws_route53_zone.sg_s3.zone_id

#   name = "s3.ap-southeast-1.amazonaws.com"
#   type = "A"
#   ttl  = 60

#   records = [
#     for eni in data.aws_network_interface.sg_s3_eni :
#     eni.private_ip
#   ]
# }

# #############################################################
# # BUCKET VIRTUAL-HOSTED DNS RECORD
# #############################################################

# resource "aws_route53_record" "sg_s3_wildcard" {

#   provider = aws.singapore

#   zone_id = aws_route53_zone.sg_s3.zone_id

#   name = "*.s3.ap-southeast-1.amazonaws.com"
#   type = "A"
#   ttl  = 60

#   records = [
#     for eni in data.aws_network_interface.sg_s3_eni :
#     eni.private_ip
#   ]
# }
