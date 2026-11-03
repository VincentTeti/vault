# shellcheck shell=bash
# Builds fake AWS answers (fixtures) for tests/fakebin/aws.

# Timestamp N days in the past, in the format IAM uses
iso_days_ago() { date -u -d "$1 days ago" '+%Y-%m-%dT%H:%M:%S+00:00'; }

# fake_error DIR KEY ERROR_CODE OPERATION MESSAGE
fake_error() {
  printf '\nAn error occurred (%s) when calling the %s operation: %s\n' "$3" "$4" "$5" > "$1/$2.err"
}

# A healthy account: every check should be OK
make_good() {
  local d=$1 recent
  recent=$(iso_days_ago 5)
  mkdir -p "$d"

  echo 123456789012 > "$d/sts_get-caller-identity.txt"
  echo 1 > "$d/iam_get-account-summary.txt"
  echo COMPLETE > "$d/iam_generate-credential-report.txt"
  echo 14 > "$d/iam_get-account-password-policy.txt"

  cat > "$d/credential-report.csv" <<CSV
user,arn,user_creation_time,password_enabled,password_last_used,password_last_changed,password_next_rotation,mfa_active,access_key_1_active,access_key_1_last_rotated,access_key_1_last_used_date,access_key_1_last_used_region,access_key_1_last_used_service,access_key_2_active,access_key_2_last_rotated,access_key_2_last_used_date,access_key_2_last_used_region,access_key_2_last_used_service,cert_1_active,cert_1_last_rotated,cert_2_active,cert_2_last_rotated
<root_account>,arn:aws:iam::123456789012:root,$recent,not_supported,$recent,not_supported,not_supported,true,false,N/A,N/A,N/A,N/A,false,N/A,N/A,N/A,N/A,false,N/A,false,N/A
admin-demo,arn:aws:iam::123456789012:user/admin-demo,$recent,true,$recent,$recent,N/A,true,false,N/A,N/A,N/A,N/A,false,N/A,N/A,N/A,N/A,false,N/A,false,N/A
auditor-demo,arn:aws:iam::123456789012:user/auditor-demo,$recent,false,N/A,N/A,N/A,false,true,$recent,$recent,eu-west-1,iam,false,N/A,N/A,N/A,N/A,false,N/A,false,N/A
CSV

  echo good-bucket > "$d/s3api_list-buckets.txt"
  fake_error "$d" s3control_get-public-access-block NoSuchPublicAccessBlockConfiguration GetPublicAccessBlock "The public access block configuration was not found"
  fake_error "$d" s3api_get-bucket-policy-status_good-bucket NoSuchBucketPolicy GetBucketPolicyStatus "The bucket policy does not exist"
  echo '{"BlockPublicAcls": true, "IgnorePublicAcls": true, "BlockPublicPolicy": true, "RestrictPublicBuckets": true}' > "$d/s3api_get-public-access-block_good-bucket.json"

  printf 'eu-west-1\tus-east-1\n' > "$d/ec2_describe-regions.txt"
  echo '{"SecurityGroups":[{"GroupId":"sg-web","IpPermissions":[{"IpProtocol":"tcp","FromPort":443,"ToPort":443,"IpRanges":[{"CidrIp":"0.0.0.0/0"}],"Ipv6Ranges":[]}]}]}' > "$d/ec2_describe-security-groups_eu-west-1.json"
  echo '{"SecurityGroups":[]}' > "$d/ec2_describe-security-groups_us-east-1.json"

  echo '{"trailList":[{"Name":"demo-trail","TrailARN":"arn:aws:cloudtrail:eu-west-1:123456789012:trail/demo-trail","HomeRegion":"eu-west-1","IsMultiRegionTrail":true}]}' > "$d/cloudtrail_describe-trails.json"
  echo True > "$d/cloudtrail_get-trail-status.txt"
}

CSV_HEADER='user,arn,user_creation_time,password_enabled,password_last_used,password_last_changed,password_next_rotation,mfa_active,access_key_1_active,access_key_1_last_rotated,access_key_1_last_used_date,access_key_1_last_used_region,access_key_1_last_used_service,access_key_2_active,access_key_2_last_rotated,access_key_2_last_used_date,access_key_2_last_used_region,access_key_2_last_used_service,cert_1_active,cert_1_last_rotated,cert_2_active,cert_2_last_rotated'

