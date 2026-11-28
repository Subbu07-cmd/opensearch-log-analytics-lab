.PHONY: up down logs clean queries health

up:        ## start everything
	docker compose up -d --build

down:      ## stop, keep data
	docker compose down

clean:     ## stop and delete data
	docker compose down -v

logs:      ## follow the generator
	docker compose logs -f generator

health:
	curl -s localhost:9200/_cluster/health?pretty

queries:   ## run all example queries
	sh run-queries.sh
