<#
  End-to-end smoke test: health -> register -> login -> push -> pull -> conflict.

  Requires `npm run dev` (wrangler dev) in another terminal.
  Usage:
    powershell -ExecutionPolicy Bypass -File .\scripts\smoke.ps1
    powershell -ExecutionPolicy Bypass -File .\scripts\smoke.ps1 -Base http://127.0.0.1:8787
#>
param(
  [string]$Base = 'http://127.0.0.1:8787'
)

$ErrorActionPreference = 'Stop'
$script:Failures = 0

function Write-Step([string]$Message) {
  Write-Host ''
  Write-Host "== $Message" -ForegroundColor Cyan
}

function Assert([bool]$Condition, [string]$Message) {
  if ($Condition) {
    Write-Host "  PASS  $Message" -ForegroundColor Green
  } else {
    $script:Failures += 1
    Write-Host "  FAIL  $Message" -ForegroundColor Red
  }
}

Add-Type -AssemblyName System.Net.Http
$script:HttpClient = New-Object System.Net.Http.HttpClient

function Invoke-Api {
  param(
    [string]$Method,
    [string]$Path,
    [string]$Token,
    $Body
  )
  $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), "$Base$Path")
  $request.Headers.Accept.ParseAdd('application/json')
  if ($Token) {
    $request.Headers.Authorization =
      [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token)
  }
  if ($null -ne $Body) {
    $jsonBody = $Body | ConvertTo-Json -Depth 12 -Compress
    $request.Content = [System.Net.Http.StringContent]::new($jsonBody, [System.Text.Encoding]::UTF8, 'application/json')
  }

  $response = $script:HttpClient.SendAsync($request).GetAwaiter().GetResult()
  $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  $json = $null
  if ($text) {
    try { $json = $text | ConvertFrom-Json } catch { $json = $null }
  }
  $headers = @{}
  foreach ($header in $response.Headers) { $headers[$header.Key.ToLowerInvariant()] = ($header.Value -join ', ') }

  [pscustomobject]@{
    Status  = [int]$response.StatusCode
    Json    = $json
    Headers = $headers
  }
}

function New-OpId { [guid]::NewGuid().ToString('N') }

$now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
$email = "smoke+$now@example.com"
$password = 'smoke-test-password-1'
$deviceId = "device-windows-$now"
$calendarId = "cal-$now"
$eventId = "evt-$now"

Write-Step "health: $Base/v1/health"
$health = Invoke-Api -Method GET -Path '/v1/health'
Assert ($health.Status -eq 200) "status 200 (got $($health.Status))"
Assert ($health.Json.status -eq 'ok') "status=ok"
$serverTime = $null
if ($health.Headers -and $health.Headers['x-server-time']) { $serverTime = $health.Headers['x-server-time'] }
Assert ($null -ne $serverTime) "x-server-time header present"
if ($health.Status -ne 200) { throw 'worker is not reachable; start `npm run dev` first' }

$device = @{ id = $deviceId; name = 'Smoke Windows'; platform = 'windows'; appVersion = '0.0.1' }

Write-Step "register: $email"
$register = Invoke-Api -Method POST -Path '/v1/auth/register' -Body @{
  email           = $email
  password        = $password
  device          = $device
  defaultTimezone = 'Asia/Shanghai'
}
Assert ($register.Status -eq 201) "status 201 (got $($register.Status))"
$accessToken = $register.Json.accessToken
$refreshToken = $register.Json.refreshToken
Assert ($null -ne $accessToken) 'accessToken returned'
Assert ($null -ne $refreshToken) 'refreshToken returned'
Assert ($register.Json.user.email -eq $email) 'user.email matches'
Assert ($register.Json.device.id -eq $deviceId) 'device.id matches'
if ($register.Status -ne 201) { Write-Host ($register.Json | ConvertTo-Json -Depth 8); throw 'register failed' }

Write-Step 'login: same device, rotating the refresh token'
$login = Invoke-Api -Method POST -Path '/v1/auth/login' -Body @{
  email    = $email
  password = $password
  device   = $device
}
Assert ($login.Status -eq 200) "status 200 (got $($login.Status))"
Assert ($login.Json.refreshToken -ne $refreshToken) 'refreshToken rotated'
$accessToken = $login.Json.accessToken
$refreshToken = $login.Json.refreshToken

