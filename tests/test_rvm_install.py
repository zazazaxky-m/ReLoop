"""deploy/install-linux.sh, run against a scratch root: system commands are
stubs and the absolute install paths are redirected, everything else is real."""
from __future__ import annotations

import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from rvm.config import RvmConfig

REPO = Path(__file__).resolve().parents[1]
STUBS = {
    "id": 'if [ "$1" = "-u" ]; then echo 0; else [ -f "$ROOT/user-exists" ]; fi',
    "useradd": 'echo "useradd $*" >> "$ROOT/calls"; touch "$ROOT/user-exists"',
    "usermod": 'echo "usermod $*" >> "$ROOT/calls"',
    "getent": '[ "$2" = "gpio" ] || [ "$2" = "video" ]',
    "chown": 'echo "chown $*" >> "$ROOT/calls"',
    "systemctl": 'echo "systemctl $*" >> "$ROOT/calls"',
    # Owner flags need root and a real user; the rest of install(1) is kept.
    "install": '''[ -f "$ROOT/user-exists" ] || { echo "install: invalid user" >&2; exit 1; }
for arg do shift; case "$arg" in -o|-g) skip=1;; *) if [ "${skip:-}" ]; then skip=; else set -- "$@" "$arg"; fi;; esac; done
exec /usr/bin/install "$@"''',
    "python3": '''if [ "$1 $2" = "-m venv" ]; then
mkdir -p "$3/bin"; ln -sf "$REAL_PYTHON" "$3/bin/python"; printf '#!/bin/sh\\n' > "$3/bin/pip"; chmod +x "$3/bin/pip"
else exec "$REAL_PYTHON" "$@"; fi''',
}


@unittest.skipIf(os.name == "nt", "Linux installer")
class InstallLinuxTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        for folder in ("bin", "etc/systemd/system", "repo"):
            (self.root / folder).mkdir(parents=True)
        for name, body in STUBS.items():
            stub = self.root / "bin" / name
            stub.write_text(f"#!/bin/sh\n{body}\n", encoding="utf-8")
            stub.chmod(0o755)
        shutil.copytree(REPO / "rvm", self.root / "repo/rvm", ignore=shutil.ignore_patterns("__pycache__"))
        shutil.copytree(REPO / "deploy", self.root / "repo/deploy")
        script = self.root / "repo/deploy/install-linux.sh"
        text = script.read_text(encoding="utf-8")
        script.write_text(re.sub(r"(?<![\w.}])/(opt|etc|var)/", rf"{self.root}/\1/", text), encoding="utf-8")
        self.config = self.root / "etc/reloop/rvm.json"

    def install(self) -> None:
        env = {"PATH": f"{self.root / 'bin'}:/usr/bin:/bin", "ROOT": str(self.root), "REAL_PYTHON": sys.executable}
        done = subprocess.run(["sh", "deploy/install-linux.sh"], cwd=self.root / "repo", env=env,
                              capture_output=True, text=True, timeout=30)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def calls(self) -> str:
        return (self.root / "calls").read_text(encoding="utf-8")

    def test_service_user_is_created_once_with_device_access(self):
        self.install()
        self.install()
        calls = self.calls()
        self.assertEqual(calls.count("useradd "), 1)
        self.assertIn("usermod -aG gpio reloop", calls)
        self.assertIn("usermod -aG video reloop", calls)
        self.assertNotIn("i2c", calls, "a group the system does not have is skipped")

    def test_new_config_keeps_every_data_path_writable_for_the_service(self):
        self.install()
        raw = json.loads(self.config.read_text(encoding="utf-8"))
        raw["machine_secret"] = "filled-in-by-the-technician"
        self.config.write_text(json.dumps(raw), encoding="utf-8")
        config = RvmConfig.load(self.config)
        service = (REPO / "deploy/reloop-rvm.service").read_text(encoding="utf-8")
        writable = re.search(r"^ReadWritePaths=(.+)$", service, re.M).group(1).split()
        self.assertIn("/var/lib/reloop", writable)
        for path in (config.database_path, config.camera_evidence_dir, config.media_cache_dir):
            self.assertTrue(path.startswith(f"{self.root}/var/lib/reloop/"), path)

    def test_reinstall_keeps_the_machine_config_and_secrets(self):
        self.install()
        env_file = self.root / "etc/reloop/rvm.env"
        self.config.write_text('{"machine_secret": "real"}', encoding="utf-8")
        env_file.write_text("RVM_MACHINE_SECRET=real\n", encoding="utf-8")
        self.install()
        self.assertEqual(self.config.read_text(encoding="utf-8"), '{"machine_secret": "real"}')
        self.assertEqual(env_file.read_text(encoding="utf-8"), "RVM_MACHINE_SECRET=real\n")

    def test_secrets_are_not_world_readable(self):
        self.install()
        for name in ("rvm.json", "rvm.env"):
            mode = stat.S_IMODE((self.root / "etc/reloop" / name).stat().st_mode)
            self.assertEqual(mode & 0o007, 0, f"{name}: {mode:o}")

    def test_service_reads_the_optional_environment_file(self):
        service = (REPO / "deploy/reloop-rvm.service").read_text(encoding="utf-8")
        self.assertRegex(service, r"(?m)^EnvironmentFile=-/etc/reloop/rvm\.env$")

    def test_service_gives_lgpio_a_writable_working_folder(self):
        # lgpio creates its .lgd-nfy pipes there; the default is the working
        # directory, which ProtectSystem=strict makes read-only.
        service = (REPO / "deploy/reloop-rvm.service").read_text(encoding="utf-8")
        self.assertRegex(service, r"(?m)^PrivateTmp=true$")
        self.assertRegex(service, r"(?m)^Environment=LG_WD=/tmp$")


if __name__ == "__main__":
    unittest.main()
