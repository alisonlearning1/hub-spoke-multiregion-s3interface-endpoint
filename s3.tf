#############################################################
# S3 bucket in Singapore (Account A) for cross-account testing
#############################################################

resource "aws_s3_bucket" "ksy_sg_bucket" {
  provider      = aws.singapore
  bucket_prefix = "${var.s3_bucket_prefix}-bucket-"
  force_destroy = true

  tags = {
    terraform = "true"
  }
}

resource "aws_s3_bucket_public_access_block" "ksy_sg_bucket" {
  provider = aws.singapore
  bucket   = aws_s3_bucket.ksy_sg_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

#############################################################
# Allow Account B to use the bucket
#############################################################

resource "aws_s3_bucket_policy" "ksy_sg_bucket_cross_account" {
  provider = aws.singapore
  bucket   = aws_s3_bucket.ksy_sg_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowAccountBListBucket"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.tokyo_account_id}:root" }
        Action    = "s3:ListBucket"
        Resource  = aws_s3_bucket.ksy_sg_bucket.arn # no /*
      },
      # {
      #   Sid       = "AllowAccountBObjectAccess"  # the config account B  cound not be found solution to delete
      #   Effect    = "Allow"
      #   Principal = { AWS = "arn:aws:iam::${var.tokyo_account_id}:root" }
      #   Action    = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
      #   Resource  = "${aws_s3_bucket.ksy_sg_bucket.arn}/*"
      # },
      {
        Sid        = "AllowAccountBRead"   # the config account B  cound not be found solution
        Effect     = "Allow"
        Principal  = { AWS = "arn:aws:iam::${var.tokyo_account_id}:root" }
        Action     = "s3:GetObject"
        Resource   = "${aws_s3_bucket.ksy_sg_bucket.arn}/*"

    }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.ksy_sg_bucket]
}


#############################################################
# Test file and output
#############################################################

resource "aws_s3_object" "test" {
  provider = aws.singapore
  bucket   = aws_s3_bucket.ksy_sg_bucket.id
  key      = "test.txt"
  content  = "hello from singapore-agustd\n"
}

output "sg_test_bucket_name" {
  value = aws_s3_bucket.ksy_sg_bucket.bucket
}