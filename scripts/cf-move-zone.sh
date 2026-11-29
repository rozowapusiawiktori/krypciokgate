#!/usr/bin/env bash
# Przenosi strefe domeny bota na nowe konto (nowe NS-y) i odtwarza rekordy.
set -uo pipefail

DOMAIN="${1:?podaj domene}"
OLD_KEY="a4f2d1a57b7af30d4bcd3d8bf60ed6f3c4b0b"  # placeholder, podmieniane nizej
API=https://api.cloudflare.com/client/v4

F=/opt/krypciokgate/banita.env
NEWE=$(grep -m1 '^CLOUDFLARE_EMAIL=' "$F" | cut -d= -f2-)
NEWK=$(grep -m1 '^CLOUDFLARE_API_KEY=' "$F" | cut -d= -f2-)
NEWH=(-H "Authorization: Bearer $NEWK" -H "Content-Type: application/json")
OLDH=(-H "X-Auth-Email: rohansosahows@hotmail.com" -H "X-Auth-Key: ${OLD_KEY}" -H "Content-Type: application/json")

echo "Nowe konto: $NEWE"
OLDZ=$(curl -s "$API/zones?name=$DOMAIN" "${OLDH[@]}" | python3 -c 'import sys,json;r=json.load(sys.stdin);print((r.get("result") or [{}])[0].get("id") or "")')
echo "Stara strefa: ${OLDZ:-brak}"

if [ -n "$OLDZ" ]; then
	curl -s "$API/zones/$OLDZ/dns_records?per_page=100" "${OLDH[@]}" | python3 -c "
import sys,json
for r in json.load(sys.stdin).get('result') or []:
    print(json.dumps({k:r[k] for k in ('type','name','content','proxied','ttl') if k in r}))
" > /tmp/mv.txt
	echo "Rekordow: $(wc -l < /tmp/mv.txt)"
	SSL=$(curl -s "$API/zones/$OLDZ/settings/ssl" "${OLDH[@]}" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("value","flexible"))')
	curl -s -X DELETE "$API/zones/$OLDZ" "${OLDH[@]}" > /dev/null
	for _ in $(seq 1 30); do
		[ -z "$(curl -s "$API/zones?name=$DOMAIN" "${OLDH[@]}" | python3 -c 'import sys,json;print((json.load(sys.stdin).get("result") or [{}])[0].get("id") or "")')" ] && break
		sleep 2
	done
	echo "Strefa usunieta ze starego konta"
fi

sleep 5
NEW=$(curl -s -X POST "$API/zones" "${NEWH[@]}" --data "{\"name\":\"$DOMAIN\"}")
NZ=$(echo "$NEW" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("id") or "")')
[ -z "$NZ" ] && { echo "BLAD tworzenia: $NEW"; exit 1; }
echo "Nowa strefa: $NZ"

if [ -s /tmp/mv.txt ]; then
	while IFS= read -r line; do
		[ -z "$line" ] && continue
		curl -s -X POST "$API/zones/$NZ/dns_records" "${NEWH[@]}" --data "$line" \
			| python3 -c 'import sys,json;r=json.load(sys.stdin);print("  rekord:", "OK" if r.get("success") else r.get("errors"))'
	done < /tmp/mv.txt
	curl -s -X PATCH "$API/zones/$NZ/settings/ssl" "${NEWH[@]}" --data "{\"value\":\"${SSL:-flexible}\"}" > /dev/null
	curl -s -X PATCH "$API/zones/$NZ/settings/browser_check" "${NEWH[@]}" --data '{"value":"off"}' > /dev/null
fi

echo "-- NOWE NS --"
curl -s "$API/zones/$NZ" "${NEWH[@]}" | python3 -c 'import sys,json;z=json.load(sys.stdin).get("result",{});print("\n".join(z.get("name_servers") or []));print("STATUS",z.get("status"))'
rm -f /tmp/mv.txt
