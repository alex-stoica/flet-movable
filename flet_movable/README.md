# Floating controls for Flet

Hold and drag a floating control inside a bounded Flet layout. Flutter handles motion locally.

```python
import flet as ft
from flet_movable import Movable

def main(page: ft.Page):
    page.add(Movable(
        expand=True, auto_size=True, snap_grid=16,
        dock="nearest", dock_distance=32,
        content=ft.FilledButton("Move me", on_click=lambda _: print("Tap")),
    ))

ft.run(main)
```

Build with Python 3.13+, Flet 1.1.x and Flutter 3.47+. [Demo](https://github.com/alex-stoica/flet-movable/blob/master/demo/main.py)

Hold for half a second, then drag. Release within 32 logical pixels of an edge to dock. Elsewhere, the button snaps to a 16-pixel grid.

| Option | Behavior |
| --- | --- |
| `auto_size=True` | Measure content inside the parent. Expanding children can fill it. Defaults to a fixed 232 x 72 box. |
| `axis=ft.Axis.HORIZONTAL` | Move left/right only. Use `ft.Axis.VERTICAL` for up/down. |
| `snap_grid=16` | Round the top-left position on release, starting at `edge_padding` (default 8). |
| `dock="nearest"` | Stick to the closest allowed edge through resizes. Or choose `"left"`, `"right"`, `"top"` or `"bottom"` on the movement axis. |
| `dock_distance=32` | Check distance before rounding. Omit to always dock. The free axis still snaps. |

All five options are opt-in. Assign `x` or `y` to reposition. Use `on_move_end` to save the final coordinates from `json.loads(e.data)`. A cancelled drag reports `reason` through `on_move_cancel`.
