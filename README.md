# Vault

A small, read-only AWS security audit tool written in Bash, the AWS CLI and `jq`.

Vault runs a set of independent checks against an AWS account, prints a
colour-free summary table, and writes a Markdown and a JSON report. It is built
for learning and for small accounts: easy to read, easy to extend, and safe to
run, because it never changes anything in your account.

## What it checks

| Check | Looks for | Worst result |
|---|---|---|
| `10-root-mfa` | Root account without MFA | CRITICAL |
| `20-iam-mfa` | IAM users with a console password but no MFA | CRITICAL |
| `30-access-keys` | Root access keys, old or unused user keys | CRITICAL |
| `40-password-policy` | Missing or weak account password policy | WARNING |
| `50-s3-public` | Public buckets, or buckets without Block Public Access | CRITICAL |
| `60-open-ports` | Security groups open to the world on SSH, RDP or all traffic (every region) | CRITICAL |
| `70-cloudtrail` | No trail, a stopped trail, or no multi-region trail | CRITICAL |

Each check prints one line and exits with a code:
`0` OK, `1` WARNING, `2` CRITICAL, `3` UNKNOWN. A check that crashes, hangs,
prints nothing or hits `AccessDenied` is reported as **UNKNOWN**, never as OK.
Vault exits with the worst result, so it works in scripts and cron jobs.

## Safety

- Only read, list and get calls are made, plus asking IAM to generate its own
  credential report. Nothing is created, changed or deleted.
- Use a dedicated IAM user or role with the AWS managed `SecurityAudit` policy.
  Do not give Vault administrator rights.
- Your config (`vault.conf`) and the generated `reports/` folder are
  git-ignored. Reports contain your account's details, so keep them private.
- Never put access keys in the config. Use an AWS CLI profile.

## Requirements

- Linux or WSL, Bash 4+
- AWS CLI v2, `jq`, GNU coreutils (`timeout`)
- ShellCheck (optional, for development)

## Setup

```bash
git clone https://github.com/<your-github-user>/vault.git
cd vault
cp vault.conf.example vault.conf
nano vault.conf      # set AWS_PROFILE and AWS_REGION
./vault.sh
```

Configuration options:

| Setting | Meaning |
|---|---|
| `AWS_PROFILE` | AWS CLI profile to use |
| `AWS_REGION` | Home region for the calls that are not per-region |
| `CHECK_TIMEOUT` | Seconds before a single check is stopped (reported UNKNOWN) |
| `KEY_MAX_AGE_DAYS` | Access keys older than this are flagged |

## Usage

```bash
./vault.sh                 # run all checks, write reports
./vault.sh 60-open-ports   # run one check, no report written
echo $?                    # 0 OK, 1 WARNING, 2 CRITICAL, 3 UNKNOWN
```

Reports are written to `reports/` as `report-<timestamp>.md` and `.json`,
with `latest` copies. Example output is in `docs/`:

- `docs/sample-output.txt`
- `docs/sample-report.md`
- `docs/sample-report.json`

The samples are generated from a fake `aws` and contain no real data.

## Adding a check

Drop an executable script into `checks.d/` named like `80-my-check.sh`. It must
print exactly one line and exit `0`, `1`, `2` or `3`. Add `Fix: advice` at the
end of the message and the report will show it separately.

## Tests

```bash
bash tests/run_tests.sh
```

The test suite puts a fake `aws` on the `PATH` and feeds it generated fixtures,
so it needs no AWS account and makes no network calls. It covers good, bad and
warning accounts, an empty account, no Regions, `AccessDenied` everywhere,
unexpected answers, and checks that crash, hang or print too much.

## Limitations

- Only a starter set of checks; it is not a replacement for AWS Security Hub,
  Config or a commercial scanner.
- Regions are scanned one after another, so the open-ports check is the slowest.
- Findings are advice, not proof. Review each one before acting.

## License

MIT, see `LICENSE`.
