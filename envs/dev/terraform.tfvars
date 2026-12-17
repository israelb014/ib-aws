# dev: smallest and cheapest; safe to destroy.
vpc_cidr                     = "10.40.0.0/16"
enable_nat_gateway           = false
point_in_time_recovery       = false
force_destroy                = true
archive_expiration_days      = 30
checker_memory_size          = 128
checker_reserved_concurrency = 1
api_memory_size              = 128
api_reserved_concurrency     = 2
api_throttling_burst_limit   = 5
api_throttling_rate_limit    = 2
log_retention_days           = 7
log_level                    = "DEBUG"
