#!/usr/bin/env bash
# smoke_test.sh — end-to-end REST smoke test of the klb_colibri module.
# Runs over the PUBLIC ORDS host (no VPN needed once the DB module is deployed).
#
# Usage:
#   ./smoke_test.sh
#   ORDS_BASE=https://.../klb_colibri ./smoke_test.sh
#   ./smoke_test.sh <email> <password>   # also login + secured /execute
set -uo pipefail
ORDS_BASE="${ORDS_BASE:-https://goto.dev.popay.hr/apex/brutus_prod/klb_colibri}"
EMAIL="${1:-}"; PASSWORD="${2:-}"
H=(-H "Content-Type: application/json")
code(){ curl -s -o /tmp/klb_o -w '%{http_code}' "${H[@]}" -X POST "$1" -d "$2" --max-time 30; }

echo "ORDS base: $ORDS_BASE"; echo
echo -n "1. public ONB_PLANS                    -> "; code "$ORDS_BASE/public" '{"procedure":"ONB_PLANS","params":{"lang":"fr"}}'; echo
echo -n "2. public ONB_LEGISLATIONS             -> "; code "$ORDS_BASE/public" '{"procedure":"ONB_LEGISLATIONS","params":{"lang":"fr"}}'; echo
echo -n "3. public ONB_SPACE_CHECK              -> "; code "$ORDS_BASE/public" '{"procedure":"ONB_SPACE_CHECK","params":{"identifier":"Acme Test"}}'; echo
echo -n "4. public unknown proc (404)           -> "; code "$ORDS_BASE/public" '{"procedure":"NOPE"}'; echo
echo -n "5. SECURED proc on /public (404)       -> "; code "$ORDS_BASE/public" '{"procedure":"CZ_OVERVIEW"}'; echo
echo -n "6. /execute no token (401)             -> "; code "$ORDS_BASE/execute" '{"procedure":"PING"}'; echo
echo -n "7. /execute bad token (401)            -> "; curl -s -o /dev/null -w '%{http_code}' "${H[@]}" -H "Authorization: Bearer x" -X POST "$ORDS_BASE/execute" -d '{"procedure":"PING"}' --max-time 30; echo
echo -n "8. PUBLIC proc on /execute (404)       -> "; code "$ORDS_BASE/execute" '{"procedure":"ONB_PLANS"}'; echo

if [[ -n "$EMAIL" && -n "$PASSWORD" ]]; then
  echo; echo "9. Login + secured /execute"
  RESP=$(curl -s "${H[@]}" -X POST "$ORDS_BASE/auth/token" -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" --max-time 30)
  TOKEN=$(printf '%s' "$RESP" | tr -d '\n' | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
  if [[ -n "$TOKEN" ]]; then
    AH=(-H "Content-Type: application/json" -H "Authorization: Bearer $TOKEN")
    e(){ curl -s -o /dev/null -w '%{http_code}' "${AH[@]}" -X POST "$ORDS_BASE/execute" -d "$1" --max-time 30; }
    echo -n "   PING (200)                          -> "; e '{"procedure":"PING"}'; echo
    echo -n "   CZ_OVERVIEW (200)                   -> "; e '{"procedure":"CZ_OVERVIEW"}'; echo
    echo -n "   CZ_INVOICE_LIST (403 unless FINANCE)-> "; e '{"procedure":"CZ_INVOICE_LIST"}'; echo
    echo -n "   unknown proc (404)                  -> "; e '{"procedure":"ZZZ"}'; echo
  else
    echo "   (no token — 2FA challenge or bad creds): $RESP"
  fi
fi
echo; echo "Done."
