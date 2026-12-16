# GEMINI.md — Guía Maestra de Contexto, Integraciones y Skills para Agentes IA

> **Proyecto:** `shinhua_app` — App móvil operativa de **Transportes Shinhua** (Flutter)
> **Paquete / Org:** `pe.shinhua.shinhua_app` · **Repo:** `ilandbz/shinhua_app`
> **Backend de referencia:** `https://transporte.macrocompany.net.pe/api/v1` (Laravel, repo `ilandbz/transporte`)
> **Principio rector:** Este repositorio es **SOLO el cliente móvil**. No dupliques lógica de negocio crítica del servidor aquí (emisión fiscal SUNAT, correlativos, autorización final de cupos, validación de reglas contables). Flutter consume la API, aplica validaciones preventivas de UX y gestiona el estado local/dispositivo.

---

## 1. Estado Real del Proyecto (Auditoría del Código Actual)

### ✅ Implementado en el cliente
- **Autenticación y seguridad de sesión:**
  - Login (`POST /auth/login`) seguido obligatoriamente de `GET /auth/me` para cargar `CurrentUser` completo (incluido `role` y `branch_id`).
  - Persistencia del Bearer token en `flutter_secure_storage` (con `encryptedSharedPreferences: true` en Android).
  - Cambio de contraseña autenticado (`POST /auth/change-password`) en `ChangePasswordScreen`.
  - Autenticación biométrica (`local_auth` con `biometricOnly: true`, `stickyAuth: true`): oferta post-login, ingreso con huella/rostro y pantalla de bloqueo automático (`AppLockScreen` vía `_AppLockObserver` en `MaterialApp.builder`) al volver de segundo plano (`paused` → `resumed`).
- **Diferenciación por rol (`CurrentUser`):**
  - `admin` → `/home-admin` (`HomeAdminScreen`): cabecera con perfil del usuario autenticado + rol (`CurrentUser.instance.roleLabel`), **Dashboard Ejecutivo del Día** conectado a `GET /admin/dashboard` (con selector de fecha `?fecha=YYYY-MM-DD`, recaudación + comparativa vs ayer, alertas SUNAT de CPE pendientes/rechazados, encomiendas en tránsito/por cobrar, jornadas activas/flota, desglose por método de pago y comprobantes SUNAT, últimos pasajes emitidos), pantalla **Flota en vivo** (`AdminFlotaVivaScreen`, mapa OSM con `GET /admin/jornadas/activas`), pantalla **Cupos de conductores** (`AdminConductoresResumenScreen` con `GET /admin/conductores/resumen`), accesos rápidos a venta de pasajes, registro de encomiendas, gestión de lugares e historial completo de toda la empresa (`allData: true`).
  - `conductor` → `/home` (`HomeScreen`): tarjeta de **Cupo Diario del Conductor** (`ResumenConductorCard`), tarjeta de **Jornada + GPS** (`JornadaCard`), venta de pasajes (con recarga automática del cupo al volver), registro de encomiendas e historial propio (`allData: false`).
  - `counter` → `/home` (`HomeScreen`): venta de pasajes, registro de encomiendas e historial propio (sin tarjetas exclusivas de `conductor`).
- **Venta simplificada de pasajes (`SellTicketScreen`):**
  - Modelo operativo actual basado en **Lugares libres** (`lugar_origen_id`, `lugar_destino_id`) y monto manual, **sin requerir viaje ni selección de asiento**.
  - Autocompletado de cliente por **DNI (8 dígitos)** o **RUC (11 dígitos)** contra `/consulta/dni/{dni}` y `/consulta/ruc/{ruc}` (autocompleta nombre y teléfono si proviene de caché de clientes).
  - Validaciones preventivas de **SUNAT** (RUC 20 obliga `FACTURA`, `FACTURA` exige 11 dígitos, `BOLETA >= S/ 700.00` exige DNI + nombre, fecha retroactiva máx. 3 días, prohibido fecha futura).
  - Validación preventiva de cupo diario para `conductor` (`puedeVender` y `montoDisponible`), más recarga automática ante HTTP `422`.
  - Soporte para `ida_vuelta` y `concepto` personalizado.
  - Descarga de comprobante en PDF (`GET /tickets/{id}/pdf`) y flujo guiado de **2 pasos para WhatsApp** (`wa.me/51...` + `Share.shareXFiles`).
