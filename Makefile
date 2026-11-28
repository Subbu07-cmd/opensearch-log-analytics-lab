.PHONY: up down logs clean queries health onboard explain

up:        ## start everything
	docker compose up -d --build

down:      ## stop, keep data
	docker compose down

clean:     ## stop and delete data
	docker compose down -v

logs:      ## follow Fluent Bit
	docker compose logs -f fluent-bit

health:
	curl -s localhost:9200/_cluster/health?pretty

queries:   ## run all example queries
	sh run-queries.sh

# make onboard ENV=dev SOURCE=billing RETAIN=14d
onboard:   ## onboard a new source (ISM policy, template, data stream, index pattern)
	sh setup/onboard-source.sh $(ENV) $(SOURCE) $(RETAIN)

explain:   ## show ISM state of the data stream backing indices
	curl -s 'localhost:9200/_plugins/_ism/explain/.ds-*?pretty'
