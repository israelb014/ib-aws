# prod: more memory (faster probes), PITR, longer log retention, higher API limits.
vpc_cidr                     = "10.41.0.0/16"
enable_nat_gateway           = false # true = checker runs in private subnets (+~$33/month)
point_in_time_recovery       = true
force_destroy                = false
archive_expiration_days      = 365
checker_memory_size          = 256
checker_reserved_concurrency = 2
api_memory_size              = 256
api_reserved_concurrency     = 20
api_throttling_burst_limit   = 50
api_throttling_rate_limit    = 25
log_retention_days           = 30
log_level                    = "INFO"