- **Encomiendas (`RegisterPackageScreen` y `PackagesRepository`):**
  - Registro simplificado origen/destino por `Lugares`, con búsqueda DNI/RUC para remitente y destinatario, bultos, peso opcional, precio y `estado_pago` (`por_cobrar` | `pagado`).
  - Acciones en historial: entregar (`PATCH /packages/{id}/deliver`) y anular (`PATCH /packages/{id}/anular`).
- **Historial unificado (`HistorialScreen`):**
  - Dos pestañas: **Pasajes** (compartir PDF y anular con motivo obligatorio ≥ 3 caracteres) y **Encomiendas** (entregar y anular).
- **Jornadas y Tracking GPS (`JornadaCard`, `JornadaTrackingScreen`, `GpsTrackingService`):**
  - Inicio de jornada seleccionando vehículo activo (`POST /jornadas`), envío periódico de coordenadas cada **30 s** en primer plano (`POST /jornadas/{id}/gps`) con velocidad convertida de `m/s` a `km/h` (`* 3.6`), y cierre (`PATCH /jornadas/{id}/cerrar`).
  - Mapa interactivo con `flutter_map` + **OpenStreetMap** (sin API key) que refresca historial GPS cada **20 s** (`GET /jornadas/{id}/gps`) y traza polyline + marcadores de inicio y posición actual.
- **Gestión de Lugares (`LugaresManagementScreen`):**
  - Solo admin: listar todos (`GET /admin/lugares`), crear (`POST /admin/lugares`) y activar/desactivar (`PATCH /admin/lugares/{id}/toggle`).
- **Repositorios preparados (sin pantalla activa aún en el flujo principal):**
  - `RoutesManagementRepository` (`/admin/routes`, tarifas) y `UbigeoRepository` (`/ubigeo/...`).
  - `TripsRepository` y `CatalogRepository` (viajes/manifiestos, asientos con `layout_asientos`, sucursales, conductores).

### ⏳ Pendiente / Deuda Técnica Conocida
1. **Persistencia Offline real y Sync (`Drift`):**
   - `AppDatabase` y `TicketsTable` existen en `lib/core/db/`, pero **aún no se generó `app_database.g.dart`** ni se integró al flujo de venta.
   - ⚠️ **Desalineación de esquema:** `TicketsTable` conserva columnas del diseño antiguo (`trip_id`, `numero_asiento`, `origen_tramo`, `ubigeo_*`), mientras `POST /tickets` actual usa `lugar_origen_id`, `lugar_destino_id`, `precio`, `telefono_pasajero`, `ida_vuelta`, `concepto`. Antes de activar offline-first, alinear `TicketsTable` con el contrato actual y correr `build_runner`.
2. **Entornos de compilación:** `ApiClient` tiene `baseUrl` hardcodeado a producción; migrar a `--dart-define=API_BASE_URL=...` antes de builds de staging/release.
3. **Firma Release Android:** `android/app/build.gradle.kts` firma `release` con `signingConfigs.getByName("debug")`.
4. **Permisos iOS:** `ios/Runner/Info.plist` aún no declara `NSLocationWhenInUseUsageDescription` ni `NSFaceIDUsageDescription`.
5. **GPS en segundo plano real:** `GpsTrackingService` usa `Timer.periodic` solo en foreground; si se requiere tracking con pantalla apagada/app minimizada, integrar servicio foreground Android / background location.
6. **Push notifications (Firebase):** `firebase_core` y `firebase_messaging` están en `pubspec.yaml` pero aún no configurados (`google-services.json` / inicialización).
7. **Pruebas automatizadas:** `test/widget_test.dart` es el template default y referencia `MyApp()` en lugar de `ShinhuaApp()` (actualmente no compila en `flutter test`).

