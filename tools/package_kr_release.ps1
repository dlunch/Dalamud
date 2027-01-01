# Creates dalamud.zip and version.json in the current directory from a Release build.
param(
    [Parameter(Mandatory)][string]$BuildPath,
    [Parameter(Mandatory)][string]$Tag
)

$ErrorActionPreference = "Stop"

$versionInfo = Get-Content "$PSScriptRoot/../.github/kr-release.json" -Raw | ConvertFrom-Json -AsHashtable

$assemblyVersion = [System.Reflection.AssemblyName]::GetAssemblyName((Resolve-Path "$BuildPath/Dalamud.dll")).Version.ToString()
if ($Tag -notmatch '^(?<version>\d+\.\d+\.\d+\.\d+)-kr\.\d+$' -or $Matches.version -ne $assemblyVersion) {
    throw "Tag $Tag does not have the form $assemblyVersion-kr.<number>"
}

$sigmap = Get-Content "$BuildPath/sigmap.json" -Raw | ConvertFrom-Json
if ($sigmap.gameVersion -ne $versionInfo.supportedGameVer) {
    throw "sigmap.json is for game version '$($sigmap.gameVersion)', but the release is for '$($versionInfo.supportedGameVer)'"
}

$runtimeVersion = [version]$versionInfo.runtimeVersion
foreach ($framework in (Get-Content "$BuildPath/Dalamud.runtimeconfig.json" -Raw | ConvertFrom-Json).runtimeOptions.frameworks) {
    $required = [version]$framework.version
    if ($runtimeVersion.Major -ne $required.Major -or $runtimeVersion -lt $required) {
        throw "Runtime $runtimeVersion cannot run a build for $($framework.name) $required"
    }
}

# The launcher downloads the runtime from these URLs.
foreach ($name in "Runtime/$runtimeVersion/dotnet-runtime", "WindowsDesktop/$runtimeVersion/windowsdesktop-runtime") {
    Invoke-WebRequest -Method Head "https://builds.dotnet.microsoft.com/dotnet/$name-$runtimeVersion-win-x64.zip" | Out-Null
}

$versionInfo.assemblyVersion = $assemblyVersion
$versionInfo.downloadUrl = "$env:GITHUB_SERVER_URL/$env:GITHUB_REPOSITORY/releases/download/$Tag/dalamud.zip"
$versionInfo.hash = (Get-FileHash "$BuildPath/hashes.json" -Algorithm MD5).Hash

Compress-Archive "$BuildPath/*" dalamud.zip
$versionInfo | ConvertTo-Json | Out-File version.json
