# CLAUDE.md — Contexto del Proyecto
# Shinhua App (Flutter) · Para agentes IA

> Backend de referencia: `transporte.macrocompany.net.pe` (repo `ilandbz/transporte`).
> Este proyecto es SOLO el cliente móvil. No dupliques lógica de negocio del
> backend aquí — todo cálculo de precios, validaciones de asiento, SUNAT, etc.
> vive en el servidor. Flutter solo consume la API y maneja estado local/offline.

---

## Estado del proyecto al 10/07/2026

### ✅ Implementado y probado en dispositivo real (OPPO Reno7, Android 13)
- Login contra `POST /auth/login`, token guardado en `flutter_secure_storage`.
- Splash que valida sesión contra `GET /auth/me` al abrir la app.
- Home: lista **todos** los viajes activos del usuario (`abierto` + `en_ruta`),
  no solo uno — un mismo usuario puede operar varios viajes/vehículos a la vez.
  FAB "Abrir viaje" siempre visible.
- Abrir viaje: selector de ruta/vehículo desde catálogo real (`GET /routes`,
  `GET /vehicles`), date picker, `POST /trips`.
- Mapa de asientos: consume `GET /trips/{trip}/seats` (incluye
  `layout_asientos` del vehículo), grid visual con filas/columnas/pasillo,
  distinción normal/vip/ocupado, animación al tocar.
- Venta de pasaje: **DNI primero** — se busca contra `GET /consulta/dni/{dni}`
  y autocompleta nombre si existe; si no, se llena manual. Luego tramo
  (con ubigeos), método de pago, tipo de comprobante → `POST /tickets`.
- Manejo de errores de venta: se muestra el mensaje real que devuelve el
  backend (`error`/`message`/`errors`), no un texto genérico adivinado.

### ⏳ Pendiente (próximos pasos, en orden)
1. Persistencia offline real con Drift (`tickets_table.dart` ya existe pero
   el flujo de venta aún no escribe ahí primero — hoy la venta requiere
   conexión directa a `/tickets`).
2. `SyncService` que suba tickets pendientes por `POST /sync/batch` y
   consuma `GET /sync/status` / `GET /sync/errors`.
3. Registrar encomiendas (`POST /packages`).
4. GPS en background durante `en_ruta` (`POST /trips/{trip}/gps`).
5. Endpoint/acción para pasar el viaje de `abierto` → `en_ruta` (no existe
   aún en el backend, hay que definirlo antes de implementar el botón
   "Iniciar ruta").
6. Cierre de viaje (`PATCH /trips/{trip}/close`).
7. Diferenciación de UI por rol (`role` de `GET /auth/me`) — hoy todos los
   roles ven exactamente las mismas pantallas.

---

## Stack técnico DEFINITIVO

| Capa | Tecnología |
|---|---|
| Estado | `flutter_riverpod` (aún no se usa activamente, dejado listo en pubspec) |
| HTTP | `dio` vía `ApiClient` singleton (`lib/core/api/api_client.dart`) |
| DB local offline | `drift` (SQLite) — tabla de tickets creada, **sync aún no implementado** |
| Token | `flutter_secure_storage`, nunca `SharedPreferences` |
| Navegación | `Navigator` con rutas nombradas simples (no se usa `go_router` todavía pese a estar en pubspec) |
| Org/paquete | `pe.shinhua.shinhua_app` |

---

## Convención de nombres — IMPORTANTE

Los modelos Dart usan **los mismos nombres de campo que la API, en español**
(`numero_asiento`, `origen_tramo`, `ubigeo_destino`, etc.), NO se traducen a
inglés ni a camelCase. Esto es intencional para evitar mapeo manual constante
entre backend y frontend. Mantener esta convención en todo código nuevo.

Excepción conocida del propio backend: el modelo `Branch` usa columnas en
inglés (`name`, `is_active`) mientras el resto del sistema usa español
(`nombre`, `activo`). Es una inconsistencia real de la BD, no un bug del
cliente — ya está documentada también en el `CLAUDE.md` del backend.

---

## Estructura de carpetas

```
lib/
  core/
    api/api_client.dart          ← Dio + interceptor Bearer + manejo 401
    storage/secure_storage.dart  ← token seguro
    db/                          ← Drift (tickets_table.dart, app_database.dart)
  features/
    auth/
      data/auth_repository.dart
      presentation/login_screen.dart
    trips/
      data/catalog_repository.dart   (GET /routes, /vehicles, /branches)
      data/trips_repository.dart     (GET/POST /trips, GET /trips/{id}/seats)
      presentation/home_screen.dart
      presentation/open_trip_screen.dart
    tickets/
      data/tickets_repository.dart   (POST /tickets)
      data/consulta_repository.dart  (GET /consulta/dni/{dni})
      presentation/seat_map_screen.dart  (mapa de asientos + formulario de venta)
  main.dart
```