---

## 2. Stack Técnico y Dependencias Activas

| Capa | Paquete / Tecnología | Estado de uso actual |
|---|---|---|
| Framework | Flutter / Dart `>=3.4.0 <4.0.0`, Material 3 (seed `#16A34A`) | Activo |
| Estado | `StatefulWidget` + singletons (`CurrentUser`, `GpsTrackingService`); `flutter_riverpod` envuelve la app (`ProviderScope`) | Riverpod listo, sin providers activos aún |
| HTTP | `dio` (`^5.5.0`) vía `ApiClient.instance.dio` | Activo en todos los repositorios |
| Seguridad / Token | `flutter_secure_storage` (`^9.2.2`) + `local_auth` (`^2.3.0`) | Activo |
| DB Local Offline | `drift` (`^2.19.1`), `sqlite3_flutter_libs`, `path_provider` | Definido, pendiente de codegen e integración |
| Mapas / GPS | `geolocator` (`^13.0.1`), `flutter_map` (`^7.0.2`), `latlong2` (`^0.9.1`) | Activo (OpenStreetMap) |
| Compartir / Links | `share_plus` (`^10.1.2`), `url_launcher` (`^6.3.1`) | Activo (PDF + WhatsApp) |
| Utilidades | `uuid`, `intl`, `connectivity_plus`, `freezed_annotation`, `json_annotation` | `uuid` e `intl` activos; resto reservado |
| Navegación | `Navigator` con rutas nombradas (`/splash`, `/login`, `/home`, `/home-admin`, `/change-password`) + `MaterialPageRoute` | `go_router` en `pubspec.yaml`, no usado aún |
| Push | `firebase_core`, `firebase_messaging` | Reservado para fase final |
| Android Build | Gradle Kotlin DSL (`build.gradle.kts`), Java 17 / JVM 17, `FlutterFragmentActivity` | Activo |

---

## 3. Estructura Real del Proyecto (`lib/`)

```text
lib/
├── main.dart                                   ← MaterialApp, _AppLockObserver, _SplashDecider, rutas base
├── core/
│   ├── api/
│   │   └── api_client.dart                     ← Singleton Dio + Bearer interceptor + limpieza 401
│   ├── auth/
│   │   ├── app_lock_screen.dart                ← Overlay de bloqueo biométrico al volver de segundo plano
│   │   ├── biometric_service.dart              ← Wrapper de local_auth (biometricOnly + stickyAuth)
│   │   └── current_user.dart                   ← Singleton con id, name, email, role, branchId
│   ├── db/
│   │   ├── app_database.dart                   ← Drift DB (shinhua_local.sqlite, schemaVersion 1)
│   │   └── tables/tickets_table.dart           ← Tabla local tickets (pendiente alinear a flujo actual)
│   ├── gps/
│   │   └── gps_tracking_service.dart           ← Timer 30s + Geolocator → POST /jornadas/{id}/gps
│   └── storage/
│       └── secure_storage.dart                 ← auth_token + biometrico_activado
└── features/
    ├── admin/
    │   ├── data/
    │   │   ├── admin_dashboard_repository.dart    ← GET /admin/dashboard, /admin/jornadas/activas, /admin/conductores/resumen
    │   │   ├── routes_management_repository.dart  ← CRUD admin de rutas y tarifas
    │   │   └── ubigeo_repository.dart             ← Departamentos, provincias y distritos
    │   └── presentation/
    │       ├── admin_conductores_resumen_screen.dart ← Supervisión de cupos diarios de conductores
    │       └── admin_flota_viva_screen.dart          ← Mapa OSM en vivo de jornadas activas
    ├── auth/
    │   ├── data/auth_repository.dart              ← login, me, change-password, logout
    │   └── presentation/
    │       ├── change_password_screen.dart
    │       └── login_screen.dart
    ├── jornadas/
    │   ├── data/jornada_repository.dart           ← iniciar, cerrar, enviar/consultar GPS
    │   └── presentation/
    │       ├── jornada_card.dart
    │       └── jornada_tracking_screen.dart       ← Mapa OSM + polyline + velocidad
    ├── lugares/
    │   ├── data/
    │   │   ├── lugares_repository.dart            ← Catálogo operativo GET /lugares
    │   │   └── lugares_management_repository.dart ← CRUD admin /admin/lugares
    │   └── presentation/
    │       └── lugares_management_screen.dart
    ├── packages/
    │   ├── data/packages_repository.dart          ← Crear, listar, entregar, anular encomiendas
    │   └── presentation/
    │       └── register_package_screen.dart
    ├── tickets/
    │   ├── data/
    │   │   ├── consulta_repository.dart           ← DNI (8) / RUC (11) con normalización
    │   │   ├── resumen_conductor.dart             ← Modelo ResumenConductor (cupo diario)
    │   │   └── tickets_repository.dart            ← sellTicket, resumen, pdf, getMine/getAll, anular
    │   └── presentation/
    │       ├── resumen_conductor_card.dart
    │       └── sell_ticket_screen.dart            ← Venta + SUNAT + cupo + PDF + WhatsApp 2 pasos
    └── trips/
        ├── data/
        │   ├── catalog_repository.dart            ← /routes, /vehicles, /branches, /conductores
        │   └── trips_repository.dart              ← /trips, /trips/{id}/seats, /trips/{id}/close
        └── presentation/
            ├── historial_screen.dart              ← Tabs Pasajes + Encomiendas (propio / allData)
            ├── home_admin_screen.dart
            └── home_screen.dart
```

