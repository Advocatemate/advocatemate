"""notification preferences: case completion and matter clash switches

Revision ID: 0008
Revises: 0007
Create Date: 2026-12-03 12:00:00
"""
from alembic import op
import sqlalchemy as sa

revision = '0008'
down_revision = '0007'
branch_labels = None
depends_on = None


def upgrade() -> None:
    # Existing users keep receiving both (on by default), as they did before the switches existed.
    with op.batch_alter_table("notification_preferences") as batch:
        batch.add_column(sa.Column("case_completion", sa.Boolean(), server_default=sa.true(), nullable=False))
        batch.add_column(sa.Column("matter_clash", sa.Boolean(), server_default=sa.true(), nullable=False))


def downgrade() -> None:
    with op.batch_alter_table("notification_preferences") as batch:
        batch.drop_column("matter_clash")
        batch.drop_column("case_completion")