---

## Endpoints consumidos (contrato real verificado con curl en producción)

```
POST   /api/v1/auth/login          {email, password} → {token, user}
GET    /api/v1/auth/me             → user actual

GET    /api/v1/routes              → [{id, nombre, tramos:[{origen, destino,
                                        ubigeo_origen, ubigeo_destino,
                                        tarifas:[{clase, precio}]}]}]
GET    /api/v1/vehicles?activo=1   → [{id, placa, marca, modelo, tipo,
                                        capacidad_asientos,
                                        layout_asientos, activo}]
                                        ⚠️ layout_asientos puede venir como
                                        string JSON doblemente escapado en
                                        algunos vehículos (dato mal seedeado
                                        en BD) — el repo ya lo normaliza con
                                        jsonDecode defensivo, pero vale la
                                        pena que el backend lo corrija en
                                        origen eventualmente.
GET    /api/v1/branches            → [{id, name, address, is_active}]

GET    /api/v1/trips?mine=1        → [{id, route_id, route:{...}, vehicle_id,
                                        placa_vehiculo, fecha_salida,
                                        numero_manifiesto, estado}]
POST   /api/v1/trips               {route_id, vehicle_id, fecha_salida,
                                     numero_manifiesto?}
GET    /api/v1/trips/{id}/seats    → {total, ocupados[], disponibles[],
                                       layout_asientos}

POST   /api/v1/tickets             {trip_id, uuid_local, numero_asiento,
                                     clase, origen_tramo, destino_tramo,
                                     ubigeo_origen, ubigeo_destino,
                                     dni_pasajero?, nombre_pasajero?,
                                     metodo_pago, tipo_documento,
                                     emitido_en, emitido_en_contingencia}
                                     ⚠️ 'clase' es OBLIGATORIO — si se omite,
                                     el backend lanza excepción de índice
                                     indefinido (bug ya corregido, pero
                                     cualquier nuevo endpoint de venta debe
                                     recordar incluirlo).

GET    /api/v1/consulta/dni/{dni}  → 200 {encontrado:true, datos:{...}}
                                     404 {encontrado:false}
                                     ⚠️ 404 es una respuesta VÁLIDA (persona
                                     no encontrada), no un error de red —
                                     manejar con try/catch específico para
                                     status 404, no como fallo genérico.
                                     Forma de 'datos' varía: si viene de
                                     caché trae 'nombre' ya completo; si
                                     viene de la API externa trae 'nombre'
                                     (solo nombres) + 'apellidos' separado.
```

---

## Errores resueltos (para no repetirlos)

| Error | Causa | Solución |
|---|---|---|
| `type 'int' is not a subtype of type 'double'` al leer precio | JSON serializa precios enteros (25.0) como int (25) | Castear con `(valor as num?)?.toDouble()`, nunca `as double` directo |
| `layout_asientos` llega como string con comillas escapadas | Dato seedeado con doble `json_encode` en algunos vehículos | Decodificar con `jsonDecode` si `is String` antes de usar |
| Venta de ticket fallaba con mensaje genérico "asiento tomado" | Faltaba el campo `clase` tanto en el payload de Flutter como en la validación del backend (`$request->validate()` descarta campos no declarados) | Agregar `'clase'` en el payload Y en las reglas de validación de Laravel — ambos lados, no solo uno |
| Build de Android fallaba con `NDK ... did not have a source.properties file` | Descarga corrupta del NDK | Borrar `%LOCALAPPDATA%\Android\Sdk\ndk\<version>` y dejar que Gradle la redescargue |
| PowerShell rompía JSON en curl (`Out-File -Encoding utf8` agrega BOM) | BOM invisible al inicio del archivo | Usar `[System.IO.File]::WriteAllText(...)` para escribir sin BOM |

---

## Reglas para código nuevo

```
✅ USAR:  nombres de campo en español, iguales a la API
✅ USAR:  ApiClient.instance.dio para cualquier llamada HTTP nueva
✅ USAR:  try/catch específico de DioException para mostrar el error real
          del backend (data['error'] / data['message'] / data['errors'])
✅ USAR:  flutter_secure_storage para cualquier dato sensible

❌ NO:    traducir campos del backend a inglés/camelCase
❌ NO:    mensajes de error genéricos ("algo salió mal") cuando el backend
          ya devuelve la causa específica
❌ NO:    asumir que un 404 siempre es un error — algunos endpoints
          (ej. /consulta/dni) lo usan como respuesta válida de "no encontrado"
❌ NO:    guardar tokens en SharedPreferences
```
