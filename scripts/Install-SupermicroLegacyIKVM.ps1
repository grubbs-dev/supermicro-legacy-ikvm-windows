[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })] [string] $JnlpPath,
    [string] $InstallRoot = (Join-Path $env:LOCALAPPDATA 'Supermicro-iKVM'),
    [string] $JavaHome,
    [switch] $AllowInsecureTls
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Fail([string] $Message) { throw "ERROR: $Message" }

function Get-Java8Home {
    param([string] $Requested)
    $candidates = @()
    if ($Requested) { $candidates += $Requested }
    if ($env:JAVA_HOME) { $candidates += $env:JAVA_HOME }
    $candidates += @(Get-ChildItem -LiteralPath 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue | Where-Object Name -like 'jdk8u*' | Sort-Object Name -Descending | Select-Object -ExpandProperty FullName)
    $candidates += @(Get-ChildItem -LiteralPath 'C:\Program Files\AdoptOpenJDK' -Directory -ErrorAction SilentlyContinue | Where-Object Name -like '*8*' | Sort-Object Name -Descending | Select-Object -ExpandProperty FullName)
    foreach ($candidate in ($candidates | Select-Object -Unique)) {
        $java = Join-Path $candidate 'bin\java.exe'; $unpack = Join-Path $candidate 'bin\unpack200.exe'
        if ((Test-Path -LiteralPath $java) -and (Test-Path -LiteralPath $unpack)) { return (Resolve-Path -LiteralPath $candidate).Path }
    }
    Fail 'A Java 8 x64 JDK with bin\java.exe and bin\unpack200.exe was not found. Install Temurin JDK 8 or pass -JavaHome.'
}

function Get-SafeUri([string] $Value, [uri] $BaseUri, [string] $Description) {
    if ([string]::IsNullOrWhiteSpace($Value)) { Fail "$Description is empty." }
    $uri = $null
    if (-not [uri]::TryCreate($Value, [UriKind]::Absolute, [ref] $uri)) {
        if (-not $BaseUri -or -not [uri]::TryCreate($BaseUri, $Value, [ref] $uri)) { Fail "$Description is not a valid URI." }
    }
    if ($uri.Scheme -notin @('https','http')) { Fail "$Description must use HTTP(S)." }
    if (-not $AllowInsecureTls -and $uri.Scheme -ne 'https') { Fail "$Description must use HTTPS. Use -AllowInsecureTls only for a deliberate recovery." }
    if ($uri.AbsolutePath -match '(^|/)\.\.(/|$)' -or $uri.AbsolutePath -match '\\') { Fail "$Description contains a path traversal segment." }
    return $uri
}

function Invoke-Download([uri] $Uri, [string] $Destination) {
    $oldCallback = [Net.ServicePointManager]::ServerCertificateValidationCallback
    try {
        if ($AllowInsecureTls) { [Net.ServicePointManager]::ServerCertificateValidationCallback = { $true } }
        Invoke-WebRequest -Uri $Uri.AbsoluteUri -OutFile $Destination -UseBasicParsing
    } finally {
        [Net.ServicePointManager]::ServerCertificateValidationCallback = $oldCallback
    }
}

$javaHome = Get-Java8Home $JavaHome
$xml = [xml](Get-Content -LiteralPath $JnlpPath -Raw)
$jnlp = $xml.jnlp
if (-not $jnlp) { Fail 'The input file is not a JNLP document.' }
$codebaseText = [string]$jnlp.codebase
if (-not $codebaseText -and $jnlp.href) { $codebaseText = ([uri]$jnlp.href).GetLeftPart([UriPartial]::Authority) }
$codebase = Get-SafeUri $codebaseText $null 'JNLP codebase'
$resourceNodes = @($jnlp.resources.jar)
if (-not $resourceNodes) { Fail 'The JNLP contains no jar resources.' }
$resources = foreach ($node in $resourceNodes) {
    $href = [string]$node.href
    if ($href -match '(?i)\.jar\.pack\.gz$') {
        $uri = Get-SafeUri $href $codebase 'JNLP resource URL'
        if ($uri.Host -ne $codebase.Host) { Fail 'A resource URL points to a different host than the JNLP codebase.' }
        [pscustomobject]@{ Uri = $uri; Name = [IO.Path]::GetFileName($uri.AbsolutePath) }
    }
}
if (@($resources).Count -lt 2) { Fail 'Expected at least two .jar.pack.gz resources in the JNLP.' }
$iKvmResource = $resources | Where-Object Name -match '(?i)^ikvm.*\.jar\.pack\.gz$' | Select-Object -First 1
$libResource = $resources | Where-Object Name -match '(?i)^libwin.*\.jar\.pack\.gz$' | Select-Object -First 1
if (-not $iKvmResource -or -not $libResource) { Fail 'Could not identify both the iKVM and native-library Pack200 resources from the JNLP.' }

New-Item -ItemType Directory -Path $InstallRoot -Force | Out-Null
$temp = Join-Path ([IO.Path]::GetTempPath()) ('supermicro-ikvm-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    $iPack = Join-Path $temp 'iKVM.jar.pack.gz'; $libPack = Join-Path $temp 'libwin.jar.pack.gz'
    Write-Host ('Downloading iKVM resource: ' + $iKvmResource.Name)
    Invoke-Download $iKvmResource.Uri $iPack
    Write-Host ('Downloading native-library resource: ' + $libResource.Name)
    Invoke-Download $libResource.Uri $libPack
    & (Join-Path $javaHome 'bin\unpack200.exe') $iPack (Join-Path $InstallRoot 'iKVM.jar')
    if ($LASTEXITCODE -ne 0) { Fail 'unpack200 failed for the iKVM archive.' }
    & (Join-Path $javaHome 'bin\unpack200.exe') $libPack (Join-Path $InstallRoot 'libwin.jar')
    if ($LASTEXITCODE -ne 0) { Fail 'unpack200 failed for the native-library archive.' }
    Push-Location $InstallRoot
    try { & (Join-Path $javaHome 'bin\jar.exe') xf (Join-Path $InstallRoot 'libwin.jar') }
    finally { Pop-Location }
    foreach ($required in @('iKVM.jar','libwin.jar','SharedLibrary64.dll','iKVM64.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $InstallRoot $required))) { Fail "Installer output is missing $required." }
    }
    Write-Host "Installed legacy iKVM files under $InstallRoot"
} finally { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
