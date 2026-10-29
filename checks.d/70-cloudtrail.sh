#!/usr/bin/env bash
# shellcheck shell=bash

trails=$(aws cloudtrail describe-trails --output json 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not list trails: $(first_line "$trails")"
  exit 3
fi

rows=$(jq -r '.trailList[]? | [.Name, .TrailARN, .HomeRegion, .IsMultiRegionTrail] | @tsv' <<< "$trails" 2>&1)
rc=$?
if (( rc != 0 )); then
  echo "could not read trail list: $(first_line "$rows")"
  exit 3
fi

if [[ -z $rows ]]; then
  echo "no CloudTrail trail found. Fix: CloudTrail, Create trail (all regions, management events)"
  exit 2
fi

total=0
logging_multi=()
logging_single=()
stopped=()
while IFS=$'\t' read -r name arn home multi; do
  [[ -n $name ]] || continue
  total=$((total + 1))
  status=$(aws cloudtrail get-trail-status --name "$arn" --region "$home" --query IsLogging --output text 2>&1)
  rc=$?
  if (( rc != 0 )); then
    echo "could not read status of trail $name: $(first_line "$status")"
    exit 3
  fi
  if [[ $status != True ]]; then
    stopped+=("$name")
  elif [[ $multi == true ]]; then
    logging_multi+=("$name")
  else
    logging_single+=("$name")
  fi
done <<< "$rows"

if (( ${#logging_multi[@]} )); then
  echo "trail ${logging_multi[0]} is logging in all regions"
  exit 0
fi
if (( ${#logging_single[@]} )); then
  echo "logging, but only in one region: ${logging_single[*]}. Fix: edit the trail, apply to all regions"
  exit 1
fi
echo "$total trail(s) exist but none is logging: ${stopped[*]}. Fix: CloudTrail, Trails, Start logging"
exit 2
