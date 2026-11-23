#!/usr/bin/env bash
# Smoke test: health -> register -> login -> push one event -> pull -> conflict.
# Requires: curl, python3, and `npm run dev` running (default http://127.0.0.1:8787).
#
#   bash scripts/smoke.curl.sh
#   BASE=http://127.0.0.1:8787 bash scripts/smoke.curl.sh
set -uo pipefail

BASE="${BASE:-http://127.0.0.1:8787}"
EMAIL="smoke+$(date +%s)@example.com"
PASSWORD="smoke-test-password-1"
DEVICE_ID="device-windows-smoke-$(date +%s)"
CAL_ID="cal-$(date +%s)"
EVENT_ID="evt-$(date +%s)"
NOW=$(( $(date +%s) * 1000 ))

FAILURES=0
STATUS=""
BODY=""

step() { printf '\n== %s\n' "$1"; }
pass() { printf '  PASS  %s\n' "$1"; }
fail() { FAILURES=$((FAILURES + 1)); printf '  FAIL  %s\n' "$1"; }
check() { if [ "$1" = "$2" ]; then pass "$3"; else fail "$3 (expected [$2], got [$1])"; fi; }
op_id() { python3 -c 'import uuid;print(uuid.uuid4().hex)'; }

json_get() {
  python3 - "$1" <<'PY'
import json, sys
data = json.load(sys.stdin)
for part in sys.argv[1].split('.'):
    data = data[int(part)] if part.isdigit() else data[part]
print("null" if data is None else data)
PY
}

http() {
  local method=$1 path=$2 token=${3:-} body=${4:-}
  local out
  if [ -n "$body" ]; then
    if [ -n "$token" ]; then
      out=$(curl -sS -X "$method" "$BASE$path" -H 'content-type: application/json' \
        -H "authorization: Bearer $token" -d "$body" -w $'\n%{http_code}')
    else
      out=$(curl -sS -X "$method" "$BASE$path" -H 'content-type: application/json' \
        -d "$body" -w $'\n%{http_code}')
    fi
  else
    if [ -n "$token" ]; then
      out=$(curl -sS -X "$method" "$BASE$path" -H "authorization: Bearer $token" -w $'\n%{http_code}')
    else
      out=$(curl -sS -X "$method" "$BASE$path" -w $'\n%{http_code}')
    fi
  fi
  STATUS="${out##*$'\n'}"
  BODY="${out%$'\n'*}"
}

step "health: $BASE/v1/health"
http GET /v1/health
check "$STATUS" "200" "status 200"
check "$(printf '%s' "$BODY" | json_get status)" "ok" "status=ok"
if [ "$STATUS" != "200" ]; then
  echo "worker unreachable; start 'npm run dev' first" >&2
  exit 1
fi

step "register: $EMAIL"
http POST /v1/auth/register "" "$(cat <<JSON
{"email":"$EMAIL","password":"$PASSWORD","device":{"id":"$DEVICE_ID","name":"Smoke Windows","platform":"windows","appVersion":"0.0.1"},"defaultTimezone":"Asia/Shanghai"}
JSON
)"
check "$STATUS" "201" "status 201"
ACCESS=$(printf '%s' "$BODY" | json_get accessToken)
REFRESH=$(printf '%s' "$BODY" | json_get refreshToken)
check "$(printf '%s' "$BODY" | json_get user.email)" "$EMAIL" "user.email"
check "$(printf '%s' "$BODY" | json_get device.id)" "$DEVICE_ID" "device.id"

step "login: same device, refresh token rotates"
http POST /v1/auth/login "" "$(cat <<JSON
{"email":"$EMAIL","password":"$PASSWORD","device":{"id":"$DEVICE_ID","name":"Smoke Windows","platform":"windows","appVersion":"0.0.1"}}
JSON
)"
check "$STATUS" "200" "status 200"
NEW_REFRESH=$(printf '%s' "$BODY" | json_get refreshToken)
ACCESS=$(printf '%s' "$BODY" | json_get accessToken)
if [ "$NEW_REFRESH" != "$REFRESH" ]; then pass "refreshToken rotated"; else fail "refreshToken rotated"; fi

