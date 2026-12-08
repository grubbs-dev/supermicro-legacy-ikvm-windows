# Supermicro Legacy iKVM on Windows

Run legacy Supermicro / ATEN Java iKVM consoles on 64-bit Windows using a local Java 8 runtime and the Pack200 archives still served by some BMC firmware.

This is the Windows companion to [supermicro-legacy-ikvm-fedora](https://github.com/grubbs-dev/supermicro-legacy-ikvm-fedora). It contains scripts and documentation only. It does not include Supermicro or ATEN binaries, a JNLP file, credentials, session tokens, or BMC-specific private addresses.

## Infrastructure project boundary

This repository documents a Windows iKVM compatibility workflow; it is not the source of truth for GrubbsNet, BLACKSITE, or LEVIATHAN infrastructure state. The December 6, 2026 commissioning record is intentionally not reproduced here. In particular, this project must not be used to infer SMART-test completion, a Proxmox upgrade, full BMC hardening, native restore capability, or verified Tailscale connectivity. Keep commissioning evidence, topology, inventory, and operational decisions in the designated infrastructure documentation, without copying private addresses, credentials, keys, or raw diagnostic backups into this public repository.

## Tested workflow

The known-good workflow on Windows is:

1. Install a 64-bit Temurin JDK 8 distribution that includes `unpack200.exe`.
2. In the BMC web interface, launch the Java console and save its JNLP file locally.
3. Run the installer against that JNLP file. It resolves the HTTPS codebase and downloads the Pack200 resources named by the JNLP.
4. Start the viewer with the fresh JNLP file.

The tested legacy resources were:

```text
iKVM__V1.69.31.0x0.jar.pack.gz
libwin_x86_64__V1.0.10.jar.pack.gz
```

The corresponding plain JAR URLs returned 404 on the tested BMC. The installer therefore downloads the `.jar.pack.gz` resources and runs Java 8 `unpack200.exe` to produce `iKVM.jar` and `libwin.jar`.

## Quick start

From the repository directory, use one line for each operation:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-SupermicroLegacyIKVM.ps1 -JnlpPath "$env:USERPROFILE\Downloads\launch.jnlp"
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-SupermicroLegacyIKVM.ps1 -JnlpPath "$env:USERPROFILE\Downloads\launch.jnlp"
```

The default install directory is `%LOCALAPPDATA%\Supermicro-iKVM`. Override it with `-InstallRoot` if required. The scripts do not require administrator privileges.

## Java 8 requirement

Use a 64-bit Temurin JDK 8 installation containing both `bin\java.exe` and `bin\unpack200.exe`. Java 9 and newer cannot unpack these Pack200 archives. The scripts search `JAVA_HOME` and common Eclipse Temurin / Adoptium locations; pass `-JavaHome` when automatic discovery is not appropriate.

## Security model

- HTTPS is required by default. The JNLP codebase and resource URLs must use `https://`.
- Resource URLs must be absolute HTTP(S) URLs or relative paths resolved against the JNLP codebase. The installer rejects `file:`, UNC paths, traversal segments, and cross-host URLs.
- The JNLP is read locally and is never copied into the repository or printed. Arguments are passed to Java without echoing them, because they may contain short-lived session values.
- The viewer runs as the current user. Do not run it elevated unless your BMC vendor specifically requires it.
- `-AllowInsecureTls` is an explicit, narrowly scoped recovery option for a BMC with an untrusted certificate. It temporarily disables certificate validation only for installer downloads, restores the callback afterward, and should not be used on an untrusted network.
- If you need repeatable trust, prefer importing the BMC certificate into the Windows user trust store or use a reviewed certificate-pinning change. This project does not ship a certificate fingerprint because the BMC certificate is site-specific.
- The original archives are signed by the vendor, but the observed JAR verification reported an expired timestamp, an untrusted certificate chain, and SHA-1 metadata. Treat signature verification as evidence, not as a modern trust decision. Verify downloads against hashes obtained from a trusted source when your environment provides them.

## Troubleshooting

### `unpack200.exe` is missing

Install a JDK 8 x64 distribution, not a JRE and not a newer JDK. Confirm the file exists under `bin\unpack200.exe`, then pass `-JavaHome`.

### The JNLP has no usable resource URLs

Save a fresh JNLP from the BMC's Launch Console action. The installer supports `<jnlp codebase="...">`, `<jnlp href="...">`, and relative `<jar href="...">` values. It will stop rather than guess when the codebase is ambiguous.

### The login or console has expired

Download a fresh JNLP. BMC launch files commonly contain temporary connection arguments.

### The BMC uses a self-signed certificate

Fix the certificate chain if possible. As a last resort, use `-AllowInsecureTls` for the installer and understand that the download is vulnerable to interception. The launcher still uses normal Windows TLS validation.

### Video or keyboard does not connect

Confirm the JNLP was generated by the same BMC session and that the BMC is reachable from the workstation. Check that `iKVM.jar`, `libwin.jar`, `SharedLibrary64.dll`, and `iKVM64.dll` exist under the install directory. Do not publish the JNLP or its arguments when asking for help.

## Development

Run the repository checks on Windows with:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-Scripts.ps1
```

GitHub Actions performs PowerShell parsing and the same static checks on `windows-latest`. CI does not download proprietary firmware resources and cannot prove compatibility with an untested BMC.

## Versioning and licensing

Releases use `vMAJOR.MINOR.PATCH`. The first public release is intended to document the tested workflow, not to promise universal Supermicro compatibility.

Original scripts and documentation are licensed under the MIT License in [LICENSE](LICENSE). Supermicro, ATEN, Java, Temurin, and related product names and binaries belong to their respective owners and are not included or relicensed here.
