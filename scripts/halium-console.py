#!/usr/bin/env python3
"""Run shell commands on the Halium initrd telnet console (192.168.2.15:23).

Usage:
    ./scripts/halium-console.py "cmd1" "cmd2" ...
    echo "cmd" | ./scripts/halium-console.py
"""
import socket
import sys
import time

HOST = "192.168.2.15"
PORT = 23


def connect():
    s = socket.create_connection((HOST, PORT), timeout=5)
    s.settimeout(3)
    time.sleep(0.8)
    try:
        s.recv(8192)
    except socket.timeout:
        pass
    return s


def run(s, cmd):
    # Clear any leftover prompt output.
    s.sendall(("\x15" + cmd + "\r\n").encode())
    time.sleep(0.8)
    out = b""
    while True:
        try:
            chunk = s.recv(16384)
            if not chunk:
                break
            out += chunk
        except socket.timeout:
            break
    return out.decode(errors="replace")


def main():
    cmds = sys.argv[1:]
    if not cmds:
        cmds = [line.rstrip("\n") for line in sys.stdin if line.strip()]
    s = connect()
    for cmd in cmds:
        print(f"=== $ {cmd} ===")
        print(run(s, cmd))
    s.close()


if __name__ == "__main__":
    main()
