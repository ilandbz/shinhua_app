# Transportes Shinhua — App Móvil Operativa (`shinhua_app`)

Cliente móvil en **Flutter** para la operación diaria de **Transportes Shinhua** (venta de pasajes, registro de encomiendas, control de jornadas con seguimiento GPS y gestión de lugares).

- **Paquete / Application ID:** `pe.shinhua.shinhua_app`
- **Backend de referencia:** `https://transporte.macrocompany.net.pe/api/v1` (API Laravel, repo `ilandbz/transporte`)
- **Guía completa para Agentes IA:** consulta [`GEMINI.md`](./GEMINI.md) antes de realizar cambios o integraciones.

---

## Funcionalidades por Rol

La aplicación determina el flujo de inicio según el campo `role` devuelto por `GET /api/v1/auth/me` (`admin`, `conductor`, `counter`):

### Todos los usuarios autenticados
- **Inicio de sesión y sesión persistente:** autenticación Bearer con almacenamiento cifrado en `flutter_secure_storage` y validación automática en Splash.
- **Biometría y bloqueo de app:** desbloqueo opcional con huella/rostro (`local_auth`) y pantalla de bloqueo automática al regresar de segundo plano.
- **Cambio de contraseña:** actualización autenticada desde el menú superior (`POST /auth/change-password`).
- **Venta de pasajes:**
  - Selección libre de origen y destino por **Lugares** y monto manual.
  - Búsqueda de pasajero/cliente por **DNI (8 dígitos)** o **RUC (11 dígitos)** con autocompletado de nombre y teléfono.
  - Validaciones preventivas **SUNAT** (RUC `20...` obliga `FACTURA`, `BOLETA >= S/ 700.00` exige DNI y nombre, fecha retroactiva hasta 3 días, sin fechas futuras).
  - Soporte para pasaje **ida y vuelta** y **concepto personalizado**.
  - Descarga del comprobante en **PDF** (`GET /tickets/{id}/pdf`) y flujo guiado en **2 pasos para WhatsApp** (abrir chat + compartir PDF).
- **Registro de encomiendas:** origen/destino por Lugares, búsqueda DNI/RUC para remitente y destinatario, bultos, peso opcional, precio y estado de pago (`pagado` / `por_cobrar`).
- **Historial unificado:** pestañas de **Pasajes** (compartir PDF y anular con motivo) y **Encomiendas** (marcar entregado y anular).

### Rol `conductor`
- **Cupo diario de emisión:** visualización de comprobantes restantes y saldo disponible (`GET /tickets/resumen-conductor`), con bloqueo preventivo si se alcanza el límite.
- **Jornada y Tracking GPS:** inicio y cierre de jornada por vehículo, envío automático de ubicación cada 30 s en primer plano y visualización del recorrido en vivo sobre **OpenStreetMap** (`flutter_map`).

### Rol `admin`
- Acceso al **Panel Administrador** (`/home-admin`) con tarjeta de perfil/rol del usuario iniciado y **Dashboard ejecutivo** (`GET /admin/dashboard` con selector de fecha, recaudación y comparativa vs día anterior, alertas SUNAT de CPE pendientes/rechazados, pasajes, encomiendas en tránsito/por cobrar, jornadas activas/flota, desglose por método de pago y comprobantes SUNAT, más actividad reciente).
- **Flota en vivo:** mapa OpenStreetMap con todas las unidades en jornada activa (`GET /admin/jornadas/activas`) y acceso al recorrido completo de cada vehículo.
- **Cupos de conductores:** supervisión en tiempo real de límites diarios de comprobantes y montos por conductor (`GET /admin/conductores/resumen`).
- **Historial global** de pasajes y encomiendas de toda la empresa.
- **Gestión de lugares:** crear nuevos lugares y activar/desactivar puntos operativos (`/admin/lugares`).

---

## Stack Técnico

| Área | Tecnología |
|---|---|
| Framework | Flutter (`3.44.x` stable) / Dart (`>=3.4.0 <4.0.0`), Material 3 |
| HTTP / API | `dio` mediante singleton `ApiClient` (`lib/core/api/api_client.dart`) |
| Seguridad | `flutter_secure_storage` + `local_auth` (`FlutterFragmentActivity` en Android) |
| Mapas y GPS | `geolocator`, `flutter_map`, `latlong2` (tiles OpenStreetMap) |
| Comprobantes / Share | `share_plus`, `url_launcher`, `path_provider` |
| Base local (en preparación) | `drift` + `sqlite3_flutter_libs` |
| Estado / Utilidades | `flutter_riverpod` (`ProviderScope`), `uuid`, `intl`, `connectivity_plus` |
| Android Toolchain | Gradle Kotlin DSL (`build.gradle.kts`), Java 17 / JVM 17 |

---

## Estructura del Proyecto