Write-Step 'push: create calendar + event (atomic)'
$pushBody = @{
  deviceId = $deviceId
  atomic   = $true
  ops      = @(
    @{
      clientOpId      = New-OpId
      entity          = 'calendar'
      op              = 'upsert'
      id              = $calendarId
      baseRev         = $null
      clientUpdatedAt = $now
      data            = @{
        id        = $calendarId
        name      = 'Smoke calendar'
        color     = '#3B82F6'
        sortOrder = 0
        isVisible = $true
        isDefault = $true
        createdAt = $now
        updatedAt = $now
      }
    },
    @{
      clientOpId      = New-OpId
      entity          = 'event'
      op              = 'upsert'
      id              = $eventId
      baseRev         = $null
      clientUpdatedAt = $now
      data            = @{
        id          = $eventId
        calendarId  = $calendarId
        title       = 'Smoke event'
        description = 'created by scripts/smoke.ps1'
        location    = $null
        startUtc    = $now
        endUtc      = $now + 3600000
        timezone    = 'Asia/Shanghai'
        isAllDay    = $false
        rrule       = $null
        tagIds      = @()
        reminders   = @(@{ id = 'rem-1'; minutesBefore = 10; enabled = $true })
        status      = 'confirmed'
        createdAt   = $now
        updatedAt   = $now
      }
    }
  )
}
$push = Invoke-Api -Method POST -Path '/v1/sync' -Token $accessToken -Body $pushBody
$pushResults = @()
if ($push.Json -and $push.Json.results) { $pushResults = @($push.Json.results) }
Assert ($push.Status -eq 200) "status 200 (got $($push.Status))"
Assert ($push.Json.committed -eq $true) 'committed=true'
Assert ($pushResults.Count -eq 2) 'two op results'
if ($pushResults.Count -ge 2) {
  Assert ($pushResults[0].status -eq 'applied') "calendar applied (got $($pushResults[0].status): $($pushResults[0].reason))"
  Assert ($pushResults[1].status -eq 'applied') "event applied (got $($pushResults[1].status): $($pushResults[1].reason))"
} else {
  Assert $false 'op results missing'
}
$eventRev = $null
if ($pushResults.Count -ge 2) { $eventRev = [int]$pushResults[1].rev }
Assert ($null -ne $eventRev -and $eventRev -gt 0) "event rev assigned ($eventRev)"

Write-Step 'pull: since=0 must return both documents'
$pull = Invoke-Api -Method GET -Path '/v1/sync?since=0&limit=200' -Token $accessToken
Assert ($pull.Status -eq 200) "status 200 (got $($pull.Status))"
Assert ($pull.Json.changes.Count -eq 2) "two changes (got $($pull.Json.changes.Count))"
$eventChange = $pull.Json.changes | Where-Object { $_.entity -eq 'event' -and $_.id -eq $eventId } | Select-Object -First 1
Assert ($null -ne $eventChange) 'event present in pull'
Assert ($eventChange.deleted -eq $false) 'event not deleted'
Assert ($eventChange.data.title -eq 'Smoke event') 'event title round-trips'
Assert ($eventChange.data.reminders.Count -eq 1) 'reminders round-trip'
Assert ([int]$pull.Json.nextCursor -ge $eventRev) "nextCursor >= event rev ($($pull.Json.nextCursor))"
Assert ($pull.Json.hasMore -eq $false) 'hasMore=false'

Write-Step 'pull: pagination with limit=1'
$page = Invoke-Api -Method GET -Path '/v1/sync?since=0&limit=1' -Token $accessToken
Assert ($page.Status -eq 200) "status 200 (got $($page.Status))"
Assert ($page.Json.changes.Count -eq 1) 'exactly one change'
Assert ($page.Json.hasMore -eq $true) 'hasMore=true'
Assert ([int]$page.Json.nextCursor -gt 0) 'nextCursor advanced'
$page2 = Invoke-Api -Method GET -Path "/v1/sync?since=$($page.Json.nextCursor)&limit=1" -Token $accessToken
Assert ($page2.Json.changes.Count -eq 1) 'second page has the remaining change'

