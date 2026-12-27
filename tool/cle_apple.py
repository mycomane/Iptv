"""Retrouve la clé .p8 dans ASC_KEY_P8, même recopiée sous une forme inhabituelle.

L'écrit dans le fichier donné. Si elle est introuvable, décrit la forme du texte
reçu sans jamais en montrer le contenu.
"""
import base64
import os
import re
import sys

raw = os.environ.get("ASC_KEY_P8", "").strip().lstrip("\ufeff")


def pem(text):
    """La clé remise au propre, ou None."""
    m = re.search(r"BEGIN PRIVATE KEY-*(.*?)-*END PRIVATE KEY", text, re.S)
    body = re.sub(r"[^A-Za-z0-9+/=]", "", m.group(1) if m else text)
    if not body.startswith("MI") or not 150 <= len(body) <= 400:
        return None
    lines = [body[i:i + 64] for i in range(0, len(body), 64)]
    return "\n".join(["-----BEGIN PRIVATE KEY-----", *lines, "-----END PRIVATE KEY-----", ""])


def forms(text, depth=2):
    yield text
    if depth == 0:
        return
    found = []
    # Aperçu lu en UTF-16 : les lettres sont regroupées deux par deux.
    for enc in ("utf-16-le", "utf-16-be"):
        found.append(text.encode(enc, "surrogatepass"))
    try:
        found.append(base64.b64decode(re.sub(r"\s", "", text), validate=True))
    except ValueError:
        pass
    for data in found:
        for enc in ("utf-8", "utf-16-le", "utf-16-be"):
            try:
                yield from forms(data.decode(enc).lstrip("\ufeff"), depth - 1)
            except UnicodeDecodeError:
                pass


for form in forms(raw):
    if key := pem(form):
        open(sys.argv[1], "w").write(key)
        sys.exit()

print("ASC_KEY_P8 : clé introuvable")
print("  longueur :", len(raw), "(environ 350 attendus)")
print("  lignes :", len(raw.splitlines()))
print("  caractères hors ASCII :", sum(ord(c) > 127 for c in raw))
print("  début du base64 attendu :", raw.startswith("LS0tLS1CRUdJTi"))
print("  ressemble à du base64 :", bool(re.fullmatch(r"[A-Za-z0-9+/=\s]+", raw)))
print("  ressemble à un nom de fichier :", bool(re.search(r"\.(p8|txt)$", raw)))
sys.exit(1)
