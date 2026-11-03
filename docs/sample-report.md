# Vault report

Generated: 2026-11-03 18:50:23 EAT

**Overall: CRITICAL**

| Status | Count |
|---|---|
| CRITICAL | 5 |
| UNKNOWN | 0 |
| WARNING | 2 |
| OK | 0 |

## Findings

### CRITICAL: 10-root-mfa

root account has NO MFA.

**Fix:** sign in as root, Security credentials, Assign MFA device

### CRITICAL: 30-access-keys

root account has an active access key.

**Fix:** delete it under Security credentials

### CRITICAL: 50-s3-public

public bucket(s): public-bucket.

**Fix:** S3, bucket, Permissions, Block public access

### CRITICAL: 60-open-ports

2 security group(s) open to the internet on SSH, RDP or all ports: eu-west-1:sg-ssh eu-west-1:sg-all.

**Fix:** EC2, Security groups, edit inbound rules

### CRITICAL: 70-cloudtrail

1 trail(s) exist but none is logging: demo-trail.

**Fix:** CloudTrail, Trails, Start logging

### WARNING: 20-iam-mfa

1 of 1 console users without MFA: admin-demo.

**Fix:** IAM, Users, Security credentials, Assign MFA device

### WARNING: 40-password-policy

no custom password policy is set.

**Fix:** IAM, Account settings, Edit password policy