# csv_user NAME PASSWORD_ENABLED MFA KEY1_ACTIVE KEY1_ROTATED KEY1_LAST_USED
csv_user() {
  printf '%s,arn:aws:iam::123456789012:user/%s,N/A,%s,N/A,N/A,N/A,%s,%s,%s,%s,N/A,N/A,false,N/A,N/A,N/A,N/A,false,N/A,false,N/A\n' "$1" "$1" "$2" "$3" "$4" "$5" "$6"
}

# csv_root KEY1_ACTIVE KEY1_ROTATED KEY1_LAST_USED
csv_root() {
  printf '<root_account>,arn:aws:iam::123456789012:root,N/A,not_supported,N/A,not_supported,not_supported,true,%s,%s,%s,N/A,N/A,false,N/A,N/A,N/A,N/A,false,N/A,false,N/A\n' "$1" "$2" "$3"
}

# write_report DIR ROW...   (replaces the credential report)
write_report() {
  local d=$1
  shift
  { printf '%s\n' "$CSV_HEADER"; printf '%s\n' "$@"; } > "$d/credential-report.csv"
}

# Everything that can be CRITICAL is CRITICAL
make_bad() {
  local d=$1 recent
  recent=$(iso_days_ago 5)
  make_good "$d"

  echo 0 > "$d/iam_get-account-summary.txt"
  write_report "$d" \
    "$(csv_root true "$recent" "$recent")" \
    "$(csv_user admin-demo true false false N/A N/A)"
  fake_error "$d" iam_get-account-password-policy NoSuchEntity GetAccountPasswordPolicy "The Password Policy with domain name 123456789012 cannot be found."

  echo public-bucket > "$d/s3api_list-buckets.txt"
  echo True > "$d/s3api_get-bucket-policy-status_public-bucket.txt"
  fake_error "$d" s3api_get-public-access-block_public-bucket NoSuchPublicAccessBlockConfiguration GetPublicAccessBlock "The public access block configuration was not found"

  echo '{"SecurityGroups":[{"GroupId":"sg-ssh","IpPermissions":[{"IpProtocol":"tcp","FromPort":22,"ToPort":22,"IpRanges":[{"CidrIp":"0.0.0.0/0"}],"Ipv6Ranges":[]}]},{"GroupId":"sg-all","IpPermissions":[{"IpProtocol":"-1","IpRanges":[{"CidrIp":"0.0.0.0/0"}],"Ipv6Ranges":[]}]}]}' > "$d/ec2_describe-security-groups_eu-west-1.json"
  echo False > "$d/cloudtrail_get-trail-status.txt"
}

# Every WARNING case
make_warn() {
  local d=$1 recent mid old
  recent=$(iso_days_ago 5)
  mid=$(iso_days_ago 30)
  old=$(iso_days_ago 120)
  make_good "$d"

  write_report "$d" \
    "$(csv_root false N/A N/A)" \
    "$(csv_user nomfa-user true false false N/A N/A)" \
    "$(csv_user old-key-user false false true "$old" "$recent")" \
    "$(csv_user unused-key-user false false true "$mid" N/A)"
  echo 8 > "$d/iam_get-account-password-policy.txt"
  echo '{"BlockPublicAcls": false, "IgnorePublicAcls": false, "BlockPublicPolicy": false, "RestrictPublicBuckets": false}' > "$d/s3api_get-public-access-block_good-bucket.json"
  echo '{"trailList":[{"Name":"one-region-trail","TrailARN":"arn:aws:cloudtrail:eu-west-1:123456789012:trail/one-region-trail","HomeRegion":"eu-west-1","IsMultiRegionTrail":false}]}' > "$d/cloudtrail_describe-trails.json"
}

# No users, no buckets, no groups, no trail
make_empty() {
  local d=$1
  make_good "$d"
  write_report "$d" "$(csv_root false N/A N/A)"
  : > "$d/s3api_list-buckets.txt"
  echo '{"trailList":[]}' > "$d/cloudtrail_describe-trails.json"
}

# AWS says there are no Regions at all
make_noregions() {
  make_good "$1"
  : > "$1/ec2_describe-regions.txt"
}

# Every important call is refused
make_denied() {
  local d=$1 key
  make_good "$d"
  for key in sts_get-caller-identity iam_get-account-summary iam_generate-credential-report \
             iam_get-account-password-policy s3api_list-buckets ec2_describe-regions cloudtrail_describe-trails; do
    fake_error "$d" "$key" AccessDenied "$key" "User is not authorized to perform this action"
  done
}

# Answers the checks do not expect
make_weird() {
  local d=$1
  make_good "$d"
  echo maybe > "$d/iam_get-account-summary.txt"
  echo None > "$d/iam_get-account-password-policy.txt"
}
