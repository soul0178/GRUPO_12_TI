# Makefile del Sistema de Préstamos EPCC (Grupo 12)
# Uso: make help

DB_CONTAINER := loans-db
PSQL := docker exec -i $(DB_CONTAINER) psql -U loans -d loans -v ON_ERROR_STOP=1

.PHONY: help run db backend frontend setup demo seed historial test stop reset psql

help: ## Muestra esta ayuda
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

run: db setup ## Levanta todo: base de datos, backend (8080) y frontend (5173)
	@echo "Backend: http://localhost:8080  |  Frontend: http://localhost:5173  |  Ctrl+C para detener"
	@$(MAKE) -j2 --no-print-directory backend frontend

db: ## Inicia PostgreSQL con Docker y espera a que esté listo
	docker compose up -d
	@until [ "$$(docker inspect -f '{{.State.Health.Status}}' $(DB_CONTAINER) 2>/dev/null)" = "healthy" ]; do echo "Esperando la base de datos..."; sleep 2; done
	@echo "Base de datos lista (localhost:5440)"

backend: ## Arranca solo el backend (Spring Boot)
	cd backend && ./mvnw spring-boot:run

frontend: ## Arranca solo el frontend (Vite)
	cd frontend && npm run dev

setup: ## Prepara el frontend (.env y npm install) si hace falta
	@[ -f frontend/.env ] || cp frontend/.env.example frontend/.env
	@[ -d frontend/node_modules ] || (cd frontend && npm install)

demo: db setup ## Carga datos de demostración y el historial (arranca el backend un momento)
	@echo "Arrancando el backend para crear las tablas..."
	@cd backend && (./mvnw -q spring-boot:run > /tmp/loans-backend.log 2>&1 & echo $$! > /tmp/loans-backend.pid)
	@until [ "$$(docker exec $(DB_CONTAINER) psql -U loans -d loans -tAc "select count(*) from flyway_schema_history where success and version = '8'" 2>/dev/null)" = "1" ]; do echo "Esperando migraciones..."; sleep 3; done
	@$(MAKE) --no-print-directory seed historial
	@pkill -P $$(cat /tmp/loans-backend.pid) 2>/dev/null; kill $$(cat /tmp/loans-backend.pid) 2>/dev/null; true
	@echo "Datos cargados. Ahora usa: make run"

seed: ## Carga alumnos, docentes, administrativos, ítems y préstamos vigentes
	$(PSQL) < backend/db/seed/demo-data.sql

historial: ## Genera el historial de movimiento (BORRA préstamos, reservas y sanciones)
	$(PSQL) < backend/db/seed/historial-demo.sql

test: ## Ejecuta las pruebas del backend y del frontend
	cd backend && ./mvnw clean verify
	cd frontend && npm test

stop: ## Detiene la base de datos (conserva los datos)
	docker compose stop

reset: ## Borra la base de datos y la crea de nuevo (pierde los datos)
	docker compose down -v
	docker compose up -d

psql: ## Abre una consola SQL en la base de datos
	docker exec -it $(DB_CONTAINER) psql -U loans -d loans
