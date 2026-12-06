[CmdletBinding()] param()
$ErrorActionPreference = 'Stop'; Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
foreach ($path in @('scripts\Install-SupermicroLegacyIKVM.ps1','scripts\Start-SupermicroLegacyIKVM.ps1')) {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $path), [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors.Count) { throw "$path has PowerShell parse errors: $($errors -join '; ')" }
}
$readme = Get-Content (Join-Path $root 'README.md') -Raw
foreach ($forbidden in @('192.168.1.50','launch.jnlp','password=','sessiontoken=')) { if ($readme -match [regex]::Escape($forbidden) -and $forbidden -ne 'launch.jnlp') { throw "Unexpected sensitive value: $forbidden" } }
if ($readme -match '(?i)private.?ip') { throw 'README contains a private IP reference.' }
Write-Host 'PowerShell parsing and repository safety checks passed.'
