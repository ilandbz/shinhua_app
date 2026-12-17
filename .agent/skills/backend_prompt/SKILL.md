---
name: backend-prompt
description: Cuando una funcionalidad o corrección en shinhua_app requiera cambios en el backend Laravel (ilandbz/transporte), incluir al final de la respuesta un prompt corto y directo listo para copiar y pegar al agente del backend.
---

# Regla de Prompt Corto para el Backend

Siempre que una solicitud en `shinhua_app` requiera cambios en el servidor (`ilandbz/transporte`, Laravel API `/api/v1`):

1. **No** intentes modificar ni duplicar lógica del servidor en Flutter.
2. **Incluye al final de tu respuesta** una sección titulada `Prompt para el agente del backend` con un bloque de código corto, concreto y accionable (archivos/endpoints involucrados, cambio exacto esperado y formato de respuesta), listo para copiar y pegar.
