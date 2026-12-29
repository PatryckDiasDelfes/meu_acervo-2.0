"""Exercise the installed Android APK against the runner's disposable services."""
import json
import os
import re
import shlex
import struct
import subprocess
import tempfile
import time
import urllib.parse
import urllib.request
import uuid
import xml.etree.ElementTree as ET
import zlib
from pathlib import Path

PACKAGE = "app.meuacervo.meu_acervo"
API = "http://127.0.0.1:3000"
AUTH = "http://127.0.0.1:55421/auth/v1"
TITLE = "Livro Android de teste"
PUBLISHER = "Editora Android de teste"
COVER_NAME = "capa-cadastro.png"


def adb(*args):
    return subprocess.check_output(["adb", *args], timeout=25)


def screen():
    adb("shell", "uiautomator", "dump", "/sdcard/acervo-ui.xml")
    return ET.fromstring(adb("shell", "cat", "/sdcard/acervo-ui.xml"))


def center(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
    if x1 < x2 and y1 < y2:
        return (str((x1 + x2) // 2), str((y1 + y2) // 2))
    return None


def visible(*labels, scroll=False, editable=False, field_index=None, timeout=45, resource_id=None):
    deadline = time.monotonic() + timeout
    nodes = []
    while time.monotonic() < deadline:
        try:
            nodes = list(screen().iter("node"))
        except (ET.ParseError, subprocess.SubprocessError):
            continue
        if resource_id:
            for node in nodes:
                if node.get("resource-id", "").split("/")[-1] == resource_id and (point := center(node)):
                    return point
        for label in labels:
            for node in nodes:
                if editable and node.get("class") != "android.widget.EditText":
                    continue
                names = (node.get("text", "") + "\n" + node.get("content-desc", "")).splitlines()
                matches = any(name == label or name.startswith(f"{label}, ")
                              or (editable and label in name) for name in names)
                if matches and node.get("enabled") == "true" and (point := center(node)):
                    return point
        if field_index is not None:
            fields = [point for node in nodes if node.get("class") == "android.widget.EditText"
                      and (point := center(node))]
            if len(fields) > field_index:
                return fields[field_index]
        if scroll:
            size = re.findall(r"(\d+)x(\d+)", adb("shell", "wm", "size").decode())[-1]
            w, h = map(int, size)
            adb("shell", "input", "swipe", str(w // 2), str(h * 7 // 10),
                str(w // 2), str(h * 9 // 20), "420")
    print("Última tela:", [
        (n.get("class"), n.get("resource-id"), n.get("text"),
         n.get("content-desc"), n.get("bounds")) for n in nodes
    ], flush=True)
    raise AssertionError(f"Elemento Android indisponível: {labels}")


def tap(*labels, **options):
    adb("shell", "input", "tap", *visible(*labels, **options))


def enter(label, value, **options):
    tap(label, scroll=True, editable=True, **options)
    adb("shell", "input", "text", value.replace(" ", "%s"))


def request(url, *, body=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    with urllib.request.urlopen(urllib.request.Request(
        url, data=json.dumps(body).encode() if body is not None else None,
        headers=headers,
    ), timeout=15) as response:
        return response.read()


def create_cover(path):
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data)))

    pixels = b"".join(b"\0" + bytes([100, 40 + row % 160, 180]) * 160
                      for row in range(240))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", 160, 240, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b""))


def launch():
    adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity")


def screenshot(label):
    path = Path(os.environ["RUNNER_TEMP"]) / f"acervo-android-{label}.png"
    path.write_bytes(adb("exec-out", "screencap", "-p"))


def main():
    email = f"android-{uuid.uuid4().hex}@example.com"
    password = uuid.uuid4().hex
    session = json.loads(request(f"{AUTH}/signup", body={"email": email, "password": password}))
    token = session["access_token"]
    adb("reverse", "tcp:55421", "tcp:55421")
    adb("reverse", "tcp:3000", "tcp:3000")
    # The generic emulator profile can have a 480px-tall display. At
    # 320dpi the navigation and footer then leave almost no scrollable form.
    adb("shell", "wm", "size", "1080x2160")
    adb("shell", "wm", "density", "360")
    adb("install", "apps/client/build/app/outputs/flutter-apk/app-debug.apk")
    with tempfile.TemporaryDirectory() as directory:
        cover = Path(directory) / COVER_NAME
        create_cover(cover)
        adb("push", str(cover), f"/sdcard/Download/{COVER_NAME}")
    launch()
    visible("Entrar")
    # Use the app's supported callback with the local GoTrue session. This
    # keeps the smoke test focused on the book form and native file picker.
    fragment = urllib.parse.urlencode({
        key: session[key] for key in ("access_token", "refresh_token", "token_type", "expires_in")
    })
    callback = f"app.meuacervo://auth/callback#{fragment}"
    command = f"am start -W -a android.intent.action.VIEW -d {shlex.quote(callback)} {PACKAGE}"
    result = subprocess.run(["adb", "shell", command], stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, timeout=25, check=False)
    assert result.returncode == 0, "Android não abriu o callback de autenticação local"
    visible("Abrir leitura", "Abrir comunidade", "Acervo")
    tap("Acervo", "Ver meu acervo")
    tap("Adicionar primeiro livro", "Adicionar livro")
    enter("Título", TITLE, resource_id="book-title")
    print("Título preenchido no formulário Android.", flush=True)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    tap("Capa do livro, Fechado.", scroll=True)
    tap("Importar arquivo", scroll=True)
    try:
        tap(COVER_NAME, timeout=7)
    except AssertionError:
        tap("Show roots", "Open navigation drawer", "Abrir gaveta", "Mostrar raízes")
        tap("Downloads")
        tap(COVER_NAME)
    if not any("Editora" in (node.get("text", "") + node.get("content-desc", "")).splitlines()
               for node in screen().iter("node")):
        tap("Edição e editora, Fechado.", scroll=True)
    enter("Editora", PUBLISHER, resource_id="book-publisher")
    print("Capa selecionada e editora preenchida no Android.", flush=True)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    tap("Salvar livro")
    visible(TITLE)
    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    tap("Acervo")
    tap(TITLE)
    visible("Exemplares (1)")
    tap("Dados da edição, Fechado.", scroll=True)
    visible(PUBLISHER, scroll=True)
    screenshot("reabertura")
    matches = []
    for collection in json.loads(request(f"{API}/collection/acervos", token=token)):
        url = f"{API}/collection/acervos/{collection['id']}/copies"
        matches.extend(copy for copy in json.loads(request(url, token=token))["items"]
                       if copy["edition"]["title"] == TITLE)
    assert len(matches) == 1, f"Esperado um exemplar, encontrados {len(matches)}"
    assert matches[0]["edition"]["publisher"] == PUBLISHER, "Editora persistida diverge"
    cover = request(f"{API}/collection/copies/{matches[0]['id']}/cover", token=token)
    assert (
        len(cover) >= 20
        and cover[:4] == b"RIFF"
        and cover[8:12] == b"WEBP"
        and int.from_bytes(cover[4:8], "little") == len(cover) - 8
    ), "O endpoint de capa privada não retornou um WebP válido"
    print("APK reaberto: um exemplar, editora persistida e capa privada recuperável.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        if isinstance(error, AssertionError):
            message = str(error).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
            print(f"::error title=Aceite Android::{message}", flush=True)
        else:
            print(f"::error title=Aceite Android::{type(error).__name__}", flush=True)
        try:
            screenshot("falha")
        except subprocess.SubprocessError:
            pass
        raise
