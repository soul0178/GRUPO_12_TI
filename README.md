# Sistema de Préstamos EPCC

Sistema de préstamo y reserva de equipos, libros y objetos de la EPCC (UNSA). Grupo 12.

| Carpeta | Contenido |
|---|---|
| `backend/` | API REST: Java 21, Spring Boot 3.5, PostgreSQL 16, Flyway, JWT |
| `frontend/` | Web: React 19 + TypeScript, Vite, Tailwind, TanStack Query |
| `docs/` | Informes (PDF), diagramas DDD/UML v3 (`.puml` + `.png`) y política de sanciones |
| `docker-compose.yml` | Base de datos PostgreSQL para desarrollo |

## Funcionalidades

- **Usuarios y roles:** estudiante, docente, administrativo, encargado (MANAGER) y administrador (ADMIN); inicio de sesión con JWT; búsqueda por texto y rol.
- **Inventario:** ítems por categoría (Equipo 4 h con garantía, Objeto 24 h, Libro 72 h); estados disponible, prestado, fuera de servicio y de baja.
- **Reservas:** sin domingos, dentro del horario de atención, sin solapes, máximo 3 ítems por usuario; expiran 30 min después del inicio. El personal las convierte en préstamo con **Entregar**.
- **Préstamos y devoluciones:** entrega solo de 07:00 a 20:10 (hora de Lima); el vencimiento se ajusta al horario; la devolución registra el estado físico (bueno, regular, dañado, perdido).
- **Sanciones:** no recoger una reserva (1 día), atraso (1 día por día), daño leve/moderado/extremo (3/15/60 días), pérdida (90 días); reincidencia ×2 / ×3 en 180 días; baneo con más de 2 faltas graves; el ADMIN confirma, rechaza, levanta o reduce. Detalle en [`docs/politica-sanciones.md`](docs/politica-sanciones.md).
- **Reportes:** historial de préstamos por usuario y por ítem, con devoluciones totales, normales, dañadas y perdidas (solo personal).
- **Políticas:** categorías y parámetros (máximo de ítems, minutos de expiración) editables por el ADMIN.

## Documentación

- [`docs/Informes/Informe_Sistema_EPCC_Grupo12.pdf`](docs/Informes): modelo DDD, módulos y políticas del sistema.
- [`docs/Informes/Actividades_Integrantes_Grupo12.pdf`](docs/Informes): actividades por integrante.
- [`docs/diagramas/`](docs/diagramas): dominio (circulación, soporte, sanciones), contextos y colaboraciones, estados y arquitectura (v3).

## Ejecutar en Ubuntu (22.04 / 24.04)

### 1. Requisitos
```bash
sudo apt update
sudo apt install -y git curl openjdk-21-jdk ca-certificates
# Node 22
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs
# Docker + Compose
sudo apt install -y docker.io docker-compose-v2
sudo usermod -aG docker $USER      # cerrar sesión y volver a entrar
```
Verifica: `java -version` (21), `node -v` (22), `docker compose version`.

### 2. Base de datos
```bash
docker compose up -d          # desde la raíz del proyecto
docker compose ps             # debe decir "healthy"
```
PostgreSQL queda en `localhost:5440`, base `loans`, usuario `loans`, clave `loans`.
**No hay que crear tablas a mano**: Flyway aplica las migraciones V1–V8 al arrancar el backend.

Acceso manual: `docker exec -it loans-db psql -U loans -d loans`
Reiniciar desde cero (borra datos): `docker compose down -v && docker compose up -d`

### 3. Backend (terminal 1)
```bash
cd backend
./mvnw spring-boot:run
```
- API: http://localhost:8080 · Swagger: http://localhost:8080/swagger-ui
- Admin de pruebas (solo perfil `dev`): `admin@epcc.unsa.edu.pe` / `Admin1234`
- Otro puerto: `SERVER_PORT=8095 ./mvnw spring-boot:run`

### 4. Frontend (terminal 2)
```bash
cd frontend
cp .env.example .env          # VITE_API_URL=http://localhost:8080/api
npm install
npm run dev
```
Abrir http://localhost:5173 e ingresar con el admin de pruebas.

### Pruebas
```bash
cd backend  && ./mvnw clean verify    # requiere Docker activo (Testcontainers)
cd frontend && npm test
```

## Producción
Perfil `prod`, sin valores por defecto; son obligatorias estas variables:
`DB_URL`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET` (mín. 32 caracteres), `CORS_ALLOWED_ORIGINS`.
```bash
cd backend && ./mvnw -DskipTests package
SPRING_PROFILES_ACTIVE=prod DB_URL=jdbc:postgresql://host:5432/loans DB_USER=... DB_PASSWORD=... \
JWT_SECRET=... CORS_ALLOWED_ORIGINS=https://tu-dominio java -jar target/loans-0.0.1-SNAPSHOT.jar
cd frontend && VITE_API_URL=https://tu-dominio/api npm run build   # sirve dist/ con nginx
```

## Problemas frecuentes
- **`permission denied` con docker**: falta `sudo usermod -aG docker $USER` y reiniciar sesión.
- **Puerto 5440 u 8080 ocupado**: `sudo ss -ltnp | grep -E '5440|8080'`.
- **Frontend sin datos / error CORS**: el backend debe estar en `dev` (permite `http://localhost:5173`).
- **`./mvnw: Permission denied`**: `chmod +x backend/mvnw`.

## Datos de demostración (alumnos, docentes, inventario y préstamos)

Con la base en marcha y el backend arrancado al menos una vez (para que Flyway cree las tablas), carga los datos de la clase:

```bash
docker exec -i loans-db psql -U loans -d loans -v ON_ERROR_STOP=1 < backend/db/seed/demo-data.sql
```

Crea 48 alumnos, 5 docentes, 2 administrativos, 20 ítems (8 equipos, 6 libros, 6 objetos) y 5 préstamos vigentes el 2 de diciembre de 2026.
Todos los usuarios nuevos tienen la contraseña inicial `Unsa2026`. El script es idempotente: se puede repetir sin duplicar datos.


## Historial de demostración (movimiento de meses pasados)

Después de cargar `demo-data.sql`, este script **borra todos los préstamos, garantías, reservas y sanciones** y genera cerca de 500 préstamos entre el 17-ago y el 25-nov-2026 (devoluciones normales, con atraso, dañadas y perdidas, con sus sanciones y reservas). Conserva usuarios, ítems y categorías, y deja 5 préstamos vigentes el 2-dic-2026:

```bash
docker exec -i loans-db psql -U loans -d loans -v ON_ERROR_STOP=1 < backend/db/seed/historial-demo.sql
```

Se puede repetir: siempre produce el mismo historial.
