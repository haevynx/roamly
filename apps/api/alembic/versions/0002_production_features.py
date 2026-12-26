"""Production features: Auth OTP, Trip Hub (Expenses, Packing, Bookings), Favorites, Share.

Revision ID: 0002_production_features
Revises: 0001_initial_schema
Create Date: 2026-12-18
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0002_production_features"
down_revision: str | None = "0001_initial_schema"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("auth_provider", sa.String(24), nullable=False, server_default="email"),
    )
    op.add_column(
        "users",
        sa.Column(
            "travel_style",
            postgresql.JSONB(),
            nullable=False,
            server_default=sa.text("'{}'::jsonb"),
        ),
    )

    op.add_column("trips", sa.Column("share_slug", sa.String(48), unique=True))
    op.add_column(
        "trips",
        sa.Column("is_public", sa.Boolean(), nullable=False, server_default=sa.text("false")),
    )
    op.add_column("trips", sa.Column("cover_image", sa.String(128)))

    op.add_column(
        "trip_activities",
        sa.Column("is_completed", sa.Boolean(), nullable=False, server_default=sa.text("false")),
    )

    op.create_table(
        "auth_otp_codes",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("email", sa.String(255), nullable=False),
        sa.Column("code_hash", sa.String(128), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("consumed_at", sa.DateTime(timezone=True)),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_auth_otp_codes_email", "auth_otp_codes", ["email"])

    op.create_table(
        "trip_expenses",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "trip_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trips.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("title", sa.String(160), nullable=False),
        sa.Column("category", sa.String(32), nullable=False, server_default="food"),
        sa.Column("amount", sa.Numeric(14, 2), nullable=False),
        sa.Column("currency", sa.CHAR(3), nullable=False, server_default="VND"),
        sa.Column("paid_by", sa.String(80), nullable=False, server_default="Me"),
        sa.Column("split_between", sa.SmallInteger(), nullable=False, server_default="1"),
        sa.Column("expense_date", sa.Date(), nullable=False),
        sa.Column("notes", sa.Text()),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_trip_expenses_trip_id", "trip_expenses", ["trip_id"])

    op.create_table(
        "trip_packing_items",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "trip_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trips.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("title", sa.String(160), nullable=False),
        sa.Column("category", sa.String(32), nullable=False, server_default="essentials"),
        sa.Column("is_packed", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("is_ai_suggested", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("sort_order", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_trip_packing_items_trip_id", "trip_packing_items", ["trip_id"])

    op.create_table(
        "trip_bookings",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "trip_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trips.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("booking_type", sa.String(32), nullable=False, server_default="hotel"),
        sa.Column("title", sa.String(180), nullable=False),
        sa.Column("provider_name", sa.String(120)),
        sa.Column("confirmation_code", sa.String(80)),
        sa.Column("start_datetime", sa.String(40)),
        sa.Column("end_datetime", sa.String(40)),
        sa.Column("address", sa.Text()),
        sa.Column("amount", sa.Numeric(14, 2), nullable=False, server_default="0"),
        sa.Column("currency", sa.CHAR(3), nullable=False, server_default="VND"),
        sa.Column("notes", sa.Text()),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_trip_bookings_trip_id", "trip_bookings", ["trip_id"])

    op.create_table(
        "user_favorites",
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("item_type", sa.String(16), primary_key=True),
        sa.Column("item_id", sa.String(128), primary_key=True),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )


def downgrade() -> None:
    op.drop_table("user_favorites")
    op.drop_table("trip_bookings")
    op.drop_table("trip_packing_items")
    op.drop_table("trip_expenses")
    op.drop_table("auth_otp_codes")
    op.drop_column("trip_activities", "is_completed")
    op.drop_column("trips", "cover_image")
    op.drop_column("trips", "is_public")
    op.drop_column("trips", "share_slug")
    op.drop_column("users", "travel_style")
    op.drop_column("users", "auth_provider")
