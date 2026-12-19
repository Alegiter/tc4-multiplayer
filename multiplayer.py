"""One-click LAN session for TC4 Recomp 0.2.18. No system Python needed."""
import ctypes
import ipaddress
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import threading
import time

HERE = Path(__file__).resolve().parent
PORT = 8021


def addresses(cfg):
    host, guest = (ipaddress.IPv4Address(cfg[k]) for k in ("host", "guest"))
    if host == guest or not any(host in net and guest in net for net in
            map(ipaddress.ip_network, ["10.0.0.0/8", "192.168.0.0/16", "172.16.0.0/12"])):
        raise ValueError("Check private Host and Join addresses")
    if cfg["role"] not in ("host", "join"):
        raise ValueError("Unknown role")
    return str(host), str(guest)


def check_adapter(local, peer, network, adapter):
    if not re.fullmatch("[0-9a-fA-F]{16}|trusted-lan", network):
        raise ValueError("Invalid ZeroTier network ID")
    if not re.fullmatch("[0-9a-fA-F-]{36}", adapter):
        raise ValueError("Сначала завершите настройку сетевого адаптера.")
    script = """
    $ErrorActionPreference='Stop'
    $ip = Get-NetIPAddress -IPAddress '%s' -AddressFamily IPv4
    $nic = Get-NetAdapter -InterfaceIndex $ip.InterfaceIndex
    if ([guid]$nic.InterfaceGuid -ne [guid]'%s' -or $nic.Status -ne 'Up') {exit 2}
    if ('%s' -ne 'trusted-lan' -and $nic.InterfaceDescription -notlike '*ZeroTier*') {exit 4}
    $route = Find-NetRoute -RemoteIPAddress '%s' | Where-Object IPAddress
    if ($route.IPAddress -ne '%s') {exit 3}
    """ % (local, adapter, network, peer, local)
    ps = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    if subprocess.run([str(ps), "-NoProfile", "-NonInteractive", "-Command", script],
                      creationflags=subprocess.CREATE_NO_WINDOW, timeout=25).returncode:
        raise RuntimeError("Проверьте сеть, адаптер, IP и маршрут до игрока.")


def wait_for_adapter(local, peer, cfg, stop, status):
    deadline = time.monotonic() + 1800
    while not stop.is_set():
        try:
            check_adapter(local, peer, cfg["network"], cfg["adapter"])
            return
        except (RuntimeError, subprocess.TimeoutExpired):
            if cfg["role"] != "join" or cfg["network"] == "trusted-lan" or time.monotonic() >= deadline:
                raise
            status(f"Ожидание ZeroTier: проверьте авторизацию, IP {local} и маршрут.")
            stop.wait(3)
    raise InterruptedError()


def offer(host, guest, code, stop, ready, port=PORT):
    with socket.socket() as server:
        server.bind((host, port))
        server.listen(2)
        server.settimeout(.25)
        ready(server.getsockname()[1])
        while not stop.is_set():
            try:
                conn, addr = server.accept()
            except TimeoutError:
                continue
            with conn:
                if addr[0] == guest and not stop.is_set():
                    try:
                        conn.sendall(code.encode("ascii"))
                    except OSError:
                        pass


def receive(host, guest, port=PORT):
    with socket.create_connection((host, port), timeout=2, source_address=(guest, 0)) as conn:
        with conn.makefile("rb") as stream:
            value = stream.read(81)
    if not re.fullmatch(rb"[A-Za-z0-9_-]{16,80}", value):
        raise ValueError("Некорректный код сессии")
    return value.decode("ascii")


def main():
    cfg = json.loads((HERE / "config.json").read_text(encoding="utf-8-sig"))
    host, guest = addresses(cfg)
    role = cfg["role"]
    game = HERE.parent
    link = game / "system256/tc4-link"
    if (link / "version.txt").read_text(encoding="utf-8-sig").strip() != "0.2.18":
        raise RuntimeError("Требуется TC4 Recomp 0.2.18")
    os.chdir(game)
    sys.path.insert(0, str(link))
    import launcher
    import play
    import tkinter as tk
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateMutexW.restype = ctypes.c_void_p
    lock = kernel.CreateMutexW(None, False, "Local\\TC4LinkR12")
    if not lock or ctypes.get_last_error() == 183:
        raise RuntimeError("Закройте открытый лаунчер Time Crisis 4.")
    ctypes.windll.user32.SetProcessDPIAware()
    root = tk.Tk()
    root.iconbitmap(default=str(game / "TC4.ico"))
    ui = launcher.Launcher(root, role)
    ui.ip.set(host)
    original = play.connect

    def connect(is_host, address, code, stop, status):
        if address != host or is_host != (role == "host"):
            raise ValueError("Для другого адреса или роли используйте штатный лаунчер.")
        local, peer = (host, guest) if is_host else (guest, host)
        status("Проверка сети…")
        wait_for_adapter(local, peer, cfg, stop, status)
        if not is_host:
            status("Ожидание хоста…")
            limit = time.monotonic() + 180
            while not stop.is_set():
                try:
                    code = receive(host, guest)
                    break
                except OSError:
                    if time.monotonic() >= limit:
                        raise TimeoutError("Хост недоступен. Проверьте сеть и порт 8021.")
                    stop.wait(1)
            if stop.is_set():
                raise InterruptedError()
            return original(False, host, code, stop, status)

        done = threading.Event()
        errors = []

        def serve():
            try:
                offer(host, guest, code, done, lambda _: status("Ожидание игрока…"))
            except OSError as exc:
                errors.append(exc)
                stop.set()

        thread = threading.Thread(target=serve, daemon=True)

        def listening(msg):
            if not thread.ident:
                thread.start()
            status(msg)

        try:
            return original(True, host, code, stop, listening)
        finally:
            done.set()
            if thread.ident:
                thread.join(1)
            if errors:
                status("TCP 8021: " + str(errors[0]))

    play.connect = connect
    if role == "join":
        # The stock GUI validates the field before connect() obtains the session code.
        ui.code.set("WAITING-FOR-HOST")
    root.after(100, ui.toggle)
    root.mainloop()


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        ctypes.windll.user32.MessageBoxW(None, str(error), "TC4 Multiplayer", 16)
        raise
