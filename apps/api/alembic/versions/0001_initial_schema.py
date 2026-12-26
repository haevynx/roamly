"""Initial Roamly schema with PostGIS and pg_trgm extensions.

Revision ID: 0001_initial_schema
Revises:
Create Date: 2026-12-12
"""

from collections.abc import Sequence

import geoalchemy2
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0001_initial_schema"
down_revision: str | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.execute("CREATE EXTENSION IF NOT EXISTS postgis")
    op.execute("CREATE EXTENSION IF NOT EXISTS pg_trgm")

    op.create_table(
        "users",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("email", sa.String(255), nullable=False, unique=True),
        sa.Column("full_name", sa.String(120)),
        sa.Column("locale", sa.String(16), nullable=False, server_default="vi-VN"),
        sa.Column("preferred_currency", sa.CHAR(3), nullable=False, server_default="VND"),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
        sa.Column("deleted_at", sa.DateTime(timezone=True)),
    )

    op.create_table(
        "user_entitlements",
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("plan_tier", sa.String(24), nullable=False, server_default="free"),
        sa.Column("status", sa.String(24), nullable=False, server_default="active"),
        sa.Column("revenuecat_app_user_id", sa.String(128), unique=True),
        sa.Column("current_period_end", sa.DateTime(timezone=True)),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
    )

    op.create_table(
        "usage_ledger",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("period_yyyymm", sa.CHAR(6), nullable=False),
        sa.Column("trips_generated", sa.Integer, nullable=False, server_default="0"),
        sa.Column("ai_edits_used", sa.Integer, nullable=False, server_default="0"),
        sa.Column("total_tokens", sa.Integer, nullable=False, server_default="0"),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
        sa.UniqueConstraint("user_id", "period_yyyymm", name="uq_usage_user_period"),
    )

    op.create_table(
        "places",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("source_provider", sa.String(32), nullable=False),
        sa.Column("external_place_id", sa.String(128), nullable=False, unique=True),
        sa.Column("name", sa.String(255), nullable=False),
        sa.Column("localized_names", postgresql.JSONB, nullable=False, server_default="{}"),
        sa.Column("address", sa.Text),
        sa.Column("city_slug", sa.String(64), nullable=False),
        sa.Column(
            "location",
            geoalchemy2.Geography(geometry_type="POINT", srid=4326),
            nullable=False,
        ),
        sa.Column("category", sa.String(48), nullable=False),
        sa.Column("price_level", sa.SmallInteger),
        sa.Column("rating", sa.Numeric(3, 2)),
        sa.Column("opening_hours", postgresql.JSONB, nullable=False, server_default="{}"),
        sa.Column("photo_url", sa.Text),
        sa.Column("quality_score", sa.SmallInteger, nullable=False, server_default="50"),
        sa.Column(
            "last_verified_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_places_city_cat_quality", "places", ["city_slug", "category", "quality_score"])
    op.execute("CREATE INDEX ix_places_name_trgm ON places USING gin (name gin_trgm_ops)")

    op.create_table(
        "offline_map_packs",
        sa.Column("pack_id", sa.String(64), primary_key=True),
        sa.Column("city_name", sa.String(120), nullable=False),
        sa.Column("country_code", sa.CHAR(2), nullable=False),
        sa.Column("bbox", postgresql.JSONB, nullable=False),
        sa.Column("pmtiles_r2_key", sa.String(255), nullable=False),
        sa.Column("size_bytes", sa.BigInteger, nullable=False),
        sa.Column("version", sa.String(32), nullable=False),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
    )

    op.create_table(
        "trips",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("title", sa.String(160), nullable=False),
        sa.Column("destination_name", sa.String(120), nullable=False),
        sa.Column("destination_country_code", sa.CHAR(2), nullable=False, server_default="VN"),
        sa.Column("map_pack_id", sa.String(64)),
        sa.Column("start_date", sa.Date, nullable=False),
        sa.Column("end_date", sa.Date, nullable=False),
        sa.Column("budget_amount", sa.Numeric(14, 2), nullable=False),
        sa.Column("budget_currency", sa.CHAR(3), nullable=False, server_default="VND"),
        sa.Column("travelers_count", sa.SmallInteger, nullable=False, server_default="2"),
        sa.Column("preferences", postgresql.JSONB, nullable=False, server_default="{}"),
        sa.Column("status", sa.String(24), nullable=False, server_default="ready"),
        sa.Column("version", sa.Integer, nullable=False, server_default="1"),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
        sa.Column("deleted_at", sa.DateTime(timezone=True)),
    )
    op.create_index("ix_trips_user_id", "trips", ["user_id"])

    op.create_table(
        "trip_days",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "trip_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trips.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("day_number", sa.SmallInteger, nullable=False),
        sa.Column("trip_date", sa.Date),
        sa.Column("theme", sa.String(160), nullable=False),
        sa.Column("summary", sa.Text),
        sa.UniqueConstraint("trip_id", "day_number", name="uq_trip_day_number"),
    )

    op.create_table(
        "trip_activities",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "trip_day_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trip_days.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "place_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("places.id", ondelete="SET NULL"),
        ),
        sa.Column("sort_order", sa.SmallInteger, nullable=False, server_default="0"),
        sa.Column("start_time", sa.Time),
        sa.Column("duration_mins", sa.SmallInteger, nullable=False, server_default="90"),
        sa.Column("custom_title", sa.String(180), nullable=False),
        sa.Column("category", sa.String(48), nullable=False),
        sa.Column("estimated_cost", sa.Numeric(12, 2), nullable=False, server_default="0"),
        sa.Column("notes", sa.Text),
        sa.Column("ai_rationale", sa.Text),
        sa.Column("is_verified", sa.Boolean, nullable=False, server_default="false"),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
    )

    op.create_table(
        "ai_generation_logs",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "trip_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("trips.id", ondelete="SET NULL"),
        ),
        sa.Column("action_type", sa.String(32), nullable=False),
        sa.Column("prompt_version", sa.String(32), nullable=False),
        sa.Column("model_name", sa.String(64), nullable=False),
        sa.Column("input_tokens", sa.Integer, nullable=False, server_default="0"),
        sa.Column("output_tokens", sa.Integer, nullable=False, server_default="0"),
        sa.Column("latency_ms", sa.Integer, nullable=False, server_default="0"),
        sa.Column("estimated_cost_usd", sa.Numeric(10, 6), nullable=False, server_default="0"),
        sa.Column("status", sa.String(24), nullable=False),
        sa.Column("error_code", sa.String(64)),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()
        ),
    )


def downgrade() -> None:
    op.drop_table("ai_generation_logs")
    op.drop_table("trip_activities")
    op.drop_table("trip_days")
    op.drop_table("trips")
    op.drop_table("offline_map_packs")
    op.drop_index("ix_places_city_cat_quality", table_name="places")
    op.execute("DROP INDEX IF EXISTS ix_places_name_trgm")
    op.drop_table("places")
    op.drop_table("usage_ledger")
    op.drop_table("user_entitlements")
    op.drop_table("users")
