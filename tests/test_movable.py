import json
import unittest
import weakref
from unittest.mock import AsyncMock, MagicMock

import flet as ft
import msgpack
from flet.messaging.protocol import configure_encode_object_for_msgpack
from flet_movable import Movable


class MovableTests(unittest.TestCase):
    def test_invalid_geometry_and_duration(self):
        for kwargs in (
            {"long_press_duration": 1e308},
            {"snap_grid": 1e-323},
            {"long_press_duration": -1},
            {"x": float("nan")},
            {"y": float("inf")},
            {"item_width": 0},
            {"item_height": -1},
            {"edge_padding": -1},
        ):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                Movable(**kwargs).before_update()

    def test_motion_defaults_and_combinations(self):
        default = Movable()
        self.assertEqual((default.item_width, default.item_height), (232, 72))
        self.assertFalse(default.auto_size)
        self.assertIsNone(default.snap_grid)
        self.assertIsNone(default.axis)
        self.assertIsNone(default.dock)
        self.assertIsNone(default.dock_distance)
        for axis, edges in (
            (ft.Axis.HORIZONTAL, ("left", "right", "nearest")),
            (ft.Axis.VERTICAL, ("top", "bottom", "nearest")),
        ):
            for edge in edges:
                Movable(
                    auto_size=True, axis=axis, dock=edge, dock_distance=0, snap_grid=2.5
                ).before_update()

    def test_motion_settings_reach_flutter(self):
        control = Movable(
            auto_size=True, axis=ft.Axis.HORIZONTAL, snap_grid=16,
            dock="nearest", dock_distance=0,
        )
        encode = configure_encode_object_for_msgpack(ft.Control)
        payload = msgpack.unpackb(msgpack.packb(control, default=encode))
        self.assertTrue(payload["auto_size"])
        self.assertEqual(payload["axis"], "horizontal")
        self.assertEqual(payload["snap_grid"], 16)
        self.assertEqual(payload["dock"], "nearest")
        self.assertEqual(payload["dock_distance"], 0)

    def test_invalid_motion_settings(self):
        for kwargs in (
            {"axis": "diagonal"},
            {"snap_grid": -1},
            {"x": True},
            {"long_press_duration": False},
            {"snap_grid": True},
            {"dock": "left", "dock_distance": False},
            {"snap_grid": 0},
            {"snap_grid": float("inf")},
            {"snap_grid": float("nan")},
            {"dock": "middle"},
            {"dock_distance": 10},
            {"dock": "nearest", "dock_distance": -1},
            {"dock": "nearest", "dock_distance": float("inf")},
            {"dock": "nearest", "dock_distance": float("nan")},
            {"axis": ft.Axis.HORIZONTAL, "dock": "bottom"},
            {"axis": ft.Axis.VERTICAL, "dock": "right"},
        ):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                Movable(**kwargs).before_update()

    def test_optional_outline_and_independent_defaults(self):
        Movable(drag_border=None, long_press_duration=0).before_update()
        first, second = Movable(), Movable()
        self.assertIsNot(first.drag_border, second.drag_border)


class EventTests(unittest.IsolatedAsyncioTestCase):
    async def test_wire_payloads_reach_python(self):
        received = []
        session = MagicMock()
        session.after_event = AsyncMock()
        page = ft.Page(session)

        def handler(event):
            received.append((event.name, json.loads(event.data)))

        control = Movable(
            on_move_start=handler, on_move_end=handler, on_move_cancel=handler
        )
        control._parent = weakref.ref(page)
        for name in ("move_start", "move_end", "move_cancel"):
            data = {"x": 20.0, "y": 30.0}
            if name == "move_cancel":
                data["reason"] = "pointer_cancelled"
            await control._trigger_event(name, json.dumps(data))
            self.assertEqual(received[-1], (name, data))
        self.assertEqual(len(received), 3)