---

## 4. Contrato Completo de API Consumido (`/api/v1`)

Base URL actual: `https://transporte.macrocompany.net.pe/api/v1` · Header automático: `Accept: application/json` y `Authorization: Bearer <token>`.

### Autenticación
| Método | Endpoint | Payload / Query | Respuesta / Notas |
|---|---|---|---|
| `POST` | `/auth/login` | `{email, password}` | `{token, user}`. ⚠️ Llamar siempre `GET /auth/me` inmediatamente después para obtener `role` y `branch_id` completos. `401` = credenciales inválidas. |
| `GET` | `/auth/me` | — | `{id, name, email, role, branch_id}` (`role`: `admin \| conductor \| counter`). |
| `POST` | `/auth/change-password` | `{current_password, password, password_confirmation}` | `{message}`. Validación `422` si la contraseña actual falla o `< 8` chars. |
| `POST` | `/auth/logout` | — | Siempre limpiar `SecureStorage` y `CurrentUser` en `finally`. |

### Consulta de Documentos (Clientes / RENIEC / SUNAT)
| Método | Endpoint | Respuesta / Notas |
|---|---|---|
| `GET` | `/consulta/dni/{dni}` | `200 {datos: {...}}` · **`404` es respuesta válida** (no encontrado, retornar `null`, no error de red). |
| `GET` | `/consulta/ruc/{ruc}` | `200 {datos: {...}}` · **`404` es respuesta válida**. |

> **Normalización obligatoria de `datos`** (ya implementada en `ConsultaRepository`):
> Prioridad de extracción del nombre: `nombre_completo` → `razon_social` (SUNAT RUC) → `nombre + ' ' + apellidos` (RENIEC fresco) → `nombre` (caché clientes). El campo `telefono` solo viene si el registro proviene de la tabla local `clientes`.

### Lugares (Paraderos / Puntos Operativos)
| Método | Endpoint | Payload | Notas |
|---|---|---|---|
| `GET` | `/lugares` | — | Lista de lugares activos `{id, nombre, ...}` para selects de venta y encomiendas. |
| `GET` | `/admin/lugares` | — | Solo admin: lista completa con flag `activo`. |
| `POST` | `/admin/lugares` | `{nombre}` | Solo admin: crea lugar nuevo. |
| `PATCH` | `/admin/lugares/{id}/toggle` | — | Solo admin: activa/desactiva lugar. |

