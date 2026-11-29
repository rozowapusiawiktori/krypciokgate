#!/usr/bin/env bash
# Odtwarza strefe domeny bota na aktywnym (nowym) koncie z pelnym zestawem rekordow.
set -uo pipefail
DOMAIN="${1:?podaj domene}"
API=https://api.cloudflare.com/client/v4
F=/opt/krypciokgate/banita.env
K=$(grep -m1 '^CLOUDFLARE_API_KEY=' "$F" | cut -d= -f2-)
TUN=$(grep -m1 '^CLOUDFLARE_TUNNEL_HOST=' "$F" | cut -d= -f2-)
H=(-H "Authorization: Bearer $K" -H "Content-Type: application/json")

ACC=$(curl -s "$API/accounts" "${H[@]}" | python3 -c 'import sys,json;print((json.load(sys.stdin).get("result") or [{}])[0].get("id") or "")')
echo "account: $ACC  tunel: $TUN"

EX=$(curl -s "$API/zones?name=$DOMAIN" "${H[@]}" | python3 -c 'import sys,json;print((json.load(sys.stdin).get("result") or [{}])[0].get("id") or "")')
if [ -n "$EX" ]; then
	echo "strefa juz istnieje: $EX"
else
	R=$(curl -s -X POST "$API/zones" "${H[@]}" --data "{\"name\":\"$DOMAIN\",\"jump_start\":false,\"account\":{\"id\":\"$ACC\"}}")
	EX=$(echo "$R" | python3 -c 'import sys,json;print((json.load(sys.stdin).get("result") or {}).get("id") or "")')
	[ -z "$EX" ] && { echo "BLAD: $R"; exit 1; }
	echo "utworzono strefe: $EX"
fi

echo "-- rekordy --"
curl -s -X POST "$API/zones/$EX/dns_records" "${H[@]}" \
	--data "{\"type\":\"CNAME\",\"name\":\"bot\",\"content\":\"$TUN\",\"proxied\":true,\"ttl\":1}" \
	| python3 -c 'import sys,json;r=json.load(sys.stdin);print("bot:", "OK" if r.get("success") else r.get("errors"))'
curl -s -X POST "$API/zones/$EX/dns_records" "${H[@]}" \
	--data "{\"type\":\"CNAME\",\"name\":\"@\",\"content\":\"$TUN\",\"proxied\":true,\"ttl\":1}" \
	| python3 -c 'import sys,json;r=json.load(sys.stdin);print("@:", "OK" if r.get("success") else r.get("errors"))'

echo "-- ustawienia --"
curl -s -X PATCH "$API/zones/$EX/settings/ssl" "${H[@]}" --data '{"value":"flexible"}' > /dev/null
curl -s -X PATCH "$API/zones/$EX/settings/always_use_https" "${H[@]}" --data '{"value":"on"}' > /dev/null
curl -s -X PATCH "$API/zones/$EX/settings/browser_check" "${H[@]}" --data '{"value":"off"}' > /dev/null
curl -s -X PATCH "$API/zones/$EX/settings/security_level" "${H[@]}" --data '{"value":"medium"}' > /dev/null

echo "-- NS --"
curl -s "$API/zones/$EX" "${H[@]}" | python3 -c 'import sys,json;z=json.load(sys.stdin).get("result",{});print("\n".join(z.get("name_servers") or []));print("status:",z.get("status"))'
