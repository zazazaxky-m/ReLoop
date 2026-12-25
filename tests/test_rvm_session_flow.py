"""Everyday session flow of the RVM: a session that ends by itself frees the
machine, a session takes more than one item, and sensor noise around a
legitimate item is never reported as fraud of its user."""
from __future__ import annotations

import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

from rvm.config import RvmConfig
from rvm.controller import MachineState, RvmController
from rvm.lease import policy_version, sign_lease_v2

SECRET = "session-flow-secret"
MACHINE = "FLOW-001"
NO_SESSION = {"lease": None, "session": None}
QR = {"qrDataUrl": "data:image/png;base64,AA==", "expiresAt": "2099-01-01T00:00:00Z", "status": "ONLINE"}


def signed_lease(session_id: str, *, ttl: int = 120) -> dict:
    policy = {"version": 1, "mode": "COMPLIANCE_ONLY", "multiplierBps": 10000, "wasteTypes": []}
    now = int(time.time())
    lease = sign_lease_v2(SECRET, {
        "id": f"lease-{session_id}", "machineCode": MACHINE, "sessionId": session_id, "userRef": "user-1",
        "issuedAt": now, "expiresAt": now + ttl, "reservationId": None,
        "policyVersion": policy_version(policy), "ceilingRupiah": None, "maxItems": None,
    })
    lease["policy"] = policy
    return lease


class SessionFlowTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = tmp.name
        # The machine clock: tests move it instead of sleeping.
        self.clock = 0.0
        base = time.time()
        patcher = mock.patch("rvm.controller.time.time", lambda: base + self.clock)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.controller = self.boot()
        self.addCleanup(lambda: self.controller.db.close())

    def boot(self) -> RvmController:
        controller = RvmController(RvmConfig(
            machine_code=MACHINE,
            machine_secret=SECRET,
            database_path=str(Path(self.tmp) / "rvm.db"),
            server_url="http://127.0.0.1:1",
            hardware_driver="mock",
            compactor_enabled=False,
        ))
        controller._recover_state_after_restart()
        controller.sync.fetch_display = lambda: dict(QR)
        return controller

    def server_answers(self, payload: dict | None) -> None:
        self.controller.sync.fetch_machine_session = lambda: payload

    def poll(self) -> None:
        self.controller._poll_server_session()

    def tick(self, **sensors) -> None:
        self.controller.hardware.patch(**sensors)
        self.controller._tick()

    def events(self, *event_types: str) -> list[dict]:
        return [row for row in self.controller.db.pending(1000) if row["eventType"] in event_types]

    def start_session(self, session_id: str = "session-1", *, ttl: int = 120) -> None:
        self.assertTrue(self.controller.activate_lease(signed_lease(session_id, ttl=ttl)))
        self.assertTrue(self.gate_open)

    def weigh_item(self) -> None:
        self.tick(item_present=True)
        self.tick(item_present=False, weight_grams=25.0, weight_stable=True)

    @property
    def gate_open(self) -> bool:
        return self.controller.hardware.input_gate_open


class SessionEndTest(SessionFlowTest):
    def test_machine_is_idle_with_a_fresh_qr_after_the_session_times_out(self):
        # The server caps the lease at the session deadline, so it runs out
        # locally before a poll can report the closed session.
        self.start_session(ttl=60)
        self.clock = 61.0
        self.tick()
        self.assertEqual(self.controller.state, MachineState.SYNC_PENDING)

        self.server_answers(NO_SESSION)
        self.poll()

        self.assertEqual(self.controller.state, MachineState.IDLE)
        self.assertEqual(self.controller.db.get_json("display")["qrDataUrl"], QR["qrDataUrl"])
        self.assertFalse(self.gate_open)
        self.start_session("session-2")
        self.assertEqual(self.controller.state, MachineState.SESSION_ACTIVE)

    def test_machine_is_idle_after_a_restart_that_outlived_the_session(self):
        self.start_session(ttl=60)
        self.controller.db.close()
        self.clock = 600.0
        self.controller = self.boot()
        self.server_answers(NO_SESSION)

        self.tick()
        self.poll()

        self.assertEqual(self.controller.state, MachineState.IDLE)

    def test_expired_lease_waits_while_the_server_is_unreachable(self):
        self.start_session(ttl=60)
        self.clock = 61.0
        self.tick()
        self.server_answers(None)

        self.poll()

        self.assertEqual(self.controller.state, MachineState.SYNC_PENDING)

    def test_unfinished_item_of_a_timed_out_session_does_not_leak_into_the_next(self):
        self.start_session(ttl=60)
        self.weigh_item()
        self.clock = 61.0
        self.tick(weight_grams=0, weight_stable=False)
        self.server_answers(NO_SESSION)
        self.poll()

        self.start_session("session-2")
        self.weigh_item()
        self.tick(acceptance_triggered=True)

        steps = self.events("SENSOR_SEQUENCE")[-1]["payload"]["steps"]
        self.assertEqual(steps.count("ITEM_PRESENT"), 1, steps)


