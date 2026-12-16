# Deploy a Railway (con migración de la base local)

Proyecto Railway: **melodious-creativity**, entorno `production`.

| Servicio | Qué es | URL |
|---|---|---|
| `MySQL` | `mysql:9.7`, base `truck_manager`, solo red privada (`mysql.railway.internal:3306`) | — |
| `truck-manager-back` | NestJS, build desde la raíz del repo (`cd backend && npm ci --include=dev && npm run build`, Railpack) | https://truck-manager-production.up.railway.app |
| `truck-manager-front` | Vite + Nginx (`frontend/Dockerfile`), root `/frontend` | https://truck-manager-front-production.up.railway.app |

Ambos servicios despliegan desde `jlombardo-17/truck-manager` (`main`). El front solo redeploya con cambios en `/frontend/**`.

## Configuración de servicios (IaC)

Build, start, healthcheck, fuente y réplicas se definen en `.railway/railway.ts`. Las variables quedan fuera del IaC (`variables: { managed: false }`) y se editan en Railway.

```bash
railway link --project melodious-creativity --environment production   # una vez por máquina
railway config plan     # revisar diferencias
railway config apply    # aplicar
```

Requiere el paquete `railway` (devDependency en el `package.json` de la raíz: `npm install`).

## 1. Migrar la base local → Railway

Reemplaza por completo `truck_manager` en Railway con la base local.

### Acceso temporal a la base

El MySQL de Railway no tiene acceso público. Para migrar:

1. Railway → `MySQL` → Settings → Networking → **TCP Proxy** en el puerto `3306` (o `railway api` con `tcpProxyCreate`).
2. `Copy-Item .env.railway.example .env.railway` y completar con el host/puerto del proxy y `MYSQL_ROOT_PASSWORD` del servicio MySQL.
3. **Al terminar, borrar el proxy.** El backend no lo necesita porque usa la red privada.

### Ejecutar

```powershell
.\scripts\db\restore-railway.ps1
```

1. Prueba la conexión a Railway.
2. Hace un dump fresco de la base local (`backend/.env`) → `backups/local-<fecha>.sql`.
3. Respalda la base actual de Railway → `backups/railway-<fecha>.sql` (se saltea si todavía no existe).
4. Pide escribir el nombre de la base para confirmar.
5. `DROP DATABASE` + `CREATE DATABASE` e importa el dump.
6. Compara `COUNT(*)` tabla por tabla (exit code 2 si algo no coincide).

Opciones: `-DumpFile <archivo>`, `-SkipRailwayBackup`, `-Force` (sin confirmación). Solo dump local: `.\scripts\db\dump-local.ps1`.

**Rollback:** `.\scripts\db\restore-railway.ps1 -DumpFile backups\railway-<fecha>.sql -SkipRailwayBackup`.

> Los usuarios también se copian: en producción se entra con los mismos usuarios/contraseñas que en local.

### Llevar la base a otra computadora (Railway o local → local)

1. Generar el dump en una máquina que tenga los datos:
   - Desde la base local: `.\scripts\db\dump-local.ps1` → `backups\local-<fecha>.sql`
   - Desde Railway (solo lectura; necesita el TCP Proxy y `.env.railway`): `.\scripts\db\dump-railway.ps1` → `backups\railway-<fecha>.sql`
2. Copiar el `.sql` a `backups\` en la otra computadora (fuera de git: tiene datos reales y hashes de contraseñas).
3. En la otra computadora, con MySQL 8 y `backend/.env` apuntando a `localhost`:

```powershell
.\scripts\db\restore-local.ps1                       # usa el .sql más reciente de backups\
.\scripts\db\restore-local.ps1 -DumpFile backups\railway-<fecha>.sql
```

Si la base local ya tiene tablas, primero la respalda en `backups\local-<fecha>.sql`. Después pide confirmar con el nombre de la base, la recrea, importa el dump y muestra las filas por tabla. Opciones: `-Database <nombre>` (otra base, no la de `backend/.env`), `-SkipLocalBackup`, `-Force`.

## 2. Variables del backend (`truck-manager-back`)

| Variable | Valor | Por qué |
|---|---|---|
| `NODE_ENV` | `production` | |
| `PORT` | `8080` | El dominio público apunta al 8080 |
| `DB_HOST` | `${{MySQL.MYSQLHOST}}` | Red privada |
| `DB_PORT` | `${{MySQL.MYSQLPORT}}` | |
| `DB_USERNAME` | `${{MySQL.MYSQLUSER}}` | |
| `DB_PASSWORD` | `${{MySQL.MYSQLPASSWORD}}` | |
| `DB_DATABASE` | `truck_manager` | |
| `DB_SYNC` | `false` | El esquema viene en el dump |
| `JWT_SECRET` / `JWT_EXPIRES_IN` | secreto / `24h` | |
| `FRONTEND_URL` | `https://truck-manager-front-production.up.railway.app` | CORS |
| `USD_TO_UYU_RATE` | `40` | Fallback de cotización |

## 3. Variables del frontend (`truck-manager-front`)

| Variable | Valor |
|---|---|
| `VITE_API_BASE_URL` | `https://truck-manager-production.up.railway.app` (se usa en el build: el front llama directo al backend) |
| `BACKEND_PUBLIC_URL` | `https://truck-manager-production.up.railway.app` (proxy `/api` de Nginx) |

## 4. Verificación

```bash
curl https://truck-manager-production.up.railway.app/health   # {"status":"ok"}
```

Y entrar al frontend con un usuario de la base.