Write-Step 'conflict: stale baseRev must not overwrite'
$conflictBody = @{
  deviceId = $deviceId
  atomic   = $false
  ops      = @(
    @{
      clientOpId      = New-OpId
      entity          = 'event'
      op              = 'upsert'
      id              = $eventId
      baseRev         = [int]$eventRev - 1
      clientUpdatedAt = $now + 1000
      data            = @{
        id          = $eventId
        calendarId  = $calendarId
        title       = 'Stale overwrite attempt'
        startUtc    = $now
        endUtc      = $now + 3600000
        timezone    = 'Asia/Shanghai'
        isAllDay    = $false
        tagIds      = @()
        reminders   = @()
        status      = 'confirmed'
        createdAt   = $now
        updatedAt   = $now + 1000
      }
    }
  )
}
$conflict = Invoke-Api -Method POST -Path '/v1/sync' -Token $accessToken -Body $conflictBody
$conflictResult = $null
if ($conflict.Json -and $conflict.Json.results -and @($conflict.Json.results).Count -gt 0) { $conflictResult = @($conflict.Json.results)[0] }
Assert ($conflict.Status -eq 200) "status 200 (got $($conflict.Status))"
Assert ($null -ne $conflictResult) 'conflict result present'
if ($null -ne $conflictResult) {
  Assert ($conflictResult.status -eq 'conflict') "status=conflict (got $($conflictResult.status))"
  Assert ([int]$conflictResult.currentRev -eq [int]$eventRev) 'currentRev is the live rev'
  Assert ($conflictResult.serverDocument.title -eq 'Smoke event') 'serverDocument returned'
  Assert ($conflictResult.rev -eq $null) 'no new rev assigned'
}

Write-Step 'atomic rollback: one bad op blocks the good one'
$rollbackBody = @{
  deviceId = $deviceId
  atomic   = $true
  ops      = @(
    @{
      clientOpId      = New-OpId
      entity          = 'tag'
      op              = 'upsert'
      id              = "tag-$now"
      baseRev         = $null
      clientUpdatedAt = $now
      data            = @{
        id        = "tag-$now"
        name      = 'smoke'
        color     = '#10B981'
        createdAt = $now
        updatedAt = $now
      }
    },
    @{
      clientOpId      = New-OpId
      entity          = 'event'
      op              = 'upsert'
      id              = $eventId
      baseRev         = [int]$eventRev - 1
      clientUpdatedAt = $now
      data            = @{
        id          = $eventId
        calendarId  = $calendarId
        title       = 'Rolled back'
        startUtc    = $now
        endUtc      = $now + 1000
        timezone    = 'Asia/Shanghai'
        isAllDay    = $false
        tagIds      = @()
        reminders   = @()
        status      = 'confirmed'
        createdAt   = $now
        updatedAt   = $now
      }
    }
  )
}
$rollback = Invoke-Api -Method POST -Path '/v1/sync' -Token $accessToken -Body $rollbackBody
$rollbackResults = @()
if ($rollback.Json -and $rollback.Json.results) { $rollbackResults = @($rollback.Json.results) }
Assert ($rollback.Status -eq 200) "status 200 (got $($rollback.Status))"
Assert ($rollback.Json.committed -eq $false) 'committed=false'
if ($rollbackResults.Count -ge 2) {
  Assert ($rollbackResults[1].status -eq 'conflict') "conflicting op reported (got $($rollbackResults[1].status))"
} else {
  Assert $false 'rollback op results missing'
}
$after = Invoke-Api -Method GET -Path '/v1/sync?since=0&limit=1000' -Token $accessToken
$tagChange = $after.Json.changes | Where-Object { $_.entity -eq 'tag' } | Select-Object -First 1
Assert ($null -eq $tagChange) 'no tag row was written by the aborted batch'

Write-Step 'auth: unauthenticated pull is 401'
$anon = Invoke-Api -Method GET -Path '/v1/sync?since=0'
Assert ($anon.Status -eq 401) "status 401 (got $($anon.Status))"
Assert ($anon.Json.code -eq 'unauthorized') 'code=unauthorized'

Write-Step 'events: read-only detail includes overrides'
$detail = Invoke-Api -Method GET -Path "/v1/events/$eventId" -Token $accessToken
Assert ($detail.Status -eq 200) "status 200 (got $($detail.Status))"
Assert ($detail.Json.event.title -eq 'Smoke event') 'event title'
Assert ($detail.Json.overrides.Count -eq 0) 'no overrides yet'

Write-Host ''
if ($script:Failures -eq 0) {
  Write-Host 'SMOKE TEST PASSED' -ForegroundColor Green
  exit 0
}
Write-Host "SMOKE TEST FAILED ($script:Failures assertion(s))" -ForegroundColor Red
exit 1
