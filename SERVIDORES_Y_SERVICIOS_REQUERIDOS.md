# Inventario de Servidores y Servicios Requeridos
## Cobertura del punto:
> Incluir todos los servidores y servicios necesarios para cumplir con todos los requisitos.

---

## 1) Alcance y criterio
Este inventario incluye:
- Servicios explícitos en los requerimientos (`REQ-RED`, `REQ-SEC`, `REQ-COM`, `REQ-OP`, `REQ-ADM`).
- Servicios base necesarios para operación real (DNS, NTP, backup, monitoreo, logging, gestión de identidad, seguridad perimetral).
- Componentes mínimos para un MVP escalable y auditable (sin usar SaaS, solo IaaS/PaaS u on-prem).

---

## 2) Matriz de servidores/servicios por requisito

| ID | Servicio / Servidor | Tipo | Función principal | Requisito(s) cubierto(s) | Criticidad |
|---|---|---|---|---|---|
| SRV-RED-001 | Firewall Perimetral NGFW (HA) | Virtual/Físico | Segmentación, reglas inter-zona, VPN policies | REQ-RED-01, REQ-RED-03, REQ-SEC-02 | Alta |
| SRV-RED-002 | WAF / Reverse Proxy | Virtual | Protección de aplicaciones web expuestas | REQ-RED-01, REQ-SEC-02 | Alta |
| SRV-RED-003 | Concentrador VPN (HA, 3000 túneles) | Virtual/Físico | Acceso remoto seguro con 2FA | REQ-RED-03 | Alta |
| SRV-RED-004 | Core L3 / Router Inter-VLAN | Físico/Virtual | Enrutamiento VLAN voz/datos/vigilancia | REQ-RED-02 | Alta |
| SRV-SEC-001 | Active Directory DC1 | Virtual | Autenticación centralizada, GPO | REQ-SEC-01, REQ-ADM-01 | Alta |
| SRV-SEC-002 | Active Directory DC2 | Virtual | Redundancia AD y continuidad | REQ-SEC-01, REQ-ADM-01 | Alta |
| SRV-SEC-003 | Servidor MFA/2FA | Virtual | Segundo factor para VPN y accesos admin | REQ-RED-03, REQ-SEC-01 | Alta |
| SRV-SEC-004 | PKI Interna / Autoridad Certificadora interna | Virtual | Emisión/gestión de certificados internos | REQ-SEC-01, REQ-SEC-02 | Media |
| SRV-SEC-005 | Vault de secretos | Virtual | Gestión de credenciales y secretos de servicios | REQ-SEC-01 | Media |
| SRV-COM-001 | ERP App Node A | Virtual | Lógica de negocio ERP | REQ-COM-01 | Alta |
| SRV-COM-002 | ERP App Node B | Virtual | Alta disponibilidad ERP | REQ-COM-01 | Alta |
| SRV-COM-003 | ERP DB Primaria | Virtual | Base de datos transaccional ERP | REQ-COM-01 | Alta |
| SRV-COM-004 | ERP DB Réplica | Virtual | Continuidad y recuperación | REQ-COM-01 | Alta |
| SRV-COM-005 | IVR / PBX App | Virtual | Consulta de pedidos por NIT + número de pedido | REQ-COM-02 | Alta |
| SRV-COM-006 | API Pedidos para IVR | Virtual | Exposición segura de consulta de estado | REQ-COM-02 | Alta |
| SRV-COM-007 | Mail MTA (Postfix/Exim) | Virtual | Envío/recepción según política corporativa | REQ-COM-03 | Alta |
| SRV-COM-008 | Mail IMAP (Dovecot) | Virtual | Almacenamiento de buzones | REQ-COM-03 | Alta |
| SRV-COM-009 | Webmail (Roundcube/RainLoop) | Virtual | Acceso ligero desde thin clients | REQ-COM-03 | Alta |
| SRV-COM-010 | Mail Security (antispam/antimalware) | Virtual | Control de flujo y protección de correo | REQ-COM-03 | Media |
| SRV-COM-011 | Help Desk ITSM App | Virtual | Mesa de ayuda L1/L2 | REQ-COM-04 | Alta |
| SRV-COM-012 | Help Desk DB | Virtual | Persistencia de tickets/SLAs/base de conocimiento | REQ-COM-04 | Alta |
| SRV-OP-001 | LMS App (instancia dedicada) | IaaS/PaaS | Capacitación (hasta 500 concurrentes) | REQ-OP-01 | Media |
| SRV-OP-002 | LMS DB gestionada | PaaS/DBaaS | Persistencia LMS y analítica básica | REQ-OP-01 | Media |
| SRV-OP-003 | CMS App (intranet) | IaaS/PaaS | Publicación de contenido interno | REQ-OP-02 | Media |
| SRV-OP-004 | CMS DB gestionada | PaaS/DBaaS | Persistencia de contenidos | REQ-OP-02 | Media |
| SRV-ADM-001 | SIEM (Ingesta + Indexación + Visualización) | Virtual | Logs centralizados y correlación | REQ-ADM-04 | Alta |
| SRV-ADM-002 | NOC / Monitoreo (Prometheus/Zabbix + dashboards) | Virtual | Monitoreo de CPU, RAM, disco, red | REQ-ADM-05 | Alta |
| SRV-ADM-003 | Bastion / Jump Server | Virtual | Gestión remota segura (SSH/RDP) | REQ-ADM-03 | Alta |
| SRV-ADM-004 | WSUS / Repositorio de parches Linux | Virtual | Gestión de parches por SO autorizado | REQ-ADM-01, REQ-ADM-03 | Media |
| SRV-ADM-005 | Repositorio software autorizado (SMB/FTP) | Virtual | Instalación controlada por soporte técnico | REQ-SEC-01 | Alta |
| SRV-ADM-006 | Backup inmutable + servidor de respaldos | Virtual/Appliance | Backups de servicios críticos y DR | REQ-ADM-04, continuidad operativa | Alta |
| SRV-BASE-001 | DNS interno integrado con AD | Virtual | Resolución de nombres interna | REQ-SEC-01, operación base | Alta |
| SRV-BASE-002 | DHCP corporativo | Virtual | Asignación dinámica por VLAN | REQ-RED-02, operación base | Media |
| SRV-BASE-003 | NTP interno | Virtual | Sincronización horaria para autenticación/logs | REQ-ADM-04, operación base | Media |
| SRV-BASE-004 | PKG/Artifacts internos | Virtual | Dependencias y despliegues controlados | Operación base | Baja |