### Pasajes / Tickets
| Método | Endpoint | Payload / Query | Respuesta / Notas |
|---|---|---|---|
| `GET` | `/tickets/resumen-conductor` | — | `{tickets_emitidos, tickets_restantes, monto_acumulado, monto_disponible, limite_tickets, limite_monto, puede_vender}`. Solo relevante para rol `conductor`. |
| `POST` | `/tickets` | `{uuid_local, lugar_origen_id, lugar_destino_id, precio, dni_pasajero?, nombre_pasajero?, telefono_pasajero?, metodo_pago, tipo_documento, vehicle_id?, placa_vehiculo?, ida_vuelta, concepto?, emitido_en, emitido_en_contingencia}` | `metodo_pago`: `efectivo\|yape\|plin\|transferencia`. `tipo_documento`: `TICKET_INTERNO\|BOLETA\|FACTURA`. `emitido_en`: UTC ISO8601. Devuelve `{id, tipo_documento, numero_completo?, serie_cpe?, correlativo_cpe?, origen_tramo, destino_tramo, precio, ...}`. |
| `GET` | `/tickets/{id}/pdf` | — | Bytes binarios PDF (`ResponseType.bytes`). |
| `GET` | `/tickets` | `?mine=1` (propios) o sin filtro (admin) | Lista de pasajes vendidos. |
| `PATCH` | `/tickets/{id}/anular` | `{motivo}` | Anula ticket; el cliente exige motivo `>= 3` caracteres. |

### Encomiendas (Packages)
| Método | Endpoint | Payload / Query | Notas |
|---|---|---|---|
| `POST` | `/packages` | `{uuid_local, lugar_origen_id, lugar_destino_id, remitente_documento?, remitente_nombre?, remitente_telefono?, destinatario_documento?, destinatario_nombre?, destinatario_telefono?, descripcion, peso_kg?, cantidad_bultos, precio, estado_pago, emitido_en}` | `estado_pago`: `pagado \| por_cobrar`. |
| `GET` | `/packages` | `?mine=1` (propios) o sin filtro (admin) | Estados: `en_transito`, `entregado`, `anulado`. |
| `PATCH` | `/packages/{id}/deliver` | — | Marca encomienda como entregada. |
| `PATCH` | `/packages/{id}/anular` | — | Anula encomienda. |

### Jornadas y GPS
| Método | Endpoint | Payload / Query | Notas |
|---|---|---|---|
| `GET` | `/jornadas` | `?mine=1` | Buscar elemento con `estado == 'activa'`. |
| `POST` | `/jornadas` | `{vehicle_id, lat?, lng?}` | Inicia jornada; retorna `{id, vehicle: {placa, ...}, ...}`. |
| `PATCH` | `/jornadas/{id}/cerrar` | — | Cierra jornada; detener `GpsTrackingService.instance.stopTracking()`. |
| `POST` | `/jornadas/{id}/gps` | `{lat, lng, velocidad_kmh?}` | Enviado cada 30 s mientras la app está abierta. |
| `GET` | `/jornadas/{id}/gps` | — | Historial de puntos `{lat, lng, velocidad_kmh?, registrado_en}` para `flutter_map`. |

### Panel Administrador y Monitoreo (Solo `admin` — `403` otros roles)
| Método | Endpoint | Payload / Query | Respuesta / Notas |
|---|---|---|---|
| `GET` | `/admin/dashboard` | `?fecha=YYYY-MM-DD` (opcional, default hoy `America/Lima`) | `{fecha, resumen_hoy, comparativa_ayer, operacion, por_metodo_pago, por_tipo_documento, sunat_pendientes, ultimos_pasajes}`. |
| `GET` | `/admin/jornadas/activas` | — | Lista de jornadas con `estado = 'activa'`, conductor, vehículo y `ultima_posicion` (`lat`, `lng`, `velocidad_kmh`, `registrado_en`). |
| `GET` | `/admin/conductores/resumen` | — | Lista con el estado del cupo diario por conductor (`conductor_id`, `nombre`, `tickets_emitidos`, `tickets_restantes`, `limite_tickets`, `monto_acumulado`, `monto_disponible`, `limite_monto`, `puede_vender`). |

