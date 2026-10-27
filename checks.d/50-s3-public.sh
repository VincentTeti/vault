#!/usr/bin/env bash
# shellcheck shell=bash

all_true='[.BlockPublicAcls, .IgnorePublicAcls, .BlockPublicPolicy, .RestrictPublicBuckets] | all'

buckets=$(aws s3api list-buckets --query 'Buckets[].Name' --output text 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not list buckets: $(first_line "$buckets")"
  exit 3
fi
if [[ -z $buckets || $buckets == None ]]; then
  echo "no S3 buckets"
  exit 0
fi
read -r -a names <<< "$buckets"

account=$(aws sts get-caller-identity --query Account --output text 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not get account id: $(first_line "$account")"
  exit 3
fi

# Account-level block: if all four settings are on, every bucket is protected
account_protected=0
acct_block=$(aws s3control get-public-access-block --account-id "$account" --query PublicAccessBlockConfiguration --output json 2>&1)
rc=$?
if (( rc == 0 )); then
  if jq -e "$all_true" <<< "$acct_block" > /dev/null; then account_protected=1; fi
elif [[ $acct_block != *NoSuchPublicAccessBlockConfiguration* ]]; then
  echo "could not read account public access block: $(first_line "$acct_block")"
  exit 3
fi

public=()
unprotected=()
for b in "${names[@]}"; do
  status=$(aws s3api get-bucket-policy-status --bucket "$b" --query PolicyStatus.IsPublic --output text 2>&1)
  rc=$?
  if (( rc == 0 )); then
    if [[ $status == True ]]; then public+=("$b"); fi
  elif [[ $status != *NoSuchBucketPolicy* ]]; then
    echo "could not read bucket policy status: $(first_line "$status")"
    exit 3
  fi

  if (( account_protected )); then continue; fi

  block=$(aws s3api get-public-access-block --bucket "$b" --query PublicAccessBlockConfiguration --output json 2>&1)
  rc=$?
  if (( rc == 0 )); then
    if ! jq -e "$all_true" <<< "$block" > /dev/null; then unprotected+=("$b"); fi
  elif [[ $block == *NoSuchPublicAccessBlockConfiguration* ]]; then
    unprotected+=("$b")
  else
    echo "could not read bucket public access block: $(first_line "$block")"
    exit 3
  fi
done

if (( ${#public[@]} )); then
  echo "public bucket(s): ${public[*]}. Fix: S3, bucket, Permissions, Block public access"
  exit 2
fi
if (( ${#unprotected[@]} )); then
  echo "no full public access block on: ${unprotected[*]}. Fix: enable Block all public access"
  exit 1
fi
echo "${#names[@]} bucket(s), none public, all protected"
exit 0