class NextItemTest(SessionFlowTest):
    def test_gate_reopens_for_the_next_item(self):
        self.start_session()
        for _ in range(2):
            self.assertTrue(self.gate_open)
            self.weigh_item()
            self.assertFalse(self.gate_open)
            self.tick(acceptance_triggered=True)
            self.tick(acceptance_triggered=False, weight_grams=0, weight_stable=False)
        self.assertTrue(self.gate_open)
        self.assertEqual(len(self.events("ITEM_ACCEPTED_POINT")), 2)

    def test_gate_stays_shut_until_the_accepted_item_has_left_the_beam(self):
        self.start_session()
        self.weigh_item()
        self.tick(acceptance_triggered=True)
        self.tick()
        self.assertFalse(self.gate_open)

        self.tick(acceptance_triggered=False)
        self.assertTrue(self.gate_open)

    def test_gate_stays_shut_when_the_accepted_item_is_pulled_back(self):
        self.start_session()
        self.weigh_item()
        self.tick(acceptance_triggered=True)
        self.tick(reverse_motion=True)
        self.tick(acceptance_triggered=False, reverse_motion=False)

        self.assertEqual([e["payload"]["reason"] for e in self.events("FRAUD_DETECTED")], ["REVERSE_MOTION"])
        self.assertFalse(self.gate_open)

    def test_gate_stays_shut_when_the_session_ends_before_the_beam_clears(self):
        self.start_session()
        self.weigh_item()
        self.tick(acceptance_triggered=True)
        self.server_answers(NO_SESSION)
        self.poll()

        self.tick(acceptance_triggered=False)

        self.assertEqual(self.controller.state, MachineState.IDLE)
        self.assertFalse(self.gate_open)


class NoFalseFraudTest(SessionFlowTest):
    def test_flickering_item_beam_is_one_item_and_no_fraud(self):
        self.start_session()
        for present in (True, False, True, False):
            self.tick(item_present=present)
        self.tick(weight_grams=25.0, weight_stable=True)
        self.tick(acceptance_triggered=True)

        self.assertEqual(self.events("FRAUD_DETECTED"), [])
        self.assertEqual(len(self.events("ITEM_DETECTED")), 1)
        self.assertEqual(len(self.events("ITEM_ACCEPTED_POINT")), 1)

    def test_bin_filling_up_mid_item_rejects_the_item_without_fraud(self):
        self.start_session()
        self.weigh_item()
        self.tick(fill_percent=96)
        self.tick(acceptance_triggered=True)

        # The interlock still refuses the conveyor on a full bin, so the item
        # is not credited; its user is not accused either.
        self.assertEqual(self.events("FRAUD_DETECTED"), [])
        self.assertEqual(self.events("ITEM_ACCEPTED_POINT"), [])
        self.assertEqual(
            [e["payload"] for e in self.events("ITEM_REJECTED")],
            [{"reason": "ACTUATION_BLOCKED", "blockedBy": "MACHINE_FULL"}],
        )

        self.tick(acceptance_triggered=False)
        self.assertEqual(self.controller.state, MachineState.FULL)
        self.assertFalse(self.gate_open)


if __name__ == "__main__":
    unittest.main()
