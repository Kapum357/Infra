# Levantamiento de Información y Supuestos del Proyecto
**Crustáceo y Asociados - Infraestructura TI Hackathon PhishNoMore Inc.**

**Fecha**: Febrero 18, 2026  
**Versión**: 1.0 - Pre-Kickoff Técnico  
**Clasificación**: Confidencial - Para Equipo de TI  

---

## Introducción y Contexto

### Propósito del Levantamiento

Este documento captura:

✅ **Información existente** que debemos recopilar de Crustáceo y Asociados  
✅ **Supuestos explícitos** que la arquitectura hace  
✅ **Riesgos asociados** a esos supuestos  
✅ **Plan de validación** para cada supuesto  

### Diferencia: Requisito vs Supuesto

| Aspecto | Requisito | Supuesto |
|--------|-----------|----------|
| **Definición** | Lo que DEBE suceder | Lo que ASUMIMOS que es verdad |
| **Fuente** | Cliente / Stakeholder | Equipo técnico / análisis |
| **Evidencia** | Contrato, documento | Análisis, contexto |
| **Riesgo si falla** | Proyecto no cumple objetivos | Arquitectura inválida, rediseño |
| **Ejemplo** | "3000 vendedores remotos" | "Tenemos 2 DCs a 30km o menos" |

---

## Supuestos Específicos por Requisito

### RED-01: Arquitectura de 7 Zonas de Seguridad

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Firewalls pueden ser configurados por zona (7x) | Vendor capabilities doc | PoC en lab con firewall actual | MEDIO |
| Cada zona tiene suficiente ancho de banda | Network assessment | Speed test entre zonas | BAJO |
| Usuarios pueden ser segregados por zona | AD GPO capability | Test login from each VLAN | BAJO |
| Tráfico inter-zona puede ser monitoreado | SIEM ingestion capability | Logs flowing to SIEM | BAJO |

---

### RED-02: VLAN Segmentación (Voz/Datos/Vigilancia)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Switches soportan VLAN tagging (802.1Q) | Hardware spec sheet | Port config test | BAJO |
| VoIP equipment (phones) puede comunicar con VLAN 10 | Phone vendor docs | Dial test | MEDIO |
| Tráfico VLAN bloqueado en router si no autorizado | Router ACL capability | Ping block from VLAN 20 to 10 | BAJO |
| CCTV cameras aceptan VLAN assignment | Camera vendor docs | Network test | MEDIO |

---

### RED-03: VPN Concentrador 3000 Túneles

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Strongswan/OpenVPN puede soportar 3000 concurrentes | Load test | JMeter test 3000 connections | ALTO |
| ISP permite 3000 persistent connections | ISP capability check | Call ISP support | MEDIO |
| Vendedores realmente necesitan 3000 simultáneos | Historical data | Buscar peak concurrent in logs | ALTO |
| 2FA integration funciona a escala | TOTP/LDAP compatibility test | Test 100 concurrent MFA | MEDIO |

---

### SEC-01: Active Directory Centralizado

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| AD actual es versión 2012 o superior | AD forest functional level | Check DC OS version | BAJO |
| GPO puede enforcer 10 char min passwords | GPO policy editor test | Set policy, test user reset | BAJO |
| MFA puede integrarse con LDAP bind | Software compatibility matrix | Test LDAP + TOTP integration | MEDIO |
| Account lockout después 3 intentos funciona | Test en DC | Try 3 wrong passwords | BAJO |
| Replicación AD entre DC1 y DC2 puede sincronizar | DC replication test | Check replication latency | BAJO |

---

### SEC-02: Filtro de Contenido Web

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| URL filtering appliance disponible (Cisco ESA, Fortinet) | Current inventory audit | Request quotes | MEDIO |
| Proxy puede inspeccionar HTTPS (SSL bump) | Vendor capability | CA certificate deployment test | MEDIO |
| Categorización URL es atual (social media, streaming) | Vendor DB update | Test block some YouTube | BAJO |
| Performance hit < 10% | Lab test | Latency benchmark with/without proxy | MEDIO |

---