step "push: calendar + event in one atomic batch"
http POST /v1/sync "$ACCESS" "$(cat <<JSON
{"deviceId":"$DEVICE_ID","atomic":true,"ops":[
 {"clientOpId":"$(op_id)","entity":"calendar","op":"upsert","id":"$CAL_ID","baseRev":null,"clientUpdatedAt":$NOW,
  "data":{"id":"$CAL_ID","name":"Smoke calendar","color":"#3B82F6","sortOrder":0,"isVisible":true,"isDefault":true,"createdAt":$NOW,"updatedAt":$NOW}},
 {"clientOpId":"$(op_id)","entity":"event","op":"upsert","id":"$EVENT_ID","baseRev":null,"clientUpdatedAt":$NOW,
  "data":{"id":"$EVENT_ID","calendarId":"$CAL_ID","title":"Smoke event","description":"created by scripts/smoke.curl.sh","location":null,
   "startUtc":$NOW,"endUtc":$((NOW + 3600000)),"timezone":"Asia/Shanghai","isAllDay":false,"rrule":null,"tagIds":[],
   "reminders":[{"id":"rem-1","minutesBefore":10,"enabled":true}],"status":"confirmed","createdAt":$NOW,"updatedAt":$NOW}}
]}
JSON
)"
check "$STATUS" "200" "status 200"
check "$(printf '%s' "$BODY" | json_get committed)" "True" "committed=true"
check "$(printf '%s' "$BODY" | json_get results.0.status)" "applied" "calendar applied"
check "$(printf '%s' "$BODY" | json_get results.1.status)" "applied" "event applied"
EVENT_REV=$(printf '%s' "$BODY" | json_get results.1.rev)
if [ "$EVENT_REV" -gt 0 ] 2>/dev/null; then pass "event rev=$EVENT_REV"; else fail "event rev assigned"; fi

step "pull: since=0 returns both documents"
http GET "/v1/sync?since=0&limit=200" "$ACCESS"
check "$STATUS" "200" "status 200"
check "$(printf '%s' "$BODY" | json_get changes.0.entity)" "calendar" "calendar change first"
check "$(printf '%s' "$BODY" | json_get changes.1.entity)" "event" "event change second"
check "$(printf '%s' "$BODY" | json_get changes.1.id)" "$EVENT_ID" "event id round-trips"
check "$(printf '%s' "$BODY" | json_get changes.1.deleted)" "False" "event not deleted"
check "$(printf '%s' "$BODY" | json_get changes.1.data.title)" "Smoke event" "event title round-trips"
check "$(printf '%s' "$BODY" | json_get changes.1.data.reminders.0.minutesBefore)" "10" "reminder round-trips"
CURSOR=$(printf '%s' "$BODY" | json_get nextCursor)
if [ "$CURSOR" -ge "$EVENT_REV" ]; then pass "nextCursor=$CURSOR >= event rev"; else fail "nextCursor advanced"; fi

step "pull: pagination (limit=1)"
http GET "/v1/sync?since=0&limit=1" "$ACCESS"
check "$(printf '%s' "$BODY" | json_get changes.0.entity)" "calendar" "page 1 = calendar"
check "$(printf '%s' "$BODY" | json_get hasMore)" "True" "hasMore=true"

step "conflict: stale baseRev must not overwrite"
http POST /v1/sync "$ACCESS" "$(cat <<JSON
{"deviceId":"$DEVICE_ID","atomic":false,"ops":[
 {"clientOpId":"$(op_id)","entity":"event","op":"upsert","id":"$EVENT_ID","baseRev":$((EVENT_REV - 1)),"clientUpdatedAt":$((NOW + 1000)),
  "data":{"id":"$EVENT_ID","calendarId":"$CAL_ID","title":"Stale overwrite attempt","startUtc":$NOW,"endUtc":$((NOW + 3600000)),
   "timezone":"Asia/Shanghai","isAllDay":false,"tagIds":[],"reminders":[],"status":"confirmed","createdAt":$NOW,"updatedAt":$((NOW + 1000))}}
]}
JSON
)"
check "$STATUS" "200" "status 200"
check "$(printf '%s' "$BODY" | json_get results.0.status)" "conflict" "status=conflict"
check "$(printf '%s' "$BODY" | json_get results.0.currentRev)" "$EVENT_REV" "currentRev is the live rev"
check "$(printf '%s' "$BODY" | json_get results.0.serverDocument.title)" "Smoke event" "serverDocument returned"
check "$(printf '%s' "$BODY" | json_get results.0.rev)" "null" "no new rev assigned"

step "auth: unauthenticated pull is 401"
http GET /v1/sync
check "$STATUS" "401" "status 401"
check "$(printf '%s' "$BODY" | json_get code)" "unauthorized" "code=unauthorized"

printf '\n'
if [ "$FAILURES" -eq 0 ]; then
  printf 'SMOKE TEST PASSED\n'
  exit 0
fi
printf 'SMOKE TEST FAILED (%s assertion(s))\n' "$FAILURES"
exit 1
