"""board item observations: current items seen on the display board (completion + court pace)

Revision ID: 0006
Revises: 0005
Create Date: 2026-11-30 16:00:00
"""
from alembic import op
import sqlalchemy as sa

revision = '0006'
down_revision = '0005'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "board_item_observations",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("list_date", sa.Date(), nullable=False),
        sa.Column("court_no", sa.String(length=16), nullable=False),
        sa.Column("list_prefix", sa.String(length=4), nullable=False),
        sa.Column("item_no", sa.String(length=16), nullable=False),
        sa.Column("first_current_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("last_current_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("left_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("polls_after_left", sa.Integer(), server_default="0", nullable=False),
        sa.Column("outcome", sa.String(length=16), nullable=True),
        sa.Column("outcome_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_board_item_observations")),
        sa.UniqueConstraint("list_date", "court_no", "list_prefix", "item_no",
                            name=op.f("uq_board_item_observations_list_date_court_no_list_prefix_item_no")),
    )
    op.create_index(op.f("ix_board_item_observations_list_date"), "board_item_observations", ["list_date"],
                    unique=False)


def downgrade() -> None:
    op.drop_index(op.f("ix_board_item_observations_list_date"), table_name="board_item_observations")
    op.drop_table("board_item_observations")