### Catálogos, Viajes (Manifiestos), Admin Rutas y Ubigeo
| Método | Endpoint | Notas |
|---|---|---|
| `GET` | `/routes` | Rutas con `tramos[]` y `tarifas[]`. |
| `GET` | `/vehicles?activo=1` | ⚠️ `layout_asientos` puede llegar como `String` JSON doblemente escapado; decodificar defensivamente si `is String`. |
| `GET` | `/branches` | ⚠️ Excepción del backend: columnas en **inglés** (`name`, `address`, `is_active`). |
| `GET` | `/conductores` | Solo admin: lista de usuarios `conductor`/`counter`. |
| `GET` | `/trips` / `GET /trips?mine=1` | Estados: `abierto`, `en_ruta`, `cerrado`. |
| `POST` | `/trips` | `{route_id, vehicle_id, fecha_salida, numero_manifiesto?, conductor_id?}`. |
| `GET` | `/trips/{id}/seats` | `{total, ocupados[], disponibles[], layout_asientos}` (decodificar `layout_asientos` si `is String`). |
| `PATCH` | `/trips/{id}/close` | Cierra viaje (`403` si no es dueño). |
| `GET/POST` | `/admin/routes` · `PATCH /admin/routes/{id}/toggle` | Gestión admin de rutas (`nombre, origen, destino, ubigeo_origen, ubigeo_destino`). |
| `POST` | `/admin/routes/{id}/tariffs` · `DELETE /admin/routes/tariffs/{id}` | Gestión admin de tarifas (`origen_tramo, destino_tramo, ubigeo_origen, ubigeo_destino, precio, clase: normal\|vip`). |
| `GET` | `/ubigeo/departamentos` · `/ubigeo/departamentos/{id}/provincias` · `/ubigeo/provincias/{id}/distritos` | Catálogo jerárquico de ubigeos de Perú. |

---

## 5. Skills y Playbooks de Integración para Agentes IA

Cuando un agente desarrolle o integre nuevas funcionalidades en este repositorio, debe aplicar los siguientes **skills operativos**:

### Skill A — Convenciones de Red, Modelos y Errores (Obligatorio)
1. **Cliente único:** Usar siempre `ApiClient.instance.dio`. Nunca instanciar `Dio()` aparte ni inyectar el header `Authorization` manualmente.
2. **Vocabulario español `snake_case`:** Mantener los nombres de claves JSON y columnas Drift idénticos a la API (`lugar_origen_id`, `dni_pasajero`, `velocidad_kmh`, `monto_disponible`, etc.). No traducir campos del backend a inglés (salvo la excepción conocida de `Branch`: `name`, `address`, `is_active`).
3. **Casteo numérico defensivo:** JSON de Laravel/PHP serializa decimales enteros (`25.00`) como `int` (`25`) o a veces como `String`. Usar siempre `(valor as num?)?.toDouble()` o `num.tryParse(valor.toString())?.toDouble()`, **nunca** `as double` directo.
4. **Extracción real de errores Laravel (`DioException`):** Nunca mostrar un mensaje genérico si el servidor devolvió causa específica. Leer en orden:
   - `data['error']` (regla de negocio puntual)
   - `data['errors']` (mapa de errores de validación `422`: unir listas con `', '` y campos con `' · '` o `'\n'`)
   - `data['message']` (mensaje estándar Laravel)
5. **Semántica HTTP `404`:** En endpoints de consulta (`/consulta/dni/{dni}`, `/consulta/ruc/{ruc}`), un `404` significa "persona/empresa no encontrada" — capturar `DioException` con `statusCode == 404` y devolver `null`.

