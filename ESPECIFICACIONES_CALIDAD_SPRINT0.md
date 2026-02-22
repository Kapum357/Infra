# Especificación de Atributos de Calidad - Sprint 0
## Proyecto: Crustáceo y Asociados (Infraestructura TI)

---


## 1) Objetivo
Definir atributos de calidad medibles para validar que la arquitectura propuesta cumple los criterios mínimos de operación, seguridad, desempeño, continuidad y gestión para el MVP.

---

## 2) Alcance
Aplica a los servicios críticos y de soporte:
- ERP
- IVR
- Correo corporativo (open source + webmail)
- Help Desk
- AD/MFA/VPN
- SIEM/NOC/Backups
- LMS y CMS en nube pública

---


## 3) Matriz de especificaciones de calidad (Sprint 0)

| Atributo | Métrica / KPI | Meta objetivo (Sprint 0) | Método de medición | Evidencia esperada | Responsable | Frecuencia |
|---|---|---|---|---|---|---|
| Disponibilidad | Uptime mensual de servicios críticos (ERP, AD, VPN, correo, SIEM) | >= 99.5% en MVP | Monitoreo NOC (sondas + health checks) | Dashboard de disponibilidad y reporte mensual | NOC + Infraestructura | Diario / mensual |
| Rendimiento | Latencia ERP P95 | < 250 ms en horario pico | APM / pruebas de carga controladas | Reporte de performance con percentiles | Arquitectura + App/DB | Semanal |
| Rendimiento | Tiempo de respuesta IVR consulta pedido | < 3 s promedio | Prueba funcional IVR + trazas API | Evidencia de pruebas de llamada + logs | Comunicaciones + App | Semanal |
| Capacidad | Concurrencia VPN para vendedores | Soportar 3000 túneles concurrentes (con degradación controlada <=10%) | Prueba de carga VPN (staging) | Reporte de prueba + uso CPU/RAM del concentrador | Redes + Seguridad | Por hito |
| Seguridad | Cobertura MFA en accesos remotos y administrativos | 100% MFA en VPN y accesos privilegiados | Auditoría de políticas AD/VPN/Bastion | Export de políticas + logs de autenticación | Seguridad TI | Semanal |
| Seguridad | Bloqueo navegación no permitida (RRSS/streaming/adultos) | >= 95% efectividad en categorías objetivo | Prueba de listas de bloqueo + inspección web | Evidencias de pruebas y eventos en SIEM | Seguridad TI + Redes | Quincenal |
| Seguridad | Tasa de eventos críticos detectados automáticamente | >= 90% de casos de prueba definidos | Simulación de incidentes + reglas SIEM | Matriz caso-prueba vs alerta SIEM | SOC / Seguridad | Quincenal |
| Continuidad | RTO de servicios críticos en failover DC1->DC2 | <= 60 min (MVP) | Simulacro de contingencia planificado | Acta de simulacro con cronometría | Infraestructura + Operaciones | Por hito |
| Continuidad | RPO de ERP/BD crítica | <= 15 min en MVP | Validación de réplica/backup y restauración | Registro de prueba de restauración | DBA + Infraestructura | Por hito |
| Recuperabilidad | Éxito de restauración de backups | >= 95% de restauraciones de prueba exitosas | Ejecución de runbook de recuperación | Actas de restore y tiempos | Backup Admin + Operaciones | Mensual |
| Observabilidad | Cobertura de logs en SIEM de componentes críticos | 100% de componentes críticos enviando logs | Checklist técnico + verificación de ingesta | Inventario de fuentes + panel SIEM | Seguridad + Operaciones | Semanal |
| Observabilidad | Cobertura de métricas de infraestructura | 100% servidores monitoreados (CPU/RAM/DISCO/Red) | Agentes + dashboard NOC | Reporte de cobertura NOC | NOC | Semanal |
| Mantenibilidad | Cumplimiento de parcheo crítico | >= 95% parches críticos aplicados <= 30 días | WSUS/repositorio Linux + reporte patching | Reporte de cumplimiento por servidor | Infraestructura + Soporte | Mensual |
| Operabilidad | MTTR de incidentes P1/P2 | P1 <= 4 h, P2 <= 8 h | Help Desk + NOC + postmortem | Reporte ITSM de SLA/MTTR | Mesa de ayuda + NOC | Mensual |
| Escalabilidad | Escalamiento de LMS/CMS en nube pública | Escalamiento funcional sin caída en prueba de pico | Test de autoscaling + monitoreo cloud | Reporte de autoescalado y estabilidad | Cloud Team + NOC | Por hito |
| Cumplimiento | Trazabilidad de accesos administrativos | 100% de sesiones administrativas auditadas | Logs bastion/AD/SIEM | Evidencia de auditoría por usuario/fecha | Seguridad + Auditoría TI | Semanal |

---

## 3.1 Definiciones operativas de métricas
- **Uptime mensual:** porcentaje de tiempo disponible por servicio en ventana calendario mensual.
- **P95 de latencia:** percentil 95 de tiempos de respuesta en transacciones críticas.
- **RTO:** tiempo máximo para restaurar operación tras contingencia.
- **RPO:** máxima pérdida de datos aceptable medida en tiempo.
- **MTTR:** tiempo promedio de resolución de incidentes desde apertura hasta cierre.

---

## 4) Criterios de aceptación del Sprint 0
Para considerar aprobado este capítulo de calidad en Sprint 0:
1. Cada atributo debe tener al menos una métrica cuantificable y una meta explícita.
2. Debe existir método de medición definido y herramienta asignada.
3. Debe estar identificado responsable operativo.
4. Debe existir formato de evidencia verificable (dashboard, reporte, acta o log).
5. Los umbrales deben poder validarse en ambiente MVP o staging.

---

## 5) Supuestos y restricciones
- La arquitectura usa dos datacenters locales y nube pública para LMS/CMS.
- No se usarán soluciones SaaS para cargas internas críticas.
- Algunos objetivos (ej. 99.95% anual o RPO 0) se refinan en Sprint 1/2 según pruebas reales de capacidad y presupuesto.
