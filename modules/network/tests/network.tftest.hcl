mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-central-1a", "eu-central-1b", "eu-central-1c"]
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name        = "test"
  kms_key_arn = "arn:aws:kms:eu-central-1:123456789012:key/test"
  tags        = { project = "ib-aws", env = "test", owner = "israel" }
}

run "two_public_two_private_across_two_azs" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2
    error_message = "Expected 2 public and 2 private subnets."
  }

  assert {
    condition     = toset([for s in aws_subnet.public : s.availability_zone]) == toset(["eu-central-1a", "eu-central-1b"])
    error_message = "Public subnets must span the first two AZs."
  }

  assert {
    condition     = toset([for s in aws_subnet.private : s.availability_zone]) == toset(["eu-central-1a", "eu-central-1b"])
    error_message = "Private subnets must span the first two AZs."
  }

  assert {
    condition     = alltrue([for s in aws_subnet.public : s.map_public_ip_on_launch == false])
    error_message = "Public subnets must not auto-assign public IPs."
  }

  assert {
    condition     = aws_subnet.public[0].cidr_block == "10.40.0.0/20" && aws_subnet.private[0].cidr_block == "10.40.128.0/20"
    error_message = "Unexpected subnet CIDR layout."
  }
}

run "nat_is_off_by_default" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_eip.nat) == 0 && length(aws_route.private_nat) == 0
    error_message = "NAT must be off unless enable_nat_gateway = true."
  }

  assert {
    condition     = output.nat_gateway_enabled == false
    error_message = "nat_gateway_enabled output should be false."
  }
}

run "nat_can_be_enabled" {
  command = plan

  variables {
    enable_nat_gateway = true
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1 && length(aws_route.private_nat) == 1
    error_message = "One NAT gateway and a private default route expected."
  }
}

run "explicit_azs_and_tags" {
  command = plan

  variables {
    azs        = ["eu-west-1b", "eu-west-1c"]
    cidr_block = "10.9.0.0/16"
  }

  assert {
    condition     = aws_subnet.private[1].availability_zone == "eu-west-1c"
    error_message = "Explicit AZs must be used."
  }

  assert {
    condition     = aws_vpc.this.tags["owner"] == "israel" && aws_vpc.this.tags["Name"] == "test"
    error_message = "Tags must be applied."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.lambda_https.from_port == 443
    error_message = "Lambda SG must allow HTTPS egress."
  }
}

run "rejects_three_azs" {
  command = plan

  variables {
    azs = ["a", "b", "c"]
  }

  expect_failures = [var.azs]
}