---

## 3) Servicios mínimos obligatorios por categoría

### Red y seguridad
- NGFW + WAF + VPN concentrador + segmentación VLAN + ACL inter-zona.
- AD centralizado + GPO + MFA + repositorio software autorizado.

### Comunicaciones y negocio
- ERP (app + DB + réplica), IVR con API de pedidos.
- Correo open source en HA con acceso exclusivo por webmail.
- Mesa de ayuda en nube privada.

### Operación y administración
- SIEM centralizado con retención y auditoría.
- Plataforma de monitoreo NOC para todos los servidores.
- Bastion para administración SSH/RDP.
- Backup inmutable y plan de recuperación.

---

## 4) Validación de cobertura (check rápido)

| Requisito | ¿Cubierto con servicios explícitos? |
|---|---|
| REQ-RED-01 | Sí |
| REQ-RED-02 | Sí |
| REQ-RED-03 | Sí |
| REQ-SEC-01 | Sí |
| REQ-SEC-02 | Sí |
| REQ-COM-01 | Sí |
| REQ-COM-02 | Sí |
| REQ-COM-03 | Sí |
| REQ-COM-04 | Sí |
| REQ-OP-01 | Sí |
| REQ-OP-02 | Sí |
| REQ-ADM-01 | Sí |
| REQ-ADM-02 | Sí (mediante GPO/AppLocker + controles de red/seguridad) |
| REQ-ADM-03 | Sí |
| REQ-ADM-04 | Sí |
| REQ-ADM-05 | Sí |

---

## 5) Nota de uso en el documento final
Este inventario puede usarse como base para la **Matriz de aprovisionamiento** (Sprint 0), agregando en Sprint 1: cores, RAM, disco y sistema operativo por cada servidor.
