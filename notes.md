# Vault notes

## Phase 0
- Why does vault-auditor get SecurityAudit instead of AdministratorAccess?
  vault-auditor gets SecurityAudit because its job is only to read security settings. It has read-only access, so even if its key leaked or a script had a bug, it couldn’t change or delete anything in the account. This follows least privilege.


AccessDenied is UNKOWN because vault does not know the account state, therefore reporting OK would give a false impression which might be a security risk.
A timeout is needed because aws network at times takes long to connect.
