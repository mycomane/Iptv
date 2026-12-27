"""Crée le groupe de test interne et y ajoute le titulaire du compte Apple.

Peut être relancé sans rien créer en double. N'affiche ni nom ni courriel.
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

import jwt

GROUP = "Moi"
now = int(time.time())
token = jwt.encode(
    {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 300, "aud": "appstoreconnect-v1"},
    open(sys.argv[1]).read(), algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})


def call(path, body=None):
    r = urllib.request.Request(
        "https://api.appstoreconnect.apple.com/v1/" + path,
        data=body and json.dumps({"data": body}).encode(),
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        text = urllib.request.urlopen(r, timeout=30).read()
        return json.loads(text)["data"] if text else None
    except urllib.error.HTTPError as e:
        errors = json.loads(e.read() or b"{}").get("errors", [])
        why = "; ".join(f"{x.get('code')} {x.get('detail')}" for x in errors)
        sys.exit(f"Apple refuse {path.split('?')[0]} : {e.code} " + re.sub(r"\S+@\S+", "(courriel)", why))


app = next(a for a in call("apps?filter[bundleId]=com.mycomane.iptv")
           if a["attributes"]["bundleId"] == "com.mycomane.iptv")
groups = [g for g in call(f"apps/{app['id']}/betaGroups?limit=50")
          if g["attributes"]["name"] == GROUP and g["attributes"]["isInternalGroup"]]
group = groups[0] if groups else call("betaGroups", {
    "type": "betaGroups",
    "attributes": {"name": GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True},
    "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}}}})
print("Groupe :", "déjà là" if groups else "créé",
      "/ toutes les versions :", group["attributes"].get("hasAccessToAllBuilds"))

holders = [u for u in call("users?limit=200") if "ACCOUNT_HOLDER" in u["attributes"]["roles"]]
if len(holders) != 1:
    sys.exit(f"Titulaires trouvés : {len(holders)}")
me = holders[0]["attributes"]
members = call(f"betaGroups/{group['id']}/betaTesters?limit=200")
if any((m["attributes"].get("email") or "").lower() == me["username"].lower() for m in members):
    print("Testeur : déjà là")
else:
    call("betaTesters", {
        "type": "betaTesters",
        "attributes": {"email": me["username"], "firstName": me["firstName"], "lastName": me["lastName"]},
        "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}}})
    print("Testeur : ajouté")

for b in call(f"builds?filter[app]={app['id']}&limit=5"):
    print("Version reçue :", b["attributes"]["version"], b["attributes"]["processingState"])
