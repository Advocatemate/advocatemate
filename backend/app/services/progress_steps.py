"""How far the display board is from a tracked item, and which notification step that is.

Shared by matter progress (own / favourite / saved matters) and custom alerts so every tracked matter uses
the same rules: sub-items are counted with their main item (78.1 is called with 78), and the steps are 10,
5, 3 and 2 items ahead, then reached. The board often jumps several items at once; the step sent is always the
closest one reached, with the real distance. So a matter that jumps from 6 ahead to 1 ahead (or to next) still
gets its last step; there is no extra "1 item ahead" notice for a matter already told "2 items ahead".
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
    """The progress step for a distance: the smallest threshold the matter is within (1 ahead and next count
    as the last step, sent only if it has not been sent yet); None beyond 10 items."""
    if reached:
        return "reached"
    for t in sorted(THRESHOLDS):
        if ahead <= t:
            return f"ahead{t}"
    return None


def distance_text(ahead: int) -> str:
    """"5 items ahead", "1 item ahead", or "next to be called" when nothing is left in between."""
    if ahead == 0:
        return "next to be called"
    return "1 item ahead" if ahead == 1 else f"{ahead} items ahead"


def names_text(names: list[str], limit: int = 2) -> str:
    """Advocate names for a notification title: the first ``limit``, then how many more."""
    unique = list(dict.fromkeys(n.strip() for n in names if n and n.strip()))
    more = len(unique) - limit
    return ", ".join(unique[:limit]) + (f" +{more} more" if more > 0 else "")
