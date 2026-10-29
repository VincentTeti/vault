# Vault notes


- Why does vault-auditor get SecurityAudit instead of AdministratorAccess?
  vault-auditor gets SecurityAudit because its job is only to read security settings. It has read-only access, so even if its key leaked or a script had a bug, it couldn’t change or delete anything in the account. This follows least privilege.


AccessDenied is UNKOWN because vault does not know the account state, therefore reporting OK would give a false impression which might be a security risk.
A timeout is needed because aws network at times takes long to connect.


No trail exists, or trails exists but none is logging is flagged as CRITICAL.
A trail is logging but in one Region only is flagged WARNING.
A trail is logging in all Regions is flagged as OK. 


Even if a trail exists, it is only useful when it is logging. This means that on paper it exists but it actually records nothing. This can make the system vulanarable because when an attack occurs, the record of the attackers details will be missing from the records which creates secuirity blindspot. 
A CRITICAL exit code calls for immediate response even when there is planned system maintenance it would be detrimental to leave anything to chance. 
At times, there could he home-Region check miss which can be fixed by looping over all tthe Regions which is done by check 60. 
