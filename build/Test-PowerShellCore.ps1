#Requires -Version 7.4
[CmdletBinding()]
param(
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$ExpectedVersion,

    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$ExpectedAcmpVersion
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows) {
    throw 'The PowerShell host validation script uses Windows x64 release archives.'
}

# Run the same staged module in clean processes, independent of the runner's pwsh.
$releases = [ordered]@{
    '7.6.11' = '6be9b24d7675e053209e4c7a388f01524d95c8eb083523b45ee40523d91a463a'
    '7.7.1'  = '8f4c3878c8da9a5a599c23294fd585ab3c4269a4ec140cf18b7904cdca132a48'
}
$testScript = Join-Path $PSScriptRoot 'Test-PowerShellModule.ps1'
$testArgs = @()
if ($ExpectedVersion) { $testArgs += @('-ExpectedVersion', $ExpectedVersion) }
if ($ExpectedAcmpVersion) { $testArgs += @('-ExpectedAcmpVersion', $ExpectedAcmpVersion) }

foreach ($version in $releases.Keys) {
    $directory = [System.IO.Directory]::CreateTempSubdirectory('acmp-pwsh-')
    try {
        $archive = Join-Path $directory.FullName 'pwsh.zip'
        $url = "https://github.com/PowerShell/PowerShell/releases/download/v$version/PowerShell-$version-win-x64.zip"
        Invoke-WebRequest -Uri $url -OutFile $archive -MaximumRetryCount 2
        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $releases[$version]) {
            throw "PowerShell $version archive failed SHA-256 verification."
        }
        [System.IO.Compression.ZipFile]::ExtractToDirectory($archive, $directory.FullName)
        $executable = Join-Path $directory.FullName 'pwsh.exe'
        & $executable -NoProfile -NonInteractive -File $testScript @testArgs
        if ($LASTEXITCODE -ne 0) {
            throw "Module validation failed in PowerShell $version (exit code $LASTEXITCODE)."
        }
    }
    finally {
        Remove-Item -LiteralPath $directory.FullName -Recurse -Force
    }
}