### Skill B — Reglas Fiscales SUNAT y Cupo Diario en Ventas
Al modificar flujos de emisión (`SellTicketScreen`, `TicketsRepository` o futuras pantallas):
- **RUC de empresa (`20...`, 11 dígitos):** Forzar automáticamente `tipo_documento = 'FACTURA'` y deshabilitar `BOLETA`.
- **`FACTURA`:** Exigir obligatoriamente documento de 11 dígitos.
- **`BOLETA >= S/ 700.00`:** Exigir obligatoriamente `dni_pasajero` y `nombre_pasajero`.
- **Fecha de emisión (`emitido_en`):** Permitir hoy y hasta **3 días calendario atrás** (retroactividad SUNAT). Prohibir fechas futuras o anteriores a 3 días. Enviar en UTC (`toUtc().toIso8601String()`).
- **Cupo de conductor:** Solo aplica si `CurrentUser.instance.isConductor`. Bloquear emisión si `!puedeVender` o `precio > montoDisponible`. Tras una venta exitosa o tras recibir `422`, refrescar `GET /tickets/resumen-conductor`.

### Skill C — Comprobantes PDF y Envío por WhatsApp (2 Pasos)
- Descargar bytes con `Options(responseType: ResponseType.bytes)` desde `/tickets/{id}/pdf`.
- Guardar en `getTemporaryDirectory()` con nombre sanitizado (`{factura|boleta|ticket}_{numero_o_id}.pdf`).
- Si hay teléfono del pasajero, **mantener el flujo de 2 pasos** (`_ResultadoVenta`):
  1. Abrir `https://wa.me/51{9_digitos}` con `LaunchMode.externalApplication` (agrega prefijo `51` de Perú si son 9 dígitos) para que WhatsApp cree/active el chat aunque no sea contacto.
  2. Compartir el archivo con `Share.shareXFiles([XFile(file.path)], text: ...)`.

### Skill D — Biometría, Bloqueo en Segundo Plano y Android Nativo
- **Android `MainActivity`:** DEBE heredar de `FlutterFragmentActivity` (`android/app/src/main/kotlin/pe/shinhua/shinhua_app/MainActivity.kt`), requisito obligatorio de `local_auth`. Nunca revertirlo a `FlutterActivity`.
- **Ciclo de vida de `_AppLockObserver`:** Activar el bloqueo **solo** en transición `AppLifecycleState.paused` → `resumed`. **Nunca** usar `inactive`, porque el propio diálogo biométrico del SO dispara `inactive` y provocaría un bucle infinito de bloqueo.
- **Almacenamiento seguro:** Guardar tokens y flags sensibles solo en `SecureStorage` (`flutter_secure_storage`), jamás en `SharedPreferences`.

### Skill E — Jornadas, GPS y Mapas OpenStreetMap
- Antes de iniciar tracking, validar permisos y servicio con `GpsTrackingService.instance.ensurePermission()`.
- Detener siempre `GpsTrackingService.instance.stopTracking()` al cerrar jornada (y considerar detenerlo en logout si se amplía el flujo).
- En `TileLayer` de `flutter_map`, conservar `userAgentPackageName: 'pe.shinhua.shinhua_app'` para cumplir la política de uso de tiles de OpenStreetMap.
- Si se habilita compilación iOS, agregar `NSLocationWhenInUseUsageDescription` (y `NSFaceIDUsageDescription` para biometría) en `ios/Runner/Info.plist`.

### Skill F — Evolución Offline-First con Drift y Generación de Código
Antes de implementar persistencia local / sincronización batch (`POST /sync/batch`, `GET /sync/status`, `GET /sync/errors`):
1. Actualizar `lib/core/db/tables/tickets_table.dart` para que coincida con el payload actual de `POST /tickets` (y crear tablas adicionales si aplica para `packages` y caché de `lugares`).
2. Ejecutar generación de código:
   ```powershell
   dart run build_runner build --delete-conflicting-outputs
   ```
