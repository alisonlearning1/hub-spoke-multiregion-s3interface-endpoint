#################################
# For Different Account Testing
#################################

variable "tokyo_account_id" {
  type        = string
  description = "Tokyo AWS Account ID"
}

variable "tokyo_spoke1_vpc_id" {
  type        = string
  description = "Tokyo Spoke 1 VPC ID"
}

variable "tokyo_spoke1_vpc_cidr" {
  type    = string
  default = "10.13.0.0/16"
}

variable "s3_bucket_prefix" {
  type    = string
  default = "sg-bucket"
}