### COM-01: ERP Centralizado

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| ERP actual es SAP/Oracle/Infor soportado | Vendor support list | Contact vendor | BAJO |
| ERP puede replicarse a 2 DCs (active-active o active-passive) | ERP replication feature | Verify in product docs | MEDIO-ALTO |
| 10,000 users + ERP can coexist (licensing) | License count audit | Verify CALs purchased | ALTO |
| ERP performance < 200ms P95 alcanzable | Benchmark test | Run TPC-E test | ALTO |

---

### COM-02: IVR (Call Center)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Asterisk/other IVR puede manejar 1000 concurrent calls | Asterisk capacity test | Load test con SIPp | ALTO |
| IVR puede integrarse con ERP datos (inventory real-time) | API/integration layer exists | Test API latency | MEDIO |
| Grabaciones de llamadas pueden ser encriptadas/auditadas | Asterisk recording plugin | Test recording + encryption | MEDIO |
| PSTN trunks suficientes para 1000 calls | ISP trunk capacity | Verify SIP trunk count | MEDIO |

---

### COM-03: Correo Corporativo

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Exchange DAG puede replicar 10,000 mailboxes | Exchange capacity sizing | Calculate disk needed | BAJO |
| Cifrado S/MIME funciona para archivos sensibles | Exchange security feature test | Send encrypted email | BAJO |
| DLP rules pueden detectar exfiltración data | Exchange DLP feature test | Test detection on keywords | BAJO |
| Backup/restore correo puede ocurrir sin afectar users | Backup strategy evaluation | Restore test in lab | BAJO |

---

### COM-04: Help Desk (Ticketing)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Help Desk system puede gestionar 500 tickets/día | System capacity test | Load test simulator | BAJO |
| Integración con AD para auto-population de usuario | LDAP/AD connector test | Create ticket con AD user | BAJO |
| SLA tracking (P1 < 4h, P2 < 8h, etc.) funciona | SLA rules test | Create tickets, verify SLA timers | BAJO |
| Knowledge base puede ser categorizado por tipo de incidente | KB feature test | Create categories | BAJO |

---

### OP-01: LMS (Learning Management System)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Moodle/Canvas puede manejar 10,000 usuarios | LMS capacity planning | Per documentation | BAJO |
| Integración con AD possible para auto-enrollment | LMS LDAP connector | Test enrollment via AD | BAJO |
| Cursos pueden tener tracking + completion certificates | LMS reporting feature | Create course + complete test | BAJO |
| Mobile app funciona para empleados remotos | Mobile app availability | Test on phone | BAJO |

---

### OP-02: CMS (Content Management System)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| WordPress/Drupal puede manejar 10,000 concurrent readers | CMS performance test | Load test | BAJO |
| Contenido sensible puede ser role-restricted | CMS permission feature test | Create restricted page | BAJO |
| SEO/accessibility standards cumplidas | WCAG 2.1 compliance test | Audit tool | BAJO |
| Backend integración con correo corporativo (notifications) | CMS email plugin | Send test notification | BAJO |

---

### ADM-01: Sistemas Operativos (OS Diversity)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Windows Server 2022 soporta 10,000 AD users | vendor capacity statement | Check AD limits | BAJO |
| Linux (Ubuntu 22.04 LTS) puede ser kernel-hardened | Hardening guide exists | Apply CIS benchmark | BAJO |
| OS update cadence = monthly (security patches) | Patch management schedule | Create schedule | BAJO |
| Multi-OS environment no causa interoperability issues | Integration test | Test Windows ↔ Linux communication | MEDIO |

---

### ADM-02: Prohibición Software Dual-use

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| AppLocker puede bloquear Hashcat/JohnthRipper | AppLocker policy test | Attempt execute, verify block | BAJO |
| Whitelist de aplicaciones oficiales puede ser enacted | Whitelist tool (Airlock, Applocker) | Deploy pilot group | MEDIO |
| Exception process (admin installs software) is auditable | Exception audit trail | Request software, get approval, install, log | BAJO |
| Forensics puede detectar unauthorized tool execution attempt | SIEM rule test | Simulate execution attempt | BAJO |

