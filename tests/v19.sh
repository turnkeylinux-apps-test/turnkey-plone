#!/bin/bash
# acceptance test of the Plone appliance, on a booted machine
set -euo pipefail

result=${TKL_TEST_RESULT:?}
password=${TKL_TEST_APP_PASS:?}
host=www.example.com
base=https://$host
work=$(mktemp -d /tmp/plone-v19.XXXXXX)
fail() { echo "plone: $*" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT

web() { curl -ksS -m 90 --resolve "$host:443:127.0.0.1" --resolve "$host:80:127.0.0.1" "$@"; }
code() { web -o /dev/null -w '%{http_code}' "$@"; }
api() { web -H 'Accept: application/json' "$@"; }
wait_up() { for _ in {1..60}; do [ "$(code "$base/" || true)" != 200 ] || return 0; sleep 2; done; fail "no answer"; }

for unit in plone.service apache2.service; do
    systemctl --quiet is-active $unit || fail "$unit not running"
    systemctl --quiet is-enabled $unit || fail "$unit not enabled"
done
wait_up
version=$(/opt/plone/bin/python -c 'from importlib.metadata import version; print(version("Plone"))')
[ "$version" = 6.2.4 ] || fail "unexpected version $version"
[ -z "$(ss -Hltn 'sport = :8080' | grep -v '127.0.0.1:8080')" ] || fail "Zope open to the network"
[ "$(systemctl show -p User --value plone.service)" = plone ] || fail "user of the service"
[ -z "$(find /opt/plone /etc/plone -user plone -print -quit)" ] || fail "Plone can change its own code"
[ "$(stat -c %a /var/lib/plone)" = 750 ] || fail "rights of the database"

# web server
[[ $(web -o /dev/null -w '%{http_code} %{redirect_url}' "http://$host/a?b=c") == "301 $base/a?b=c" ]] \
    || fail "HTTP is not redirected"
web "$base/" >"$work/home.html"
grep -q "$base/login" "$work/home.html" || fail "links of the home page"
! grep -Eq '127\.0\.0\.1|VirtualHost' "$work/home.html" || fail "internal addresses in the home page"
[ "$(code "$base/VirtualHostBase/https/x/VirtualHostRoot/")" = 403 ] || fail "internal paths open"
css=$(grep -oE "$base/[^\"]+\.css[^\"]*" "$work/home.html" | head -1)
[ "$(code "$css")" = 200 ] || fail "style sheet $css"

# login: with the password of the first boot only
token() { api -H 'Content-Type: application/json' "$base/@login" \
    -d "$(python3 -c 'import json,sys; print(json.dumps({"login": "admin", "password": sys.argv[1]}))' "$1")" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin).get("token", ""))'; }
[ -z "$(token turnkey)" ] || fail "build time password accepted"
web -c "$work/cookies" -o "$work/login.html" "$base/login"
auth=$(python3 - "$work/login.html" <<'PY'
import sys
from html.parser import HTMLParser
class P(HTMLParser):
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "input" and a.get("name") == "_authenticator" and not self.found:
            self.found = a["value"]
p = P(); p.found = ""; p.feed(open(sys.argv[1]).read()); print(p.found)
PY
)
web -L -b "$work/cookies" -c "$work/cookies" -o "$work/in.html" "$base/login" \
    --data-urlencode __ac_name=admin --data-urlencode "__ac_password=$password" \
    --data-urlencode "_authenticator=$auth" --data-urlencode 'buttons.login=Log in'
grep -q __ac "$work/cookies" || fail "login form refused"
for p in @@overview-controlpanel @@usergroup-userprefs @@mail-controlpanel ++add++Document; do
    [ "$(code -b "$work/cookies" "$base/$p")" = 200 ] || fail "$p"
    [ "$(code "$base/$p")" != 200 ] || fail "$p open to anybody"
done

# a page: private, then published, found by the search, in an address with a space
A=(-u "admin:$password" -H 'Content-Type: application/json')
word=turnkeytest$$
api "${A[@]}" "$base/" -d "{\"@type\": \"Document\", \"id\": \"$word\", \"title\": \"$word àèì €\",
    \"text\": {\"data\": \"<p>text-$word</p>\", \"content-type\": \"text/html\"}}" >"$work/new.json"
[ "$(code "$base/$word")" != 200 ] || grep -q login <(web "$base/$word") || fail "private page open"
! web "$base/$word" | grep -q "text-$word" || fail "private page shown"
api "${A[@]}" -X POST "$base/$word/@workflow/publish" >/dev/null
web "$base/$word" | grep -q "text-$word" || fail "published page not shown"
[ "$(code "$base/$word?a=b%20c%3Fd")" = 200 ] || fail "query string"
[ "$(code "$base/no%20page%3F")" = 404 ] || fail "address with a space"
web "$base/@@search?SearchableText=$word" | grep "href=\"$base/$word" >/dev/null || fail "search"

# image: upload, resized copy (Pillow), blob on disk
/opt/plone/bin/python - "$work/i.png" <<'PY'
import sys
from PIL import Image
Image.effect_noise((900, 700), 90).convert("RGB").save(sys.argv[1])
PY
{ printf '{"@type": "Image", "id": "%s-i", "title": "i", "image": {"encoding": "base64", "filename": "i.png", "content-type": "image/png", "data": "' "$word"
  base64 -w0 "$work/i.png"; printf '"}}'; } >"$work/i.json"
api "${A[@]}" "$base/" -d "@$work/i.json" >/dev/null
web -u "admin:$password" -o "$work/s.png" "$base/$word-i/@@images/image/preview"
/opt/plone/bin/python -c "from PIL import Image; import sys; sys.exit(Image.open('$work/s.png').size[0] != 400)" \
    || fail "resized image"

# restart, database clean-up
turnkey-plone-run pack.py | grep -q packed || fail "database clean-up"
systemctl --quiet is-active plone.service || fail "not started again"
wait_up
web "$base/$word" | grep -q "text-$word" || fail "page lost at restart"
api "${A[@]}" -X DELETE "$base/$word"; api "${A[@]}" -X DELETE "$base/$word-i"
[ "$(code "$base/$word")" = 404 ] || fail "page not deleted"
! journalctl -b -u plone.service --no-pager | grep -E 'Traceback|CRITICAL' || fail "errors in the log"

cat >"$result" <<EOF
package_source=PyPI, with the versions pinned by the Plone release
installed_version=$version
runtime_checks=services, HTTPS, login, control panels, page creation and publication, search, image upload and resize, database clean-up, restart
EOF
