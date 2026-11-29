param(
    [string]$Version,
    [int]$BuildNumber = 0
)

$ErrorActionPreference = 'Stop'
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..')
$pubspecPath = Join-Path $repoRoot 'pubspec.yaml'

function Set-Utf8NoBom([string]$Path, [string]$Content) {
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

$match = Select-String -Path $pubspecPath -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
if (-not $match) { throw 'pubspec.yaml does not contain a valid semantic version.' }

$pubspecVersion = $match.Matches[0].Groups[1].Value
$pubspecBuild = [int]$match.Matches[0].Groups[2].Value
$resolvedVersion = if ($Version) { $Version } else { $pubspecVersion }
$resolvedBuild = if ($BuildNumber -gt 0) { $BuildNumber } else { $pubspecBuild }

if ($resolvedVersion -ne $pubspecVersion -or $resolvedBuild -ne $pubspecBuild) {
    throw "Requested version $resolvedVersion+$resolvedBuild does not match pubspec.yaml $pubspecVersion+$pubspecBuild."
}

$appVersionPath = Join-Path $repoRoot 'lib\services\app_version.dart'
$appVersion = [System.IO.File]::ReadAllText($appVersionPath)
$appVersion = [regex]::Replace($appVersion, "static const version = '[^']+';", "static const version = '$resolvedVersion';")
$appVersion = [regex]::Replace($appVersion, "static const build = '[^']+';", "static const build = '$resolvedBuild';")
Set-Utf8NoBom $appVersionPath $appVersion

$geocodingPath = Join-Path $repoRoot 'lib\services\geocoding_service.dart'
$geocoding = [System.IO.File]::ReadAllText($geocodingPath)
$geocoding = [regex]::Replace($geocoding, 'JourneySync/\d+\.\d+\.\d+', "JourneySync/$resolvedVersion")
Set-Utf8NoBom $geocodingPath $geocoding

$siteContentPath = Join-Path $repoRoot 'landing\src\data\site-content.ts'
$siteContent = [System.IO.File]::ReadAllText($siteContentPath)
$siteContent = [regex]::Replace($siteContent, "export const appVersion = 'v[^']+';", "export const appVersion = 'v$resolvedVersion';")
Set-Utf8NoBom $siteContentPath $siteContent

Write-Host "Synchronized JourneySync version $resolvedVersion+$resolvedBuild from pubspec.yaml."
