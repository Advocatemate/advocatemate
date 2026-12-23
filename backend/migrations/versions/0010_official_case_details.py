"""official_case_details: complete case details from the court's site

Revision ID: 0010
Revises: 0009
Create Date: 2026-12-23 13:00:00
"""
import sqlalchemy as sa
from alembic import op

from app.db.base import JsonType

revision = '0010'
down_revision = '0009'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "official_case_details",
        sa.Column("case_id", sa.Uuid(), nullable=False),
        sa.Column("details", JsonType, nullable=False),
        sa.Column("parser_version", sa.String(length=16), nullable=False),
        sa.Column("fetched_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["case_id"], ["cases.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("case_id"),
    )


def downgrade() -> None:
    op.drop_table("official_case_details")
