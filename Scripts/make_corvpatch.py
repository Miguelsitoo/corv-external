# language: Python 3.14, file: make_corvpatch.py
# Empaqueta un .corvpatch (ZIP) para Corv External a partir de una carpeta de skin o de una
# lista de archivos. Genera manifest.json con reglas `replace` (+ `fileinfoDrop` opcional) y
# calcula sha256 de cada archivo. Corre en Windows/Linux/macOS: sólo biblioteca estándar.
#
#   py make_corvpatch.py --skin "../../Skins/example-alok" --out example-alok.corvpatch \
#        --target com.dts.freefireth
#
# Estructura de entrada:
#   <skin>/manifest.json      (opcional: id, name, author, character, slot, notes)
#   <skin>/targets.txt        (una ruta destino por línea, relativa al contenedor del juego)
#   <skin>/payload/*          (los archivos que reemplazan al original, en el mismo orden)
import argparse, hashlib, json, os, sys, zipfile, datetime

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for c in iter(lambda: f.read(1 << 20), b""):
            h.update(c)
    return h.hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skin", required=True, help="carpeta de la skin")
    ap.add_argument("--out", required=True, help=".corvpatch de salida")
    ap.add_argument("--target", default="com.dts.freefireth")
    ap.add_argument("--no-fileinfo-drop", action="store_true")
    ap.add_argument("--fileinfo", default="Documents/contentcache/Compulsory/ios/fileinfo")
    args = ap.parse_args()

    skin = os.path.abspath(args.skin)
    meta_path = os.path.join(skin, "manifest.json")
    meta = {}
    if os.path.exists(meta_path):
        meta = json.load(open(meta_path, encoding="utf-8"))

    tpath = os.path.join(skin, "targets.txt")
    if not os.path.exists(tpath):
        sys.exit("falta targets.txt")
    targets = [l.strip() for l in open(tpath, encoding="utf-8")
               if l.strip() and not l.strip().startswith("#")]

    payload_dir = os.path.join(skin, "payload")
    files = sorted(f for f in os.listdir(payload_dir)) if os.path.isdir(payload_dir) else []
    if not files:
        sys.exit("payload/ vacío")
    if len(files) < len(targets):
        print(f"aviso: {len(targets)} destinos y {len(files)} archivos: se empareja por nombre cuando falte")

    rules = []
    for i, dest in enumerate(targets):
        src = files[i] if i < len(files) else None
        if src is None:
            base = os.path.basename(dest)
            src = next((f for f in files if f == base), None)
        if src is None:
            print("sin archivo para", dest)
            continue
        full = os.path.join(payload_dir, src)
        rules.append({
            "op": "replace",
            "dest": dest,
            "source": f"payload/{src}",
            "sha256": sha256(full),
            "optional": False,
        })
        if not args.no_fileinfo_drop:
            bundle = os.path.basename(dest).split(".")[0]
            rules.append({
                "op": "fileinfoDrop",
                "dest": args.fileinfo,
                "value": bundle,
                "optional": True,
            })

    manifest = {
        "schema": 1,
        "id": meta.get("id", os.path.basename(skin)),
        "name": meta.get("name", os.path.basename(skin)),
        "author": meta.get("author", "—"),
        "targetBundleID": args.target,
        "category": "skin",
        "requiresRestart": meta.get("requiresRestart", True),
        "created": datetime.datetime.now().isoformat(timespec="seconds"),
        "rules": rules,
    }

    with zipfile.ZipFile(args.out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("manifest.json", json.dumps(manifest, indent=1, ensure_ascii=False))
        for f in files:
            z.write(os.path.join(payload_dir, f), f"payload/{f}")
    print(f"listo: {args.out}  ({len(rules)} reglas, {len(files)} archivos)")

if __name__ == "__main__":
    main()