3. Mantener `uuid_local` (UUID v4 generado en cliente) como clave primaria e idempotency key contra el backend.

### Skill G — Herramientas y Skills de Agente Recomendados en Antigravity
Cuando trabajes en este workspace con agentes que disponen de skills del ecosistema:
- **`android-cli` y `android-device-hub`:** Úsalos para compilar, instalar, inspeccionar jerarquía UI (`android layout`), tomar capturas (`android screen`), ver logs (`adb logcat`) y depurar en emuladores AVD o dispositivos físicos Android (ej. OPPO Reno7).
- **Verificación tras cambios:** Ejecutar siempre `flutter analyze` después de editar archivos Dart. (Nota: `flutter test` requiere primero actualizar `test/widget_test.dart` de `MyApp()` a `ShinhuaApp()`).
- **PowerShell en Windows (JSON / curl):** Nunca usar `Out-File -Encoding utf8` para archivos JSON (agrega BOM invisible que rompe `curl`/parsers); usar `[System.IO.File]::WriteAllText($path, $json, [System.Text.UTF8Encoding]::new($false))`.

---

## 6. Errores Históricos y Gotchas (No Repetir)

| Problema | Causa raíz | Solución / Prevención |
|---|---|---|
| `type 'int' is not a subtype of type 'double'` | Laravel/JSON serializa precios enteros (`25.0`) como `int` (`25`) | Usar `(v as num?)?.toDouble()` o `num.tryParse(v.toString())` |
| `layout_asientos` llega como `String` escapado | Doble `json_encode` en algunos registros seedeados de vehículos | Verificar `if (layout is String) jsonDecode(layout)` antes de usarlo |
| Bucle infinito al desbloquear con huella | Reaccionar a `AppLifecycleState.inactive` en lugar de `paused` | Escuchar exclusivamente `paused` → `resumed` |
| `local_auth` falla silenciosamente en Android | `MainActivity` heredando de `FlutterActivity` en vez de `FlutterFragmentActivity` | Mantener `class MainActivity: FlutterFragmentActivity()` |
| Datos de usuario incompletos tras login | `/auth/login` puede omitir `branch_id` u otros campos | Llamar siempre `GET /auth/me` justo después de guardar el token |
| Build Android falla: `NDK ... did not have a source.properties file` | Descarga corrupta del NDK | Borrar `%LOCALAPPDATA%\Android\Sdk\ndk\<version>` y dejar que Gradle redescargue |
| `flutter test` falla en `test/widget_test.dart` | Archivo template aún referencia `MyApp()` | Actualizar test para instanciar `ShinhuaApp()` (con mocks de storage/red) |
| Error de compilación si se importa `AppDatabase` | `app_database.g.dart` no está generado todavía | Ejecutar `dart run build_runner build --delete-conflicting-outputs` tras alinear `TicketsTable` |
| `Branch` usa campos en inglés (`name`, `is_active`) | Inconsistencia real en tabla del backend | Respetar `name`/`address`/`is_active` solo en `/branches`; resto en español |

---

## 7. Checklist Rápido Antes de Entregar Cambios

- [ ] ¿Todas las llamadas HTTP pasan por `ApiClient.instance.dio`?
- [ ] ¿Los campos JSON/modelos mantienen `snake_case` en español igual al backend?
- [ ] ¿Los números desde JSON se parsean de forma segura (`as num?` / `num.tryParse`)?
- [ ] ¿Los errores `DioException` muestran el mensaje real del backend (`error`/`errors`/`message`)?
- [ ] ¿Se respetaron las reglas por rol (`CurrentUser.instance.isAdmin / isConductor / isCounter`)?
- [ ] ¿Se verificó `mounted` antes de `setState` o `Navigator`/`ScaffoldMessenger` tras `await`?
- [ ] ¿Se ejecutó `flutter analyze` sin nuevos errores?
