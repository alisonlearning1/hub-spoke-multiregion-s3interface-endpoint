terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  alias  = "tokyo"
  region = "ap-northeast-1"
}

provider "aws" {
  alias  = "seoul"
  region = "ap-northeast-2"
}

# For Different Account Testing , Tokyo account

provider "aws" {
  alias   = "singapore"
  region  = "ap-southeast-1"
  profile = "agustd"
}

# provider "aws" {
#   alias   = "tokyo_b"
#   region  = "ap-northeast-1"
#   profile = "dev-user"
# }