---

### ADM-03: Gestión Remota de Dispositivos

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Ansible/Terraform puede deployar configs a 100+ servers | IaC scalability test | Deploy to 100 VMs | BAJO |
| Patch management (WSUS/YUM) puede actualizar 10,000 endpoints | Patch update test | Push update to 1000 devices | BAJO |
| Inventory mgmt (device discovery, OS tracking) automated | Inventory tool test | Scan network for devices | BAJO |
| Remote troubleshooting posible sin physical access | RDP/SSH remote session | Connect to remote machine | BAJO |

---

### ADM-04: Logs Centralizados (SIEM)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| ELK Stack puede ingest 1M events/min | Elasticsearch capacity test | Send 1M events, measure throughput | MEDIO |
| Logs retenidos 1 año (365 días) sin loss | Storage calculation | Calculate disk for 365 days retention | BAJO |
| Kibana queries < 5 sec para 1-year data | Kibana performance test | Query last 365 days, measure latency | MEDIO |
| Alerting engine puede generar 100+ rules without performance degradation | Watcher scale test | Create 100 rules, monitor CPU | MEDIO |
| WORM (Write Once Read Many) storage para compliance | WORM backup validation | Verify immutability | BAJO |

---

### ADM-05: Monitoreo TI (NOC 24/7)

| Supuesto | Evidencia Requerida | Validación | Riesgo |
|----------|-------------------|-----------|--------|
| Prometheus puede scrape 500+ metrics/min sin saturation | Prometheus capacity test | Configure 500 targets, monitor CPU | BAJO |
| Grafana dashboards render < 2 sec con 10,000 data points | Grafana performance test | Create dashboard, measure latency | BAJO |
| AlertManager puede enviar 100s de alertas simultáneamente (Slack/PagerDuty) | AlertManager scaling test | Trigger 100 alerts via API | BAJO |
| 24/7 NOC staffing posible (3 shifts, 2 people c/shift = 6 FTE) | Staffing plan | Prepare on-call schedule | BAJO |

---

## Dependencias Externas

### Proveedores y Partners Críticos

```yaml
INFRAESTRUCTURA:

1. ISP (Proveedor Internet - Datacenter 1 & 2)
   Dependencia: Ancho de banda, uptime, SLA
   Lead time: Típicamente 4-8 semanas para new circuits
   Riesgo: MEDIO - Si no se solicita pronto, delay go-live
   
2. Datacenter Operator
   Dependencia: Rack space, cooling, power, physical security
   Lead time: Típicamente 2-4 semanas para space allocation
   Riesgo: BAJO - Usualmente ya tienen capacity
   
EQUIPAMIENTO:

3. Cisco / Fortinet (Firewalls & Switches)
   Dependencia: Lead time de manufacture + shipping
   Lead time: 6-12 semanas en situaciones como.actual (2026)
   Riesgo: ALTO - Critical path item
   
4. Microsoft / Red Hat (OS Licenses)
   Dependencia: License key delivery
   Lead time: 1-2 semanas típicamente
   Riesgo: BAJO
   
SOFTWARE:

5. ERP Vendor (SAP, Oracle, Infor)
   Dependencia: Replication feature, upgrade path
   Lead time: Consultant availability = 4-8 semanas
   Riesgo: ALTO - Si vendor dice "not supported", rediseño
   
6. SIEM Vendor (Splunk, Elastic, etc)
   Dependencia: License + support
   Lead time: Splunk = 2-4 semanas (es vendido con friction)
   Riesgo: MEDIO - Si presupuesto rechaza Splunk, usar ELK (open source)
   
SERVICIOS:

7. Datacenter Security Audit (third-party)
   Dependencia: Schedule consultant
   Lead time: 2-4 semanas
   Riesgo: BAJO - Necesario pre-go-live pero no es critical path
   
8. Load Testing / Performance Validation Consultant
   Dependencia: Expertise en enterprise systems
   Lead time: 2-3 semanas (scheduling)
   Riesgo: MEDIO - Si skill interno insuficiente
   ```

---

### Timeline de Dependencias Críticas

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
