import io
import json
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

import tuner


class SessionTests(unittest.TestCase):
    def setUp(self):
        self.current = dict(model="a", effort="low")
        self.calls = []
        self.fence = 7

    def rpc(self, method, **params):
        self.calls.append(method)
        if method == "setOption":
            envelope = params["envelope"]
            self.assertEqual(envelope["sessionId"], "self")
            self.assertEqual(envelope["expectedRuntimeFence"], self.fence)
            self.current[params["key"]] = params["value"]
            return {}
        self.assertEqual(params["sessionId"], "self")
        if method == "history":
            return dict(page=dict(sessionId="self", fence=self.fence))
        self.assertEqual(method, "options")
        return dict(current=self.current, models=[
            dict(id=m, efforts=[dict(value=e) for e in ("low", "medium")])
            for m in ("a", "b")])

    def cli(self, *args):
        output = io.StringIO()
        with patch.object(tuner, "connect", return_value=("self", self.rpc)),              patch("sys.argv", ["tuner.py", *args]), redirect_stdout(output):
            tuner.main()
        return json.loads(output.getvalue())

    def test_show_and_preview(self):
        self.assertEqual(self.cli("show")["before"], self.current)
        plan = self.cli("set", "--model", "b", "--dry-run")
        self.assertEqual(plan["planned"], dict(model="b", effort="low"))
        self.assertEqual(self.calls, ["options", "options"])

    def test_pair(self):
        result = self.cli("set", "--model", "b", "--effort", "medium")
        self.assertEqual(result["after"], dict(model="b", effort="medium"))
        self.assertEqual(self.calls, ["options", "history", "setOption", "setOption", "options"])

    def test_single_and_noop(self):
        self.cli("set", "--effort", "medium")
        self.cli("set", "--effort", "medium")
        self.assertEqual(self.calls.count("setOption"), 1)

    def test_invalid(self):
        with self.assertRaisesRegex(ValueError, "unsupported selection"):
            self.cli("set", "--model", "unknown")
        self.fence = 0
        with self.assertRaisesRegex(ValueError, "session mismatch"):
            self.cli("set", "--effort", "medium")
        self.assertNotIn("setOption", self.calls)

    def test_context(self):
        with patch.dict(tuner.os.environ, {}, clear=True):
            with self.assertRaisesRegex(ValueError, "local chat required"):
                tuner.connect()