```text
lib/
├── main.dart                     # Entrada principal, tema, rutas y bloqueo biométrico
├── core/
│   ├── api/                      # ApiClient (Dio + interceptor Bearer + manejo 401)
│   ├── auth/                     # CurrentUser, BiometricService, AppLockScreen
│   ├── db/                       # AppDatabase y tablas Drift (offline-first en progreso)
│   ├── gps/                      # GpsTrackingService (envío GPS cada 30s)
│   └── storage/                  # SecureStorage (token y flag biométrico)
└── features/
    ├── admin/                    # Repositorios de gestión de rutas/tarifas y ubigeo
    ├── auth/                     # Login y cambio de contraseña
    ├── jornadas/                 # JornadaCard y mapa de seguimiento en vivo
    ├── lugares/                  # Catálogo y gestión administrativa de lugares
    ├── packages/                 # Registro y acciones sobre encomiendas
    ├── tickets/                  # Venta de pasajes, consulta DNI/RUC y cupo conductor
    └── trips/                    # Home, HomeAdmin, Historial y repositorios de viajes/catálogo
```

---

## Requisitos y Desarrollo Local

### Prerrequisitos
- **Flutter SDK** (probado con `3.44.5`, Dart `>=3.4.0 <4.0.0`)
- **JDK 17** y **Android SDK** configurado para pruebas en emulador o dispositivo físico (Android 13+ verificado)

### Comandos principales

```powershell
# 1. Instalar dependencias
flutter pub get

# 2. Analizar código estático
flutter analyze

# 3. Ejecutar en dispositivo/emulador conectado
flutter run

# 4. Generar código (Drift / Riverpod / Freezed / JSON) cuando se modifiquen tablas o modelos generados
dart run build_runner build --delete-conflicting-outputs

# 5. Compilar APK de depuración o release
flutter build apk --debug
flutter build apk --release
```

> **Notas técnicas de build:**
> - `android/app/build.gradle.kts` usa actualmente la firma `debug` en `release`; configurar keystore propio antes de publicar en producción.
> - `ApiClient` apunta actualmente a `https://transporte.macrocompany.net.pe/api/v1` (pendiente parametrizar con `--dart-define`).
> - Si Gradle reporta NDK corrupto (`did not have a source.properties file`), eliminar `%LOCALAPPDATA%\Android\Sdk\ndk\<version>` y recompilar.

---

## Guía Rápida para Agentes IA e Integraciones

Este repositorio está documentado para trabajo asistido por agentes en **[`GEMINI.md`](./GEMINI.md)**. Antes de integrar nuevos endpoints o modificar pantallas, los agentes deben revisar `GEMINI.md` y respetar estas reglas esenciales:

1. **No duplicar lógica crítica del backend:** cálculos fiscales, correlativos y validación autoritativa viven en el servidor Laravel (`ilandbz/transporte`).
2. **Un solo cliente HTTP:** todas las llamadas pasan por `ApiClient.instance.dio`.
3. **Nombres en español (`snake_case`):** los payloads y columnas locales replican exactamente los nombres de la API (excepción documentada: `/branches` usa `name`, `address`, `is_active`).
4. **Casteo numérico defensivo:** usar `(v as num?)?.toDouble()` o `num.tryParse(v.toString())`, nunca `as double` directo.
5. **Errores reales del backend:** extraer `data['error']`, `data['errors']` o `data['message']` en `DioException`; tratar `404` en `/consulta/dni` y `/consulta/ruc` como "no encontrado" válido.
6. **Integraciones nativas críticas:**
   - Mantener `MainActivity: FlutterFragmentActivity()` para `local_auth`.
   - Mantener el trigger de bloqueo biométrico únicamente en `AppLifecycleState.paused` → `resumed`.
   - Mantener el flujo de 2 pasos para envío de PDF a números no agendados en WhatsApp.
7. **Skills recomendados para agentes en el entorno:**
   - `android-cli` y `android-device-hub` para compilar, desplegar, inspeccionar layouts (`android layout`) y capturar pantallas (`android screen`) en emuladores o teléfonos Android conectados por ADB.
   - Ver la sección **"Skills y Playbooks de Integración"** en [`GEMINI.md`](./GEMINI.md) para recetas detalladas de SUNAT, cupo de conductor, PDF/WhatsApp, GPS/OSM y evolución de Drift offline.

---

## Roadmap / Próximos Pasos

- [ ] Alinear `TicketsTable` (Drift) al esquema actual de venta simplificada, ejecutar `build_runner` e implementar sincronización offline (`/sync/batch`, `/sync/status`, `/sync/errors`).
- [ ] Parametrizar `baseUrl` por entorno mediante `--dart-define`.
- [ ] Configurar firma `release` de Android y permisos de ubicación/biometría en `ios/Runner/Info.plist`.
- [ ] Evaluar tracking GPS en segundo plano real para jornadas con pantalla bloqueada.
- [ ] Integrar notificaciones push con Firebase (`firebase_core` / `firebase_messaging`).
- [ ] Actualizar `test/widget_test.dart` (actualmente referencia `MyApp()` en lugar de `ShinhuaApp()`) y añadir pruebas de repositorios.
