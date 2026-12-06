# Security policy

## Scope

This project contains PowerShell orchestration for a legacy Java viewer. It does not contain vendor binaries, BMC firmware, JNLP files, credentials, session tokens, or private network details.

## Safe reporting

Do not attach a live `launch.jnlp`, console log, screenshot containing credentials, or a packet capture. Redact BMC addresses, usernames, passwords, tokens, and any URL query values before opening an issue.

Report a reproducible security problem in the scripts through a private GitHub security advisory when available. For ordinary compatibility problems, open a public issue with the Windows version, PowerShell version, Java 8 vendor/version, and the sanitized error text.

## Trust boundaries

The installer treats the downloaded JNLP as untrusted input. It validates URL schemes, rejects path traversal, keeps resource downloads on the JNLP host, and does not print application arguments. HTTPS certificate validation is enabled by default. The insecure-TLS switch is intentionally explicit and is only for a controlled recovery operation.

The legacy vendor JARs may carry expired timestamps, untrusted certificate chains, or SHA-1 metadata. The project does not claim that those signatures provide current supply-chain assurance.
