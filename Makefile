.PHONY: setup

# Install dependencies, start Postgres, and prepare the database
setup:
	bundle install
	yarn install --check-files
	yarn build:css
	docker compose up -d --wait postgres
	bin/rails db:prepare
	bin/rails log:clear tmp:clear
