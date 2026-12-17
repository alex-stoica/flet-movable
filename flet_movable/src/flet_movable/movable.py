import math
from dataclasses import field
from typing import Literal, Optional

import flet as ft
from flet.controls.control_event import ControlEventHandler


@ft.control("movable")
class Movable(ft.LayoutControl):
    """Bounded native drag. Release syncs x/y."""

    content: Optional[ft.Control] = None
    x: float = 16
    y: float = 16
    item_width: float = 232
    item_height: float = 72
    edge_padding: float = 8
    haptic: bool = True
    long_press_duration: float = 0.5
    drag_border: Optional[ft.Border] = field(
        default_factory=lambda: ft.Border.all(2, "#65D9C2")
    )
    drag_border_radius: ft.BorderRadiusValue = 22
    on_move_start: Optional[ControlEventHandler["Movable"]] = None
    on_move_cancel: Optional[ControlEventHandler["Movable"]] = None
    on_move_end: Optional[ControlEventHandler["Movable"]] = None
    auto_size: bool = False
    axis: Optional[ft.Axis] = None
    snap_grid: Optional[float] = None
    dock: Optional[Literal["nearest", "left", "right", "top", "bottom"]] = None
    dock_distance: Optional[float] = None

    def before_update(self):
        super().before_update()
        for name in (
            "x",
            "y",
            "item_width",
            "item_height",
            "edge_padding",
            "long_press_duration",
        ):
            value = getattr(self, name)
            if isinstance(value, bool) or not math.isfinite(value):
                raise ValueError(f"{name} must be finite")
        if not 0 <= self.long_press_duration < 2**63 / 1_000_000:
            raise ValueError("long_press_duration must fit nonnegative 64-bit microseconds")
        if self.item_width <= 0 or self.item_height <= 0 or self.edge_padding < 0:
            raise ValueError("Dimensions must be positive; padding nonnegative")
        if self.axis is not None and not isinstance(self.axis, ft.Axis):
            raise ValueError("axis must be a Flet Axis")
        if self.snap_grid is not None and (
            isinstance(self.snap_grid, bool) or not math.isfinite(self.snap_grid) or self.snap_grid <= 0
            or not math.isfinite(max(1, abs(self.x), abs(self.y), self.item_width, self.item_height) / self.snap_grid)
        ):
            raise ValueError("snap_grid must be finite and positive")
        if self.dock not in (None, "nearest", "left", "right", "top", "bottom"):
            raise ValueError("Invalid dock edge")
        if (self.axis == ft.Axis.HORIZONTAL and self.dock in ("top", "bottom")) or (
            self.axis == ft.Axis.VERTICAL and self.dock in ("left", "right")
        ):
            raise ValueError("dock conflicts with axis")
        if self.dock_distance is not None and (
            self.dock is None
            or isinstance(self.dock_distance, bool)
            or not math.isfinite(self.dock_distance)
            or self.dock_distance < 0
        ):
            raise ValueError("dock_distance requires dock and a finite nonnegative value")
