##############################
#For Different Account Testing
##############################

output "sg_hub_vpc_id" {
  value = aws_vpc.sg_hub_vpc.id
}

output "sg_hub_vpc_cidr" {
  value = aws_vpc.sg_hub_vpc.cidr_block
}

output "sg_tokyo_peering_id" {
  value = aws_vpc_peering_connection.sg_hub_to_tokyo.id
}

output "sg_s3_zone_id" {
  value = aws_route53_zone.sg_s3.zone_id
}
