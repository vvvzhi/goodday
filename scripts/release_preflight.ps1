# Release preflight for GoodDay (P1-5 / P1-7).
#
# Catches the failure modes that are *silent*: they do not break the build, they
# only surface later as an install error (0x80073CFB / 0x80073D06 / 0x800B0109)
# or as a client that quietly ignores writes because it points at a placeholder
# server. Every check below either fails hard or warns with a clear label.
#
# Usage (from the repo root):
#   powershell -ExecutionPolicy Bypass -File scripts/release_preflight.ps1
#   powershell -ExecutionPolicy Bypass -File scripts/release_preflight.ps1 -Release
#
# -Release turns warnings about signing material into hard errors, i.e. it must be
# used before an actual public release. Without it the script is safe to run on any
# developer machine (debug-signing fallback is allowed).
#
# Deliberately ASCII-only: Windows PowerShell 5.1 reads BOM-less files as ANSI and
# would mojibake any non-ASCII text in here.

param(
    [switch]$Release
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot

$failures = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Fail([string]$message) {
    $script:failures.Add($message)
    Write-Host "[FAIL] $message" -ForegroundColor Red
}

function Warn([string]$message) {
    $script:warnings.Add($message)
    Write-Host "[WARN] $message" -ForegroundColor Yellow
}

# Environment-readiness problems (no production IDs yet, no keystore on this machine)
# are only fatal for an actual release. Internal inconsistencies (contract copy, version
# arithmetic, committed signing material) are always fatal: they mean the repo itself is
# wrong, not that this machine is unprepared.
function EnvProblem([string]$message) {
    if ($Release) { Fail $message } else { Warn $message }
}

function Ok([string]$message) {
    Write-Host "[ OK ] $message" -ForegroundColor Green
}

function Section([string]$title) {
    Write-Host ''
    Write-Host "-- $title" -ForegroundColor Cyan
}

try {
    # ---------------------------------------------------------------- contract
    Section 'contract (openapi.yaml)'
    $specRoot = 'openapi.yaml'
    $specCopy = 'app/tool/openapi_gen/openapi.yaml'
    if (-not (Test-Path $specRoot)) {
        Fail "missing $specRoot"
    }
    elseif (-not (Test-Path $specCopy)) {
        Fail "missing $specCopy (regenerate the client)"
    }
    else {
        $rootHash = (Get-FileHash $specRoot -Algorithm SHA256).Hash
        $copyHash = (Get-FileHash $specCopy -Algorithm SHA256).Hash
        if ($rootHash -eq $copyHash) {
            Ok 'generator copy matches the contract'
        }
        else {
            Fail "openapi.yaml != $specCopy ; edit the contract then run app/tool/openapi_gen/scripts/generate.ps1"
        }
    }

    # ----------------------------------------------------------------- backend
    Section 'backend (wrangler.toml)'
    $wranglerPath = 'backend/wrangler.toml'
    if (-not (Test-Path $wranglerPath)) {
        Fail "missing $wranglerPath"
    }
    else {
        $wrangler = Get-Content $wranglerPath -Encoding UTF8 -Raw

        $placeholders = [regex]::Matches($wrangler, 'REPLACE_WITH_[A-Z0-9_]+') |
            ForEach-Object { $_.Value } | Select-Object -Unique
        if ($placeholders) {
            EnvProblem ("wrangler.toml still has placeholders: " + ($placeholders -join ', ') + " -- fill in the output of 'npx wrangler d1 create' / 'npx wrangler kv namespace create'")
        }
        else {
            Ok 'no REPLACE_WITH_* placeholders'
        }

        # Production must not carry the dev JWT secret; it belongs in `wrangler secret`.
        # The block ends at the next line whose first char is `[` (a table header).
        # Anchoring on the line start matters: inline arrays such as
        # `routes = [{ pattern = "api.example.com", custom_domain = true }]`
        # also contain `[`, and the old `[^\[]*` pattern cut the block off
        # right there (CORS_ORIGINS then looked "missing").
        $prodBlock = [regex]::Match($wrangler, '(?ms)^\[env\.production\][^\n]*\n(?:(?!^\[).*\n?)*')
        if (-not $prodBlock.Success) {
            Fail '[env.production] block missing from wrangler.toml'
        }
        else {
            if ($prodBlock.Value -match 'JWT_SECRET\s*=') {
                Fail 'JWT_SECRET is set in [env.production]; use `wrangler secret put JWT_SECRET --env production`'
            }
            else {
                Ok 'JWT_SECRET is not baked into [env.production]'
            }

            $corsMatch = [regex]::Match($prodBlock.Value, 'CORS_ORIGINS\s*=\s*"([^"]*)"')
            if (-not $corsMatch.Success) {
                Fail 'CORS_ORIGINS missing from [env.production]'
            }
            else {
                $cors = $corsMatch.Groups[1].Value
                if ($cors -match 'localhost' -or $cors -match '127\.0\.0\.1') {
                    Fail "production CORS_ORIGINS still points at localhost: $cors"
                }
                elseif ($cors -notmatch '^https://') {
                    Fail "production CORS_ORIGINS must use https: $cors"
                }
                else {
                    Ok "production CORS_ORIGINS = $cors"
                }
            }

            # Production must be reachable on a hostname we control. A workers.dev
            # entry point silently breaks on networks that reset the SNI, which is
            # exactly how the original deployment "worked" while being unusable.
            $routesMatch = [regex]::Match($prodBlock.Value, '(?m)^\s*routes\s*=\s*(.+)$')
            if (-not $routesMatch.Success) {
                EnvProblem 'no `routes` in [env.production]; production has no custom domain (workers.dev only)'
            }
            else {
                $routeText = $routesMatch.Groups[1].Value
                $hosts = [regex]::Matches($routeText, 'pattern\s*=\s*"([^"]+)"') |
                    ForEach-Object { $_.Groups[1].Value }
                if (-not $hosts) {
                    EnvProblem "cannot read a pattern from [env.production] routes: $routeText"
                }
                elseif ($hosts | Where-Object { $_ -like '*.workers.dev' }) {
                    Fail "[env.production] routes still point at workers.dev: $($hosts -join ', ')"
                }
                elseif ($routeText -notmatch 'custom_domain\s*=\s*true') {
                    EnvProblem "[env.production] routes are not custom domains; a plain zone route needs a proxied DNS record: $routeText"
                }
                else {
                    Ok "production custom domain = $($hosts -join ', ')"
                }
            }
        }
    }

    # ------------------------------------------------------------------ version
    Section 'version (pubspec.yaml vs msix_version)'
    $pubspec = Get-Content 'app/pubspec.yaml' -Encoding UTF8 -Raw
    $versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$')
    $msixMatch = [regex]::Match($pubspec, '(?m)^\s*msix_version:\s*(\d+)\.(\d+)\.(\d+)\.(\d+)\s*$')
    if (-not $versionMatch.Success) {
        Fail 'pubspec.yaml is missing a `version: X.Y.Z+N` line'
    }
    elseif (-not $msixMatch.Success) {
        Fail 'pubspec.yaml is missing `msix_config.msix_version: A.B.C.D`'
    }
    else {
        $minor = [int]$versionMatch.Groups[2].Value
        $patch = [int]$versionMatch.Groups[3].Value
        $build = [int]$versionMatch.Groups[4].Value
        $expected = "1.$minor.$patch.$build"
        $actual = $msixMatch.Groups[0].Value.Trim() -replace '^msix_version:\s*', ''
        if ($actual -ne $expected) {
            Fail "msix_version is $actual but BUILD.md section 1 asks for $expected (1.<minor>.<patch>.<build> of $($versionMatch.Groups[1].Value).$minor.$patch+$build)"
        }
        else {
            Ok "msix_version $actual matches pubspec version $($versionMatch.Groups[1].Value).$minor.$patch+$build"
        }

        if ([int]$versionMatch.Groups[1].Value -eq 0 -and $Release) {
            Warn 'pubspec major version is still 0; fine for internal builds, bump before a public release'
        }
    }

    # ------------------------------------------------------------ android signs
    Section 'android signing'
    $keyProperties = 'app/android/key.properties'
    $hasKeyProperties = $false
    if (Test-Path $keyProperties) {
        $props = Get-Content $keyProperties -Encoding UTF8 -Raw
        if ($props -match 'change-me') {
            Fail 'app/android/key.properties still contains the example passwords (change-me)'
        }
        elseif ($props -match '(?m)^\s*storeFile\s*=\s*(\S+)\s*$') {
            $storeFile = $Matches[1]
            $resolved = Join-Path 'app/android/app' $storeFile
            if (Test-Path $resolved) {
                $hasKeyProperties = $true
                Ok "key.properties points at $storeFile"
            }
            else {
                Fail "keystore not found: $resolved (storeFile is relative to app/android/app)"
            }
        }
        else {
            Fail 'app/android/key.properties has no storeFile line'
        }
    }
    else {
        $envKeys = @(
            'GOODDAY_KEYSTORE_PATH',
            'GOODDAY_STORE_PASSWORD',
            'GOODDAY_KEY_ALIAS',
            'GOODDAY_KEY_PASSWORD'
        ) | Where-Object { -not [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($_)) }
        if ($envKeys.Count -eq 4) {
            $hasKeyProperties = $true
            Ok 'release signing comes from GOODDAY_* environment variables'
        }
        else {
            $message = 'no release signing configured: APK/AAB will fall back to the debug certificate'
            EnvProblem $message
        }
    }

    # -------------------------------------------------- android manifest (net)
    Section 'android manifest (network)'
    $androidManifest = 'app/android/app/src/main/AndroidManifest.xml'
    if (-not (Test-Path $androidManifest)) {
        Fail "missing $androidManifest"
    }
    else {
        $manifestText = Get-Content $androidManifest -Encoding UTF8 -Raw
        # Flutter's template only declares INTERNET in the debug/profile manifests.
        # Release builds do not merge those, so a missing declaration makes every
        # login/sync fail with a connection error while debug builds keep working.
        if ($manifestText -notmatch 'android\.permission\.INTERNET') {
            Fail 'main AndroidManifest.xml is missing android.permission.INTERNET (release APK cannot reach the API)'
        }
        else {
            Ok 'release manifest declares android.permission.INTERNET'
        }
    }

    # ---------------------------------------------------------- msix publisher
    Section 'windows signing'
    $publisherMatch = [regex]::Match($pubspec, '(?m)^\s*publisher:\s*(.+?)\s*$')
    if ($publisherMatch.Success) {
        Ok "msix_config.publisher = $($publisherMatch.Groups[1].Value)"
        if (-not $Release) {
            Write-Host '       remember: `dart run msix:create` needs --certificate-path,' -ForegroundColor DarkGray
            Write-Host '       otherwise msix falls back to its own test certificate and rewrites Publisher.' -ForegroundColor DarkGray
        }
    }
    else {
        Warn 'msix_config.publisher is missing from pubspec.yaml'
    }

    # ------------------------------------------------------- no secrets staged
    Section 'git (signing material)'
    # `git status` never lists ignored files, so "not in status" proves nothing.
    # What matters: (a) the ignore rules actually match these paths, and
    # (b) nobody force-added them (`git add -f` bypasses .gitignore).
    $candidates = @(
        'app/android/key.properties',
        'app/android/goodday-release.jks',
        'goodday-signing.pfx',
        'goodday-signing.cer',
        'app/goodday.keystore'
    )
    $unanchored = @()
    foreach ($path in $candidates) {
        git check-ignore -q -- $path
        if ($LASTEXITCODE -ne 0) { $unanchored += $path }
    }
    if ($unanchored) {
        Fail ("these paths are NOT covered by .gitignore: " + ($unanchored -join ', '))
    }
    else {
        Ok "all $($candidates.Count) signing paths are ignored"
    }

    $tracked = git ls-files |
        Where-Object { $_ -match '\.(jks|keystore|p12|pfx|cer)$' -or $_ -match 'key\.properties$' }
    if ($tracked) {
        Fail ("signing material is tracked (git add -f bypassed .gitignore):`n" + ($tracked -join "`n"))
    }
    else {
        Ok 'no signing material tracked'
    }

    # ------------------------------------------------------------------ result
    Write-Host ''
    if ($failures.Count -gt 0) {
        Write-Host "PREFLIGHT FAILED: $($failures.Count) error(s), $($warnings.Count) warning(s)" -ForegroundColor Red
        exit 1
    }
    if ($warnings.Count -gt 0) {
        Write-Host "PREFLIGHT PASSED with $($warnings.Count) warning(s)" -ForegroundColor Yellow
    }
    else {
        Write-Host 'PREFLIGHT PASSED' -ForegroundColor Green
    }
    exit 0
}
finally {
    Pop-Location
}
