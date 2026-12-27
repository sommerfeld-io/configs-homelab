"""Stands in for Pi-hole: its admin page (HTTP 8080) and its DNS.

DNS on UDP 5301 blocks every domain (0.0.0.0), on 5302 it blocks nothing.
"""

import http.server
import socket
import threading


class Admin(http.server.BaseHTTPRequestHandler):
    """Answers like Pi-hole: /admin/ redirects to the login page, / is a 404."""

    def do_GET(self):
        if self.path == "/admin/":
            self.send_response(302)
            self.send_header("Location", "/admin/login")
        else:
            self.send_response(200 if self.path == "/admin/login" else 404)
        self.send_header("Content-Length", "0")
        self.end_headers()


def dns(port, address):
    """Answers every query with one A record."""
    server = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    server.bind(("127.0.0.1", port))
    while True:
        query, client = server.recvfrom(512)
        # Header (12 bytes), then the name (ends with 0), type and class.
        question = query[12:query.index(0, 12) + 5]
        header = query[:2] + bytes.fromhex("81800001000100000000")
        # Pointer to the name, type A, class IN, TTL 2, length 4.
        answer = bytes.fromhex("c00c00010001000000020004") + socket.inet_aton(address)
        server.sendto(header + question + answer, client)


for args in ((5301, "0.0.0.0"), (5302, "203.0.113.1")):
    threading.Thread(target=dns, args=args, daemon=True).start()
http.server.HTTPServer(("127.0.0.1", 8080), Admin).serve_forever()
