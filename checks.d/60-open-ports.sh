#!/usr/bin/env bash
# shellcheck shell=bash

regions=$(aws ec2 describe-regions --query 'Regions[].RegionName' --output text 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not list regions: $(first_line "$regions")"
  exit 3
fi
read -r -a region_list <<< "$regions"
if (( ${#region_list[@]} == 0 )); then
  echo "AWS returned no regions, so nothing was checked"
  exit 3
fi

found=()
for r in "${region_list[@]}"; do
  sgs=$(aws ec2 describe-security-groups --region "$r" --output json 2>&1)
  rc=$?
  if (( rc != 0 )); then
    echo "could not read security groups in $r: $(first_line "$sgs")"
    exit 3
  fi
  ids=$(jq -r -f "$VAULT_DIR/lib/open-ports.jq" <<< "$sgs")
  while IFS= read -r id; do
    if [[ -n $id ]]; then found+=("$r:$id"); fi
  done <<< "$ids"
done

if (( ${#found[@]} )); then
  echo "${#found[@]} security group(s) open to the internet on SSH, RDP or all ports: ${found[*]:0:5}. Fix: EC2, Security groups, edit inbound rules"
  exit 2
fi
echo "no security group exposes SSH, RDP or all ports to the internet in ${#region_list[@]} regions"
exit 0
