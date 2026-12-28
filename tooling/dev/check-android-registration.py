"""Exercise the installed Android APK against the runner's disposable services."""
import json
import os
import re
import struct
import subprocess
import tempfile
import time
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


def visible(*labels, scroll=False, editable=False, timeout=45):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            nodes = list(screen().iter("node"))
        except (ET.ParseError, subprocess.SubprocessError):
            continue
        for label in labels:
            for node in nodes:
                if editable and node.get("class") != "android.widget.EditText":
                    continue
                names = set((node.get("text", "") + "\n" + node.get("content-desc", "")).splitlines())
                if label in names and node.get("enabled") == "true":
                    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
                    if x1 < x2 and y1 < y2:
                        return (str((x1 + x2) // 2), str((y1 + y2) // 2))
        if scroll:
            size = re.findall(r"(\d+)x(\d+)", adb("shell", "wm", "size").decode())[-1]
            w, h = map(int, size)
            adb("shell", "input", "swipe", str(w // 2), str(h * 4 // 5),
                str(w // 2), str(h * 2 // 5), "400")
    raise AssertionError(f"Elemento Android indisponível: {labels}")


def tap(*labels, **options):
    adb("shell", "input", "tap", *visible(*labels, **options))


def enter(label, value):
    tap(label, scroll=True, editable=True)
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
    adb("install", "apps/client/build/app/outputs/flutter-apk/app-debug.apk")
    with tempfile.TemporaryDirectory() as directory:
        cover = Path(directory) / COVER_NAME
        create_cover(cover)
        adb("push", str(cover), f"/sdcard/Download/{COVER_NAME}")
    launch()
    tap("Entrar")
    enter("E-mail", email)
    enter("Senha", password)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    tap("Entrar", scroll=True)
    tap("Acervo")
    tap("Adicionar primeiro livro", "Adicionar livro")
    enter("Título", TITLE)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    tap("Importar arquivo", scroll=True)
    try:
        tap(COVER_NAME, timeout=7)
    except AssertionError:
        tap("Show roots", "Abrir gaveta", "Mostrar raízes")
        tap("Downloads")
        tap(COVER_NAME)
    if not any("Editora" in (node.get("text", "") + node.get("content-desc", "")).splitlines()
               for node in screen().iter("node")):
        tap("Edição e editora", scroll=True)
    enter("Editora", PUBLISHER)
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    tap("Salvar livro")
    visible(TITLE)
    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    tap("Acervo")
    tap(TITLE)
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
    assert cover.startswith((b"\x89PNG\r\n\x1a\n", b"\xff\xd8\xff")), "Capa privada ausente"
    print("APK reaberto: um exemplar, editora persistida e capa privada recuperável.")


if __name__ == "__main__":
    try:
        main()
    except Exception:
        try:
            screenshot("falha")
        except subprocess.SubprocessError:
            pass
        raise
