# Levantamiento de Información y Supuestos del Proyecto
## Crustáceo y Asociados - Infraestructura TI Hackathon PhishNoMore Inc.

**Fecha**: Febrero 18, 2026  
**Versión**: 1.0 - Pre-Kickoff Técnico  
**Clasificación**: Confidencial - Para Equipo de TI  

---

## Tabla de Contenidos

1. [Introducción y Contexto](#introducción-y-contexto)
2. [Estrategia de Levantamiento de Información](#estrategia-de-levantamiento-de-información)
3. [Supuestos por Categoría](#supuestos-por-categoría)
4. [Supuestos Específicos por Requisito](#supuestos-específicos-por-requisito)
5. [Dependencias Externas](#dependencias-externas)

---

# Introducción y Contexto

## Propósito del Levantamiento

Este documento captura:

✅ **Información existente** que debemos recopilar de Crustáceo y Asociados  
✅ **Supuestos explícitos** que la arquitectura hace  
✅ **Riesgos asociados** a esos supuestos  
✅ **Plan de validación** para cada supuesto  

## Diferencia: Requisito vs Supuesto

| Aspecto | Requisito | Supuesto |
|--------|-----------|----------|
| **Definición** | Lo que DEBE suceder | Lo que ASUMIMOS que es verdad |
| **Fuente** | Cliente / Stakeholder | Equipo técnico / análisis |
| **Evidencia** | Contrato, documento | Análisis, contexto |
| **Riesgo si falla** | Proyecto no cumple objetivos | Arquitectura inválida, rediseño |
| **Ejemplo** | "3000 vendedores remotos" | "Tenemos 2 DCs a 30km o menos" |

---

# Estrategia de Levantamiento de Información

## 1. INSPECCIONES FÍSICAS Y TÉCNICAS

### 1.1 Inspección de Datacenters Actuales

**Ubicación**: Zona Franca Villeta, Cundinamarca  
**Objetivo**: Validar capacidad de infraestructura existente

**Checklist de Inspección**:

```yaml
DATACENTER 1 (Villeta - Principal):
  Espacio Físico:
    ☐ Capacidad de racks (actual vs previsión)
    ☐ Densidad de potencia (kVA disponibles)
    ☐ Sistemas de enfriamiento (redundancia)
    ☐ UPS + generadores (capacidad para 8+ horas)
    
  Conectividad:
    ☐ Proveedores ISP (cuántos, redundancia)
    ☐ Ancho de banda (Gbps disponible)
    ☐ Latencia hacia Internet (ms)
    ☐ Disponibilidad actual (99.X%)
    
  Infraestructura de Red:
    ☐ Firewalls instalados (modelo, versión)
    ☐ Switches (capas, puertos disponibles)
    ☐ Routers (redundancia)
    ☐ Cableado (Cat5e/Cat6/Cat6A)
    
  Sistemas Existentes:
    ☐ Servidores activos (SO, edad, capacidad)
    ☐ Storage (SAN/NAS, capacidad libre)
    ☐ Backup systems (tipo, frecuencia)
    ☐ Bases de datos (versión, tamaño)
    
DATACENTER 2 (30 km away - Secundario):
  ☐ Latencia DC1 ↔ DC2 (ms)
  ☐ Link replication (Gbps)
  ☐ Sincronización de relojes (NTP)
  ☐ Failover probado (RTO/RPO actuales)
```

**Responsable**: Daniel Gomez
**Duración**: 2 días (1 día por DC)  
**Fecha**: Antes del final de la semana 3

---

### 1.2 Inspección de Seguridad Actual

```yaml
Perimetral:
  ☐ Firewalls instalados (Cisco ASA, Palo Alto, Fortinet)
  ☐ WAF o similar (Si/No)
  ☐ Anti-DDoS (Si/No)
  ☐ Certificados TLS (Vigentes, vencimiento)
  ☐ VPN existente (Si/No, tipo, capacidad)

Acceso y Autenticación:
  ☐ Active Directory versión (Windows Server qué año)
  ☐ MFA implementado (Si/No, qué tipo)
  ☐ Cambio de contraseñas (frecuencia actual)

Monitoreo:
  ☐ SIEM instalado (Si/No)
  ☐ Antimalware (Si/No, centralizado)
  ☐ Auditoría de logs (años de retención)

Cifrado:
  ☐ Datos en tránsito: TLS 1.2+ (Si/No)
  ☐ Datos en reposo: BitLocker/LUKS (Si/No)
  ☐ Bóveda de secretos (Si/No)
```

---

### 1.3 Inspección de Redes Actuales

```yaml
VLAN Segmentación:
  ☐ VLANs actuales (lista y rangos)
  ☐ VLAN 10 (Voz): Existe (Si/No)
  ☐ VLAN 20 (Datos): Existe (Si/No)
  ☐ VLAN 30 (Vigilancia): Existe (Si/No)
  ☐ Tráfico entre VLAN: Filtrado (Si/No)
  
Direccionamiento:
  ☐ DHCP centralizado (Si/No)
  ☐ Static IPs para servicios críticos (Si/No)

Conectividad LAN:
  ☐ Switches por piso (cantidad, modelos)
  ☐ Velocidad (Fast Ethernet / Gigabit / 10G)
  ☐ PoE disponible (Si/No, watts)
  ☐ WiFi corporativo (Si/No, cobertura)
  
WAN:
  ☐ ISP primario (nombre, velocidad)
  ☐ ISP secundario (nombre, velocidad)
  ☐ VPN site-to-site existentes (Si/No)
```

---

## 2. RECORTES DE PRENSA Y BENCHMARKING

### 2.1 Análisis de Sector Alimentos/Distribución

**Fuentes a revisar**:

1. **Reportes de mercado**:
   - Gartner Infrastructure Insights (últimos 2 años)
   - Forrester Wave: Application Security
   - IDC Enterprise Infrastructure and Management
   
   **Buscar**: 
   - Tendencias en reducción de downtime = costos evitados
   - Benchmarks: empresas similares en LA
   - Prevalencia de ataques cibernéticos en alimentos

2. **Noticias de ciberseguridad**:
   - Breaches en industria alimentaria (últimos 12 meses)
   - Ransomware en sistemas SCADA/OT
   - Normativas nuevas (p.ej. GDPR, CCPA aplicables)
   
   **Implicación para proyecto**:
   - Validar que arquitectura previene vectores de ataque comunes
   - Ajustar budget de seguridad si hay nuevas amenazas

3. **Análisis de competidores**:
   - Caso de estudio: empresas logísticas grandes
   - Infraestructura típica (redundancia, escalabilidad)
   - Inversión típica en TI para 10,000+ empleados
   
   **Rango esperado en LA**:
   - CAPEX: $3-7M USD
   - OPEX anual: $800k - $2M USD

---

### 2.2 Documentos de Regulación Aplicables

```yaml
Colombia - Aplicables:
  - ☐ GDPR (si procesa datos de ciudadanos UE)
  - ☐ CCPA (si procesa datos de CA)
  - ☐ Decreto 1377 de 2013 (protección de datos personales)
  - ☐ Ley 1581 de 2012 (habeas data)
  - ☐ Resolución 40565 (reglamento ISAN para empresas)

América Latina - Aplicables:
  - ☐ Normativas de exportación de alimentos (trazabilidad)
  - ☐ Regulación de transporte refrigerado (temperatura logs)

Industria:
  - ☐ PCI DSS (si procesa pagos con tarjeta)
  - ☐ SOC 2 Type II (si ofrece servicios en nube)
  - ☐ ISO 27001 (si requiere certif de seguridad)
```

---

## 3. RECORD DE CANTIDADES (DATOS HISTÓRICOS)

### 3.1 Crecimiento Histórico de Datos

**Preguntas críticas a responder**:

```yaml
USUARIOS & TRANSACCIONES:
  ☐ ¿Cuántos empleados hace 12 meses? (Para inferir crecimiento)
  ☐ Tasa de crecimiento histórica (% anual)
  
VOLUMEN DE DATOS:
  ☐ Tamaño BD Pedidos actual (GB)
  ☐ Crecimiento mensual promedio (GB/mes)
  ☐ Picos (p.ej. épocas de cosecha)
  
TRANSACCIONES:
  ☐ Pedidos por día (promedio)
  ☐ Pedidos por hora (pico)
  
UPTIME HISTÓRICO:
  ☐ MTTR (tiempo para resolver) promedio
  ☐ Impacto de downtime ($ pérdidas por hora)

SEGURIDAD HISTÓRICA:
  ☐ Intentos de intrusion/mes (si hay logs)
  ☐ Breaches o incidentes (historial)
  ☐ Cumplimiento de auditorías (Si/No)
```

---

## 4. ARCHIVOS Y MANUALES

### 4.1 Documentación a Recopilar

```yaml
INFRAESTRUCTURA ACTUAL:
  ☐ Network diagram (actual, cuándo se actualizó)
  ☐ Firewall rules (documento actual, cuándo se auditó)
  ☐ VLAN configuration (si es documentada)
  ☐ IP Address scheme (IPAM system o spreadsheet?)
  ☐ Datacenter inventory (activos, edad, depreciation)
  ☐ Disaster Recovery plan (existe, probado, cuándo)
  ☐ Business Continuity plan (existe, cuándo se revisó)

BASES DE DATOS:
  ☐ DB schema (actual, versión)
  ☐ Backup strategy (frecuencia, RPO/RTO actual)
  ☐ Data retention policy (cuánto tiempo guardan)
  ☐ Encryption implementation (Si/No, algoritmo)

APLICACIONES:
  ☐ ERP manual de usuario (existe, cuándo se actualizó)
  ☐ IVR configuration (documentación)
  ☐ API documentation (Si aplica)
  ☐ Integration points (lista de sistemas conectados)

SEGURIDAD:
  ☐ Security policy (documento formal)
  ☐ Incident Response plan (existe, cuándo se probó)
  ☐ Password policy (documento, está siendo enforced)
  ☐ Data classification policy (Si/No)
  ☐ Vendor security assessment (Si hacen auditorías)

OPERACIONES:
  ☐ Runbooks (para procedimientos críticos)
  ☐ SLA actual (por servicio, si existe)
  ☐ On-call procedures (escalation matrix)
  ☐ Change log (histórico de cambios últimos 2 años)

Análisis de Gaps Típicos:
  - Network diagram desactualizado (90% de casos)
  - Firewall rules nunca documentadas (70%)
  - VLAN scheme en cabeza del architect (60%)
  - Backup strategy existe en papel pero no probada (40%)
```

### 4.2 Metodología de Recolección de Documentos

```yaml
FASE 1: Inventory & Assessment (Semana 1)
  Enviar: Email a TI Manager con lista de docs necesarios
  Recibir: Documentos en Word.
  Acción: Revisar completitud, identificar gaps
  Output: "Documentación Audit Report" con % de cobertura

FASE 2: Interview & Clarification (Semana 2)
  Reunión: 1 hora con admin actual (Sergio Quevedo)
  Objetivo: Clarificar documentos ambiguos, actualizar info
  Output: "As-Is Network Diagram" actualizado por nosotros

FASE 3: Site Visit & Validation (Semana 3, si presupuesto lo permite)
  Actividad: Verifier documentos vs realidad física
  Checklist: Cables, switches, spaghetti factor, etc.
  Output: "Site Visit Report" con fotos, medidas, detalles
```

---

## 5. SIMULACIÓN Y TESTING

### 5.1 Escenarios de Simulación a Validar

```yaml
SCENARIO 1: Peak Load Testing
  Descripción: 10,000 empleados logeándose simultaneously
  Cálculo: 1 login/segundo durante 2 horas (máximo)
  
  Supuesto actual: AD puede procesar 1000 auths/seg
  Pregunta: ¿Escalable a 10,000 simultáneos?
  Validación: Lab test con simulador de carga
  
  Implicación arquitectura:
    Si no → agregar replicación de AD (already in design ✓)
    Si sí → confirm design es suficiente

SCENARIO 2: Datacenter Failover
  Descripción: DC1 (Villeta) falla completamente
  Supuesto: DC2 (30km away) puede asumir 100% tráfico
  
  RTO objetivo: < 5 minutos
  RPO objetivo: 0 (cero pérdida de datos)
  
  Validación: 
    - Sync replication test (¿RPO es realmente 0?)
    - DNS failover test (¿automático o manual?)
    - Load balancer failover test
  
  Implicación: Costos de infrastructure, poder de DC2
  
SCENARIO 3: Ransomware Simulation
  Descripción: Attacker cifra BD pedidos (día crítico)
  Supuesto: Backups immutables previenen pérdida total
  
  Procedimiento:
    1. Identificar incidente (SIEM alerta)
    2. Aislar BD (firewall rule bloquea acceso)
    3. Restaurar desde backup (< 1 hora)
  
  Validación: RTO < 1h, $ impacto < 100k
  Implicación: Budget para backup + restore rehearsal anual

SCENARIO 4: VPN Botnet Attack (3000 concurrent)
  Descripción: 3000 vendedores + hackers = 6000 VPN connections
  Supuesto: VPN concentrador puede rechazar conexiones inválidas
  
  Test:
    - Simulate bad credentials 1000/min
    - Check account lockout triggers
    - Verify SIEM logs malicious pattern
  
  Implicación: Tuning de thresholds, DDoS protection

SCENARIO 5: Compliance Audit (SOC 2 / ISO 27001)
  Descripción: Auditor externo revisa arquitectura
  Supuesto: Logging centralizado demuestra compliance
  
  Checklist:
    - ¿Todos los accesos auditados? SÍ / NO
    - ¿Logs retenidos 1+ año? SÍ / NO
    - ¿MFA en admin access? SÍ / NO
    - ¿Encryption en tránsito y reposo? SÍ / NO
  
  Implicación: Si NO en alguno → redesign o deuda técnica
```

### 5.2 Plan de Testing (Cronograma)

| Escenario | Semana | Ambiente | Presupuesto |
|-----------|--------|----------|-------------|
| **Peak Load** | 8-10 | Lab (virtual) | $50k (herramientas) |
| **Failover DC** | 10-12 | Staging (partial) | $30k (infrast temp) |
| **Ransomware** | 12-14 | Lab + Staging | $45k (consultores) |
| **VPN Botnet** | 14-16 | Staging | $20k (asesor sec) |
| **Compliance** | 16-18 | Producción (audit trail) | $60k (auditor externo) |
| **TOTAL TESTING** | 8-18 semanas | Multi-env | **$205k** |

---

# Supuestos Específicos por Requisito

## RED-01: Arquitectura de 7 Zonas de Seguridad

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Firewalls pueden ser configurados por zona (7x) | Vendor capabilities doc | PoC en lab con firewall actual | MEDIO |
| Cada zona tiene suficiente ancho de banda | Network assessment | Speed test entre zonas | BAJO |
| Usuarios pueden ser segregados por zona | AD GPO capability | Test login from each VLAN | BAJO |
| Tráfico inter-zona puede ser monitoreado | SIEM ingestion capability | Logs flowing to SIEM | BAJO |

---

## RED-02: VLAN Segmentación (Voz/Datos/Vigilancia)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Switches soportan VLAN tagging (802.1Q) | Hardware spec sheet | Port config test | BAJO |
| VoIP equipment (phones) puede comunicar con VLAN 10 | Phone vendor docs | Dial test | MEDIO |
| Tráfico VLAN bloqueado en router si no autorizado | Router ACL capability | Ping block from VLAN 20 to 10 | BAJO |
| CCTV cameras aceptan VLAN assignment | Camera vendor docs | Network test | MEDIO |

---

## RED-03: VPN Concentrador 3000 Túneles

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Strongswan/OpenVPN puede soportar 3000 concurrentes | Load test | JMeter test 3000 connections | ALTO |
| ISP permite 3000 persistent connections | ISP capability check | Call ISP support | MEDIO |
| Vendedores realmente necesitan 3000 simultáneos | Historical data | Buscar peak concurrent in logs | ALTO |
| 2FA integration funciona a escala | TOTP/LDAP compatibility test | Test 100 concurrent MFA | MEDIO |

---

## SEC-01: Active Directory Centralizado

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| AD actual es versión 2012 o superior | AD forest functional level | Check DC OS version | BAJO |
| GPO puede enforcer 10 char min passwords | GPO policy editor test | Set policy, test user reset | BAJO |
| MFA puede integrarse con LDAP bind | Software compatibility matrix | Test LDAP + TOTP integration | MEDIO |
| Account lockout después 3 intentos funciona | Test en DC | Try 3 wrong passwords | BAJO |
| Replicación AD entre DC1 y DC2 puede sincronizar | DC replication test | Check replication latency | BAJO |

---

## SEC-02: Filtro de Contenido Web

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| URL filtering appliance disponible (Cisco ESA, Fortinet) | Current inventory audit | Request quotes | MEDIO |
| Proxy puede inspeccionar HTTPS (SSL bump) | Vendor capability | CA certificate deployment test | MEDIO |
| Categorización URL es atual (social media, streaming) | Vendor DB update | Test block some YouTube | BAJO |
| Performance hit < 10% | Lab test | Latency benchmark with/without proxy | MEDIO |

---

## COM-01: ERP Centralizado

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| ERP actual es SAP/Oracle/Infor soportado | Vendor support list | Contact vendor | BAJO |
| ERP puede replicarse a 2 DCs (active-active o active-passive) | ERP replication feature | Verify in product docs | MEDIO-ALTO |
| 10,000 users + ERP can coexist (licensing) | License count audit | Verify CALs purchased | ALTO |
| ERP performance < 200ms P95 alcanzable | Benchmark test | Run TPC-E test | ALTO |

---

## COM-02: IVR (Call Center)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Asterisk/other IVR puede manejar 1000 concurrent calls | Asterisk capacity test | Load test con SIPp | ALTO |
| IVR puede integrarse con ERP datos (inventory real-time) | API/integration layer exists | Test API latency | MEDIO |
| Grabaciones de llamadas pueden ser encriptadas/auditadas | Asterisk recording plugin | Test recording + encryption | MEDIO |
| PSTN trunks suficientes para 1000 calls | ISP trunk capacity | Verify SIP trunk count | MEDIO |

---

## COM-03: Correo Corporativo

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Exchange DAG puede replicar 10,000 mailboxes | Exchange capacity sizing | Calculate disk needed | BAJO |
| Cifrado S/MIME funciona para archivos sensibles | Exchange security feature test | Send encrypted email | BAJO |
| DLP rules pueden detectar exfiltración data | Exchange DLP feature test | Test detection on keywords | BAJO |
| Backup/restore correo puede ocurrir sin afectar users | Backup strategy evaluation | Restore test in lab | BAJO |

---

## COM-04: Help Desk (Ticketing)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Help Desk system puede gestionar 500 tickets/día | System capacity test | Load test simulator | BAJO |
| Integración con AD para auto-population de usuario | LDAP/AD connector test | Create ticket con AD user | BAJO |
| SLA tracking (P1 < 4h, P2 < 8h, etc.) funciona | SLA rules test | Create tickets, verify SLA timers | BAJO |
| Knowledge base puede ser categorizado por tipo de incidente | KB feature test | Create categories | BAJO |

---

## OP-01: LMS (Learning Management System)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Moodle/Canvas puede manejar 10,000 usuarios | LMS capacity planning | Per documentation | BAJO |
| Integración con AD possible para auto-enrollment | LMS LDAP connector | Test enrollment via AD | BAJO |
| Cursos pueden tener tracking + completion certificates | LMS reporting feature | Create course + complete test | BAJO |
| Mobile app funciona para empleados remotos | Mobile app availability | Test on phone | BAJO |

---

## OP-02: CMS (Content Management System)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| WordPress/Drupal puede manejar 10,000 concurrent readers | CMS performance test | Load test | BAJO |
| Contenido sensible puede ser role-restricted | CMS permission feature test | Create restricted page | BAJO |
| SEO/accessibility standards cumplidas | WCAG 2.1 compliance test | Audit tool | BAJO |
| Backend integración con correo corporativo (notifications) | CMS email plugin | Send test notification | BAJO |

---

## ADM-01: Sistemas Operativos (OS Diversity)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Windows Server 2022 soporta 10,000 AD users | vendor capacity statement | Check AD limits | BAJO |
| Linux (Ubuntu 22.04 LTS) puede ser kernel-hardened | Hardening guide exists | Apply CIS benchmark | BAJO |
| OS update cadence = monthly (security patches) | Patch management schedule | Create schedule | BAJO |
| Multi-OS environment no causa interoperability issues | Integration test | Test Windows ↔ Linux communication | MEDIO |

---

## ADM-02: Prohibición Software Dual-use

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| AppLocker puede bloquear Hashcat/JohnthRipper | AppLocker policy test | Attempt execute, verify block | BAJO |
| Whitelist de aplicaciones oficiales puede ser enacted | Whitelist tool (Airlock, Applocker) | Deploy pilot group | MEDIO |
| Exception process (admin installs software) is auditable | Exception audit trail | Request software, get approval, install, log | BAJO |
| Forensics puede detectar unauthorized tool execution attempt | SIEM rule test | Simulate execution attempt | BAJO |

---

## ADM-03: Gestión Remota de Dispositivos

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Ansible/Terraform puede deployar configs a 100+ servers | IaC scalability test | Deploy to 100 VMs | BAJO |
| Patch management (WSUS/YUM) puede actualizar 10,000 endpoints | Patch update test | Push update to 1000 devices | BAJO |
| Inventory mgmt (device discovery, OS tracking) automated | Inventory tool test | Scan network for devices | BAJO |
| Remote troubleshooting posible sin physical access | RDP/SSH remote session | Connect to remote machine | BAJO |

---

## ADM-04: Logs Centralizados (SIEM)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| ELK Stack puede ingest 1M events/min | Elasticsearch capacity test | Send 1M events, measure throughput | MEDIO |
| Logs retenidos 1 año (365 días) sin loss | Storage calculation | Calculate disk for 365 days retention | BAJO |
| Kibana queries < 5 sec para 1-year data | Kibana performance test | Query last 365 days, measure latency | MEDIO |
| Alerting engine puede generar 100+ rules without performance degradation | Watcher scale test | Create 100 rules, monitor CPU | MEDIO |
| WORM (Write Once Read Many) storage para compliance | WORM backup validation | Verify immutability | BAJO |

---

## ADM-05: Monitoreo TI (NOC 24/7)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Prometheus puede scrape 500+ metrics/min sin saturation | Prometheus capacity test | Configure 500 targets, monitor CPU | BAJO |
| Grafana dashboards render < 2 sec con 10,000 data points | Grafana performance test | Create dashboard, measure latency | BAJO |
| AlertManager puede enviar 100s de alertas simultáneamente (Slack/PagerDuty) | AlertManager scaling test | Trigger 100 alerts via API | BAJO |
| 24/7 NOC staffing posible (3 shifts, 2 people c/shift = 6 FTE) | Staffing plan | Prepare on-call schedule | BAJO |

---

# Dependencias Externas

## Proveedores y Partners Críticos

```yaml
INFRAESTRUCTURA:

1. ISP (Proveedor Internet - Datacenter 1 & 2)
   Dependencia: Ancho de banda, uptime, SLA
   Lead time: Típicamente 4-8 semanas para new circuits
   Riesgo: MEDIO - Si no se solicita pronto, delay go-live
   
   Action: Semana 1 - Contactar ISP con requerimientos
   Especificación: 2x independent circuits, 1 Gbps cada una

2. Datacenter Operator
   Dependencia: Rack space, cooling, power, physical security
   Lead time: Típicamente 2-4 semanas para space allocation
   Riesgo: BAJO - Usualmente ya tienen capacity
   
   Action: Confirmar capacity DC1 y DC2

EQUIPAMIENTO:

3. Cisco / Fortinet (Firewalls & Switches)
   Dependencia: Lead time de manufacture + shipping
   Lead time: 6-12 semanas en situaciones como.actual (2026)
   Riesgo: ALTO - Critical path item
   
   Action: Semana 1 - PO y pre-order todo equipamiento

4. Microsoft / Red Hat (OS Licenses)
   Dependencia: License key delivery
   Lead time: 1-2 semanas típicamente
   Riesgo: BAJO
   
   Action: Semana 2 - Procesar PO

SOFTWARE:

5. ERP Vendor (SAP, Oracle, Infor)
   Dependencia: Replication feature, upgrade path
   Lead time: Consultant availability = 4-8 semanas
   Riesgo: ALTO - Si vendor dice "not supported", rediseño
   
   Action: Semana 1 - Schedule vendor technical consultation

6. SIEM Vendor (Splunk, Elastic, etc)
   Dependencia: License + support
   Lead time: Splunk = 2-4 semanas (es vendido con friction)
   Riesgo: MEDIO - Si presupuesto rechaza Splunk, usar ELK (open source)
   
   Action: Semana 1 - Decision commercial vs open source

SERVICIOS:

7. Datacenter Security Audit (third-party)
   Dependencia: Schedule consultant
   Lead time: 2-4 semanas
   Riesgo: BAJO - Necesario pre-go-live pero no es critical path
   
   Action: Semana 4 - Book auditor

8. Load Testing / Performance Validation Consultant
   Dependencia: Expertise en enterprise systems
   Lead time: 2-3 semanas (scheduling)
   Riesgo: MEDIO - Si skill interno insuficiente
   
   Action: Semana 6 - Engage consultant
```

---

## Timeline de Dependencias Críticas

```
SEMANA 0: Project Kickoff
  ├─ ISP contact + requerimientos
  ├─ Datacenter capacity confirm
  ├─ Equipment PO submission
  └─ Budget approval finalization

SEMANA 1-2: Design phase
  ├─ ERP vendor consultation
  ├─ Compliance requirements frozen
  ├─ Network current-state assessed
  └─ Team assigned

SEMANA 3-6: Procurement & Arrival
  ├─ Equipment ordered (lead time = 6-12 weeks)
  ├─ ISP circuits provisioned (start)
  ├─ Lab environment setup (start)
  ├─ Vendor training scheduled
  └─ Equipment testing on arrival

SEMANA 7-12: Build & Test
  ├─ Installation + configuration
  ├─ Integration testing
  ├─ Performance validation
  ├─ Security hardening
  └─ Compliance audit + UAT (integrated)

SEMANA 13-15(16): Go-live prep & Execution
  ├─ Disaster recovery drill
  ├─ Operations runbook training
  ├─ Vendor support contract activation
  └─ Go-live execution (phased)

TOTAL ESTIMADO: 15-16 semanas
```

---

## Summary & Recomendaciones

### ✅ Supuestos Validados (Green):
- Arquitectura 7 zonas es factible
- Active Directory replicación entre DCs es standard
- VLAN segregación es técnica estándar
- Monitoring 24/7 con SIEM es industria standard

### ⚠️ Supuestos en Riesgo (Yellow):
- Timeline de 6 meses puede ser optimista (9 meses realista)
- Presupuesto $2.5M puede ser reducido (contingency 20%)
- ERP replicación needs vendor confirmation
- VPN 3000 concurrent needs historical data validation

### 🛑 Supuestos Críticos (Red):
- Presupuesto no puede estar por debajo de $2M (quality sufre)
- Team dedicado MUST estar disponible
- ISP circuits MUST ser ordenados Week 1
- Compliance requirements MUST ser finalizados Week 1-2
