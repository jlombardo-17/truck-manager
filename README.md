# 🚚 Truck Manager - Sistema de Gestión de Flota

Sistema integral de gestión y mantenimiento de flota de camiones, con control de choferes, viajes, mantenimiento y análisis de rentabilidad.

## 📋 Características

- **Gestión de Camiones**: CRUD completo, documentación, historial
- **Gestión de Choferes**: Asignaciones, datos personales, documentación
- **Viajes**: Registro con rutas en mapa, cálculo automático de distancias
- **Mantenimiento**: Registro de actividades, alertas, documentación
- **Salarios**: Base mensual + porcentaje de lo facturado
- **Dashboard**: KPIs y analítica de rentabilidad
- **Reportes**: Exportación a PDF/Excel

## 🛠️ Stack Tecnológico

- **Frontend**: React.js + Vite + TypeScript
- **Backend**: Node.js + NestJS + TypeScript
- **Base de Datos**: MySQL
- **Styling**: Custom CSS con Design System (Manrope + Plus Jakarta Sans)
- **Mapas**: Leaflet + OSRM (cálculo de distancias por carretera)
- **Gráficas**: Chart.js
- **Reportes**: jsPDF + jspdf-autotable (PDF/Excel export)

## 📁 Estructura del Proyecto

```
truck-manager/
├── backend/              # API NestJS
│   ├── src/
│   │   ├── modules/     # Módulos de negocio
│   │   ├── common/      # Utilidades compartidas
│   │   └── main.ts
│   ├── package.json
│   └── tsconfig.json
├── frontend/            # Aplicación React
│   ├── src/
│   │   ├── components/
│   │   ├── pages/
│   │   ├── services/
│   │   └── App.tsx
│   ├── package.json
│   └── vite.config.ts
├── docs/                # Documentación complementaria
│   ├── README.md        # Índice de documentación
│   ├── QUICK_START.md   # Inicio rápido
│   └── ...
├── .gitignore
├── README.md
└── docker-compose.yml   # (Opcional para desarrollo)
```

## 📚 Documentación

- [Índice de documentación](docs/README.md): índice central con guías, referencia técnica, testing y documentos históricos.
- [Quick Start](docs/QUICK_START.md): arranque rápido del proyecto.
- [Setup](docs/SETUP.md): instalación completa y troubleshooting.
- [API Endpoints](docs/API_ENDPOINTS.md): referencia de endpoints del backend.
- [Database Schema](docs/DATABASE_SCHEMA.md): referencia de base de datos.

## 📚 Guías de UI

- [UI Navigation Guidelines](docs/UI_NAVIGATION_GUIDELINES.md): convención de BackButton, variantes y criterios de uso.

## 🚀 Inicio Rápido

### Requisitos
- Node.js 18+
- MySQL 8.0+
- Git

### Instalación Backend
```bash
cd backend
npm install
npm run start:dev
```

### Instalación Frontend
```bash
cd frontend
npm install
npm run dev
```

## 🚂 Deploy En Railway

El repo se despliega en Railway como 3 servicios: `truck-manager-back` (NestJS), `truck-manager-front` (Vite + Nginx) y `MySQL`.

La configuración de build/deploy de los servicios vive en `.railway/railway.ts` (Infrastructure as Code). Después de editarlo:

```bash
railway config plan    # revisar cambios
railway config apply   # aplicar
```

Las variables de entorno no las maneja el IaC: se editan en Railway. Ver `docs/DEPLOY_RAILWAY.md` para variables, migración de base y verificación.

### Variables de entorno mínimas

Backend:

- `PORT` (Railway la inyecta automáticamente)
- `API_PORT` (opcional; fallback local)
- `NODE_ENV=production`
- `DB_HOST`
- `DB_PORT`
- `DB_DATABASE`
- `DB_USERNAME`
- `DB_PASSWORD`
- `JWT_SECRET`
- `FRONTEND_URL` (URL pública del frontend)

Frontend:

- `VITE_API_BASE_URL` (URL pública del backend, por ejemplo `https://tu-backend.up.railway.app`)
- `BACKEND_PUBLIC_URL` (URL pública del backend para que nginx proxyee `/api/*` en runtime; ejemplo `https://tu-backend.up.railway.app`)

Nota para Railway:

- Si `VITE_API_BASE_URL` no está definido, el frontend seguirá usando `/api`.
- En ese caso `BACKEND_PUBLIC_URL` es obligatoria para que nginx redirija `/api/*` al backend y no responda `index.html`.

## 📦 Próximos Pasos

1. [ ] Configurar base de datos MySQL
2. [ ] Crear esquema de BD
3. [ ] Implementar autenticación JWT
4. [ ] Crear módulos backend (Camiones, Choferes, Viajes, etc.)
5. [ ] Crear interfaces frontend
6. [ ] Integración con mapas
7. [ ] Sistema de reportes

## 👨‍💻 Contribuidores

- [jlombardo-17](https://github.com/jlombardo-17)

## 📄 Licencia

MIT
