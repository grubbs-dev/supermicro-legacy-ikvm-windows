[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })] [string] $JnlpPath,
    [string] $InstallRoot = (Join-Path $env:LOCALAPPDATA 'Supermicro-iKVM'),
    [string] $JavaHome
)
$ErrorActionPreference = 'Stop'; Set-StrictMode -Version Latest
function Fail([string]$Message) { throw "ERROR: $Message" }
if (-not $JavaHome) { $JavaHome = $env:JAVA_HOME }
if (-not $JavaHome) { $JavaHome = (Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue | Where-Object Name -like 'jdk8u*' | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName) }
if (-not $JavaHome -or -not (Test-Path (Join-Path $JavaHome 'bin\java.exe'))) { Fail 'Java 8 was not found. Pass -JavaHome or set JAVA_HOME.' }
foreach ($required in @('iKVM.jar','SharedLibrary64.dll','iKVM64.dll')) { if (-not (Test-Path (Join-Path $InstallRoot $required))) { Fail "Missing $required. Run the installer first." } }
$xml = [xml](Get-Content -LiteralPath $JnlpPath -Raw); $args = @($xml.jnlp.'application-desc'.argument | ForEach-Object { [string]$_ })
if (-not $args) { Fail 'The JNLP contains no application arguments. Download a fresh launch file from the BMC.' }
Push-Location $InstallRoot
try { & (Join-Path $JavaHome 'bin\java.exe') '-Djava.library.path=.' '-cp' '.\iKVM.jar' 'tw.com.aten.ikvm.KVMMain' @args; exit $LASTEXITCODE }
finally { Pop-Location }
