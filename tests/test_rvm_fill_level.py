"""Bin level of the RVM: sensor noise does not flood the outbox, and a full
bin does not lock the technician out of maintenance mode."""
from __future__ import annotations

import tempfile
import unittest
from pathlib import Path
from unittest import mock

from rvm.config import RvmConfig
from rvm.controller import MachineState, RvmController


class FillLevelCase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.clock = 1000.0
        patcher = mock.patch("rvm.controller.time.monotonic", lambda: self.clock)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.controller = RvmController(RvmConfig(
            machine_code="FILL-001",
            machine_secret="fill-secret",
            database_path=str(Path(tmp.name) / "rvm.db"),
            hardware_driver="mock",
        ))
        self.addCleanup(lambda: self.controller.db.close())
        self.controller.set_state(MachineState.IDLE, "test-setup")

    def tick(self, fill: int, *, seconds: float = 0.05) -> None:
        self.clock += seconds
        self.controller.hardware.patch(fill_percent=fill)
        self.controller._tick()

    def reported(self) -> list[int]:
        return [row["payload"]["fillLevelPercent"] for row in self.controller.db.pending(1000)
                if row["eventType"] == "FILL_LEVEL_UPDATED"]


class FillLevelReportTest(FillLevelCase):
    def test_one_point_noise_is_reported_once(self):
        for index in range(200):
            self.tick(29 + index % 2, seconds=1.0)
        self.assertEqual(self.reported(), [29])

    def test_large_noise_is_rate_limited(self):
        for index in range(200):  # 10 s of a bad ultrasonic echo
            self.tick(20 + 30 * (index % 2))
        self.assertLessEqual(len(self.reported()), 2)

    def test_slow_rise_is_reported(self):
        for fill in range(20, 31):
            self.tick(fill, seconds=60.0)
        self.assertEqual(self.reported(), [20, 22, 24, 26, 28, 30])

    def test_last_level_is_reported_after_a_burst(self):
        self.tick(20)
        self.tick(40)
        for _ in range(20):
            self.tick(40, seconds=1.0)
        self.assertEqual(self.reported(), [20, 40])

    def test_reaching_the_limit_is_reported_at_once(self):
        self.tick(94)
        self.tick(95)
        self.assertEqual(self.reported(), [94, 95])
        self.assertEqual(self.controller.state, MachineState.FULL)


class FullBinMaintenanceTest(FillLevelCase):
    def test_full_bin_keeps_maintenance_mode_until_operation_resumes(self):
        self.tick(96)
        self.controller.execute_remote_command("ENTER_MAINTENANCE")
        self.tick(96)
        self.assertEqual(self.controller.state, MachineState.MAINTENANCE)
        self.controller.maintenance_command("conveyor", {"direction": "FORWARD"})
        self.assertEqual(self.controller.hardware.conveyor, "FORWARD")

        self.controller.execute_remote_command("RESUME_OPERATION")
        self.tick(96)
        self.assertEqual(self.controller.state, MachineState.FULL)
        self.assertEqual(self.controller.hardware.conveyor, "STOPPED")


if __name__ == "__main__":
    unittest.main()
