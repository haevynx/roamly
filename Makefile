.PHONY: infra-up infra-down api-setup api-migrate api-dev api-test api-lint mobile-setup mobile-dev mobile-gen mobile-test mobile-lint

# Infrastructure
infra-up:
	docker compose -f infra/docker-compose.yml up -d

infra-down:
	docker compose -f infra/docker-compose.yml down

# FastAPI Backend
api-setup:
	cd apps/api && uv sync --dev

api-migrate:
	cd apps/api && uv run alembic upgrade head

api-dev:
	cd apps/api && uv run uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

api-test:
	cd apps/api && uv run pytest -v

api-lint:
	cd apps/api && uv run ruff check . && uv run mypy app

# Flutter Mobile
mobile-setup:
	cd apps/mobile && flutter pub get && flutter gen-l10n

mobile-gen:
	cd apps/mobile && dart run build_runner build --delete-conflicting-outputs

mobile-dev:
	cd apps/mobile && flutter run -t lib/main_dev.dart --dart-define=ENV=dev

mobile-test:
	cd apps/mobile && flutter test

mobile-lint:
	cd apps/mobile && flutter analyze
