import queue
import secrets
import threading
import unittest
from multiplayer import addresses, offer, receive


class TestPair(unittest.TestCase):
    def test_address(self):
        for addr in ["127.0.0.1", "10.1.1.2", "8.8.8.8"]:
            with self.assertRaises(ValueError):
                addresses(dict(host=addr, guest="10.1.1.2", role="join"))

    def test_exchange(self):
        ready = queue.Queue()
        done = threading.Event()
        code = secrets.token_urlsafe(18)
        server = threading.Thread(target=offer, daemon=True,
            args=("127.0.0.1", "127.0.0.2", code, done, ready.put, 0))
        server.start()
        try:
            port = ready.get(timeout=3)
            with self.assertRaises((ValueError, ConnectionResetError)):
                receive("127.0.0.1", "127.0.0.1", port)
            self.assertEqual(receive("127.0.0.1", "127.0.0.2", port), code)
        finally:
            done.set()
            server.join(2)
        self.assertFalse(server.is_alive())


if __name__ == "__main__":
    unittest.main()
