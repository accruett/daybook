.PHONY: setup

# Install dependencies, start Postgres, and prepare the database
setup:
	bundle install
	docker compose up -d --wait postgres
	bin/rails db:prepare
	bin/rails log:clear tmp:clear
