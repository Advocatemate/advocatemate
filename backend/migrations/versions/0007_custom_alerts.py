"""custom alerts: a user's own watch on one court item for a hearing date

Revision ID: 0007
Revises: 0006
Create Date: 2026-11-30 17:00:00
"""
from alembic import op
import sqlalchemy as sa

revision = '0007'
down_revision = '0006'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "custom_alerts",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("list_date", sa.Date(), nullable=False),
        sa.Column("court_no", sa.String(length=16), nullable=False),
        sa.Column("list_prefix", sa.String(length=4), nullable=False),
        sa.Column("item_no", sa.String(length=16), nullable=False),
        sa.Column("label", sa.String(length=80), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], name=op.f("fk_custom_alerts_user_id_users"),
                                ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_custom_alerts")),
        sa.UniqueConstraint("user_id", "list_date", "court_no", "list_prefix", "item_no",
                            name=op.f("uq_custom_alerts_user_id_list_date_court_no_list_prefix_item_no")),
    )
    op.create_index(op.f("ix_custom_alerts_user_id"), "custom_alerts", ["user_id"], unique=False)
    op.create_index(op.f("ix_custom_alerts_list_date"), "custom_alerts", ["list_date"], unique=False)


def downgrade() -> None:
    op.drop_index(op.f("ix_custom_alerts_list_date"), table_name="custom_alerts")
    op.drop_index(op.f("ix_custom_alerts_user_id"), table_name="custom_alerts")
    op.drop_table("custom_alerts")
