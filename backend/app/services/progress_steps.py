"""How far the display board is from a tracked item, and which notification step that is.

Shared by matter progress (own / favourite / saved matters) and custom alerts so every tracked matter uses
the same rules: sub-items are counted with their main item (78.1 is called with 78), and the steps are 10,
5, 3 and 2 items ahead, then reached. There is no "1 item ahead" step.
"""

from __future__ import annotations

THRESHOLDS = (10, 5, 3, 2)  # items ahead; each step sent once per matter


def main_item(item_no: str) -> str:
    """'78.1' -> '78' (sub-items are called with their main item)."""
    return (item_no or "").strip().split(".")[0]


def main_items_ahead(current: tuple[str, str] | None, prefix: str, item_no: str) -> int | None:
    """Main items between the board's current item and this matter's main item: 0 when the board is on the
    main item or one of its sub-items, None when unknown (other list / not in session) or already passed."""
    if current is None or current[0] != prefix:
        return None
    try:
        now, target = int(main_item(current[1])), int(main_item(item_no))
    except ValueError:
        return None
    if target < now:
        return None
    return 0 if target == now else target - now - 1


def stage_for(ahead: int, reached: bool) -> str | None:
    """The progress step for a distance: the smallest threshold the matter is within; None beyond 10 items
    and under 2 (no "1 item ahead" step)."""
    if reached:
        return "reached"
    if ahead < min(THRESHOLDS):
        return None
    for t in sorted(THRESHOLDS):
        if ahead <= t:
            return f"ahead{t}"
    return None
