# Distribución de Servicios Locales (2 Datacenters) y Nube Pública
## Cobertura del punto:
> Incluir los servicios locales en los dos datacenters y los de nube pública (si los hay).

---

## 1) Principio de despliegue
- **DC1 (Primario):** operación principal.
- **DC2 (Secundario):** continuidad, réplica, failover y recuperación.
- **Nube pública (dedicada):** LMS y CMS, cumpliendo restricción de no usar SaaS.

Modelo recomendado:
- Servicios críticos en esquema **Activo/Activo** o **Activo/Pasivo** según naturaleza.
- Integraciones entre nube privada y pública por enlaces seguros (VPN site-to-site / túnel cifrado).

---

## 2) Matriz de ubicación por servicio

| Servicio | DC1 | DC2 | Nube pública | Modo HA/DR | Observaciones |
|---|---|---|---|---|---|
| NGFW / Segmentación perimetral | Sí | Sí | No | Activo/Pasivo | Punto de control principal de tráfico |
| WAF / Reverse Proxy | Sí | Sí | Opcional | Activo/Activo | Protege servicios expuestos |
| Concentrador VPN (3000) | Sí | Sí | No | Activo/Activo | Debe soportar MFA y balanceo |
| Core L3 / Inter-VLAN | Sí | Sí | No | Redundante | Segmentación voz/datos/vigilancia |
| AD + DNS (DC) | Sí | Sí | No | Multi-master AD | GPO centralizada |
| Servidor MFA/2FA | Sí | Sí | No | Activo/Pasivo | Integrado con AD/VPN |
| Vault / Secretos | Sí | Sí | No | Réplica cifrada | Custodia de secretos internos |
| ERP App | Sí | Sí | No | Activo/Pasivo (MVP) | Núcleo de negocio en nube privada |
| ERP DB | Sí | Sí | No | Primaria + Réplica | Objetivos de RPO/RTO definidos |
| IVR/PBX | Sí | Sí | No | Activo/Pasivo | Consulta por NIT + pedido |
| API de pedidos (IVR/ERP) | Sí | Sí | No | Activo/Activo | Controlada por ACL/WAF según exposición |
| Correo Open Source (MTA/IMAP/Webmail) | Sí | Sí | No | HA multi-nodo | Webmail-only para thin clients |
| Help Desk ITSM | Sí | Sí | No | Activo/Pasivo | Requisito explícito: nube privada |
| SIEM centralizado | Sí | Sí | No | Cluster + réplica | Ingesta de eventos de todos los sistemas |
| Monitoreo NOC | Sí | Sí | No | Activo/Pasivo | Métricas de CPU/RAM/disco/red |
| Bastion / Jump Server | Sí | Sí | No | Activo/Pasivo | Administración SSH/RDP |
| Repositorio software autorizado (SMB/FTP) | Sí | Sí | No | Activo/Pasivo | Uso exclusivo por soporte técnico |
| Backup inmutable | Sí | Sí | No | Copias cruzadas DC1↔DC2 | Base para continuidad operativa |
| LMS (instancia dedicada) | No | No | Sí | Multi-AZ / Autoescalado | Hasta 500 concurrentes |
| CMS (intranet) | No | No | Sí | Multi-AZ / Autoescalado | Acceso interno vía control de identidad |
| DB LMS | No | No | Sí | Gestionada + backup | Datos de capacitación |
| DB CMS | No | No | Sí | Gestionada + backup | Datos de contenidos |

---

## 3) Separación por entorno

### Servicios locales (nube privada en DC1/DC2)
- Red/seguridad: NGFW, WAF, VPN, core L3.
- Identidad y control: AD/DNS, MFA, GPO, bastion.
- Negocio crítico: ERP, IVR, correo, help desk.
- Operación TI: SIEM, NOC, backup, repositorio de software autorizado.

### Servicios en nube pública (si los hay)
- LMS completo (app + DB).
- CMS completo (app + DB).

---

## 4) Dependencias mínimas entre privado y público
- Federación de identidad (AD/LDAP/SSO) para LMS/CMS.
- Canal seguro privado↔público (VPN S2S o equivalente).
- Envío de logs de LMS/CMS al SIEM corporativo.
- Monitoreo unificado desde NOC.

---

## 5) Criterio de cumplimiento del punto solicitado
Se cumple el punto porque:
1. Se identifican explícitamente los servicios locales en **ambos datacenters**.
2. Se separan claramente los servicios de **nube pública** que sí aplican (LMS/CMS).
3. Se define modo de disponibilidad y observaciones de operación para cada servicio.
