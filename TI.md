# Propuesta Técnica y Documento de Diseño de Solución — Infraestructura TI para LANgustino

- **Escuadrón:** AntiPinzas
- **Cliente:** LANgustino (Procesamiento y distribución de alimentos perecederos — Nueva Planta Zona Franca Tocancipá, Cundinamarca, Colombia)
- **Organizador:** Antipinzas Group — Hackathon Interna de Operaciones / Asignatura Infraestructura de TI (Universidad de La Sabana)
- **Alcance Documental:** Diseño de Producción Multi-Datacenter (7 Zonas + Punto ZIP) + Prototipo de Desarrollo Unificado en AWS Academy Cloud Architecting 3 Sandbox (6 EC2, motor único PostgreSQL 16)

## 1. Encuadre del Problema y Alcance

LANgustino, potencia mexicana en el procesamiento y distribución de alimentos perecederos con 10,000 empleados en Latinoamérica, inaugurará una nueva planta estratégica en la Zona Franca de Tocancipá (Cundinamarca, Colombia) para sostener sus tres pilares críticos: procesamiento, gestión de suministro y distribución 24/7. Esta operación incorpora 2,500 trabajadores en sitio (operarios, supervisores, calidad, TI y administración) y proyecta 3,000 trabajadores en fuerza de ventas y distribución durante los próximos 5 años, requiriendo una infraestructura tecnológica independiente, escalable y resiliente.

El reto consiste en diseñar e implementar una arquitectura híbrida que integre una Nube Privada de alta densidad sobre dos datacenters separados por 30 kilómetros (operados por el consorcio de la Zona Franca) junto con cargas específicas en Nube Pública (LMS y CMS), cumpliendo estrictos acuerdos de nivel de servicio (disponibilidad de hasta 99.99% y RPO de 5 minutos en sistemas Tier 1), segregación estricta de red y VLANs, autenticación centralizada con políticas GPO, prohibición total de soluciones SaaS, rol único por servidor, dominio externo con HTTPS respaldado por una CA reconocida y cero exposición administrativa fuera de SSH/RDP por red de gestión o VPN. Como escuadrón **AntiPinzas**, presentamos el diseño completo de producción y su correspondiente arquitectura de prototipo de desarrollo desplegable en **AWS Academy Sandbox** dentro del límite estricto de 9 instancias EC2 (6 instancias activas y 3 de holgura) y motor único de base de datos relacional.

## 2. Arquitectura de Red, 7 Zonas y Mapeo a VPC AWS Sandbox

### 2.1 Diagrama de Topología de Red (Producción 7 Zonas + Mapeo VPC Sandbox)

```mermaid
graph TB
    Internet["🌐 Z1 / PZ — Internet Público<br/>Clientes, 3000 Vendedores Remotos<br/>DuckDNS/FreeDNS + Let's Encrypt CA"]

    subgraph AWS_PUB["☁️ Nube Pública — AWS (LMS / CMS / S3)"]
        LMS_P["⚙️ LMS Moodle<br/>500 conc. | <= 4s"]
        CMS_P["⚙️ CMS Wiki.js Intranet<br/>400 conc. | <= 3s"]
        S3_P[("📦 Amazon S3<br/>Activos Estáticos")]
    end

    subgraph PROD_DC["🏢 Nube Privada Multi-DC (DC1: 10.10.x.0/24 <-> 30 km Fibra <-> DC2: 10.20.x.0/24)"]
        ZAP["🛡️ Z2 / ZAP (DMZ)<br/>10.10.10.0/24 | 10.20.10.0/24<br/>Reverse Proxy HTTPS · VPN 2FA · Proxy Web"]
        ZIP{"🔀 Punto ZIP<br/>NGFW L3/L7 HA<br/>Inspección N-S y E-O"}
        OZ["🏭 Z3 / OZ (Operaciones LAN)<br/>10.10.20.0/24 | 10.20.20.0/24<br/>VLAN 10 VoIP · VLAN 20 Datos · VLAN 30 CCTV · VLAN 40 Invitados"]
        RZ["⚙️ Z4 / RZ (Restringida)<br/>10.10.30.0/24 | 10.20.30.0/24<br/>ERP Odoo · IVR Asterisk · Correo Webmail · Mesa Ayuda Zammad"]
        HRZ[("💾 Z5 / HRZ (Altamente Restringida)<br/>10.10.40.0/24 | 10.20.40.0/24<br/>PostgreSQL 16 HA · File Server SMB/FTPS · PKI")]
        MZ["🔐 Z6 / MZ (Gestión — VLAN 50)<br/>10.10.50.0/24 | 10.20.50.0/24<br/>Active Directory DS + GPO · Bastion SSH/RDP"]
        SZ["📊 Z7 / SZ (Seguridad y Monitoreo)<br/>10.10.60.0/24 | 10.20.60.0/24<br/>SIEM (Wazuh/Loki) · NOC (Zabbix/Prometheus+Grafana) · IPAM"]
    end

    Internet -->|"HTTPS 443 / OpenVPN 1194 (2FA)"| ZAP
    Internet -->|"HTTPS 443"| LMS_P
    Internet -->|"HTTPS 443"| CMS_P
    LMS_P --> S3_P
    CMS_P --> S3_P
    ZAP <--> ZIP
    OZ <--> ZIP
    RZ <--> ZIP
    ZIP -->|"SQL 5432 / SMB 445"| HRZ
    MZ -->|"SSH 22 / RDP 3389 / LDAP-Kerberos"| ZIP
    MZ -->|"Replicación AD / GPO"| HRZ
    ZIP -.->|"Syslog / Métricas"| SZ
    RZ -.->|"Logs / Exporters"| SZ
    HRZ -.->|"Logs / Exporters"| SZ
    MZ -.->|"Eventos AD / Auditoría"| SZ

    classDef ext fill:#FFE4B5,stroke:#B8860B,stroke-width:2px,color:#000000
    classDef dmz fill:#FFB6C1,stroke:#B22222,stroke-width:2px,color:#000000
    classDef fw fill:#FFD700,stroke:#8B6508,stroke-width:2px,color:#000000
    classDef app fill:#87CEEB,stroke:#104E8B,stroke-width:2px,color:#000000
    classDef data fill:#D8BFD8,stroke:#4B0082,stroke-width:2px,color:#000000
    classDef mgmt fill:#98FB98,stroke:#006400,stroke-width:2px,color:#000000
    classDef sec fill:#E0FFFF,stroke:#008B8B,stroke-width:2px,color:#000000

    class Internet ext
    class ZAP dmz
    class ZIP fw
    class OZ,RZ,LMS_P,CMS_P app
    class HRZ,S3_P data
    class MZ mgmt
    class SZ sec
```

### 2.2 Segmentación VLAN (IEEE 802.1Q)

Para cumplir estrictamente `REQ-RED-02` y `REQ-ADM-03`, la red operativa de planta y oficinas en Tocancipá se divide en cinco VLANs con aislamiento de Capa 2 y enrutamiento controlado en el Punto ZIP:

- **VLAN 10 (VoIP):** Exclusiva para telefonía IP e IVR con prioridad QoS (DSCP EF 46); sin acceso directo desde Datos ni CCTV.
- **VLAN 20 (Datos):** Estaciones Windows 10/11 Pro y *thin clients* Lubuntu/Thinstation; salida a Internet obligatoria a través del Proxy web (`REQ-SEC-02`).
- **VLAN 30 (CCTV):** Videovigilancia completamente aislada hacia grabadores internos; sin enrutamiento hacia Internet, VoIP ni RZ/HRZ.
- **VLAN 40 (Invitados):** Salida directa filtrada a Internet sin visibilidad alguna de la red corporativa.
- **VLAN 50 (Gestión — MZ):** Administración exclusiva vía SSH (Linux) y RDP (Windows) autenticada con 2FA (`REQ-ADM-03`).

### 2.3 Plan de Direccionamiento IP (7 Zonas Producción vs. 3 Subredes VPC Sandbox)

El diseño de producción usa superredes RFC 1918 `/16` por datacenter (`10.10.0.0/16` en DC1 y `10.20.0.0/16` en DC2) con subredes `/24` por zona. Para el prototipo unificado en **AWS Academy Sandbox** (VPC `10.0.0.0/16`), las 7 zonas se proyectan limpiamente sobre 3 subredes segregadas mediante Security Groups estrictos:

| Zona de Seguridad Lógica | Nivel de Confianza | Producción DC1 (CIDR) | Producción DC2 (CIDR) | Mapeo Prototipo AWS Sandbox | Propósito Operativo y Políticas de Flujo |
| :--- | :---: | :--- | :--- | :--- | :--- |
| **Z1 — Internet Público (PZ)** | No confiable | Pública | Pública | Internet Gateway (IGW) | Origen de clientes y vendedores remotos; ingresa solo por HTTPS 443 y OpenVPN 1194. |
| **Z2 — Acceso Público (ZAP / DMZ)** | Baja | `10.10.10.0/24` | `10.20.10.0/24` | Subred Pública `10.0.10.0/24` | Reverse Proxy Caddy (DuckDNS + Let's Encrypt), Concentrador VPN 2FA y Proxy Web Squid. |
| **Z3 — Operaciones (OZ / LAN)** | Media | `10.10.20.0/24` | `10.20.20.0/24` | Clientes remotos vía túnel VPN | Red LAN de planta/oficinas segmentada en VLANs 10, 20, 30 y 40. |
| **Z4 — Restringida (RZ)** | Alta | `10.10.30.0/24` | `10.20.30.0/24` | Subred Privada App `10.0.20.0/24` | Aplicaciones centrales: ERP Odoo, LMS Moodle, CMS Wiki.js, Correo Webmail, Zammad, IVR Asterisk. |
| **Z5 — Altamente Restringida (HRZ)** | Muy Alta | `10.10.40.0/24` | `10.20.40.0/24` | Subred Privada Datos/Gestión `10.0.30.0/24` | Servidor dedicado **PostgreSQL 16** (rol único, cero archivos) y File Server SMB/FTPS. |
| **Z6 — Gestión (MZ / VLAN 50)** | Administrativa | `10.10.50.0/24` | `10.20.50.0/24` | Subred Privada Datos/Gestión `10.0.30.0/24` | Active Directory (AD DS + 9 GPOs) y origen único autorizado para SSH/RDP. |
| **Z7 — Seguridad y Monitoreo (SZ)** | Supervisión | `10.10.60.0/24` | `10.20.60.0/24` | Subred Privada App `10.0.20.0/24` | SIEM + NOC (Prometheus + Grafana + Loki en prototipo; Wazuh + Zabbix en producción). |

### 2.4 Punto de Interfaz de 3 Zonas (ZIP)

El **Punto ZIP** centraliza mediante un clúster **NGFW L3/L7 en alta disponibilidad** el tráfico norte-sur y este-oeste entre ZAP, OZ y RZ, aplicando inspección por estado, filtrado de aplicaciones e identidad de usuario. Ningún paquete proveniente de ZAP u OZ puede alcanzar directamente a HRZ (base de datos PostgreSQL) ni a MZ (gestión SSH/RDP); toda consulta de datos transita exclusivamente desde las aplicaciones autorizadas en RZ bajo puerto TCP 5432 cifrado con TLS. En el prototipo AWS Sandbox, este control se traduce en Security Groups encadenados por referencia de SG (sin rangos `0.0.0.0/0` en subredes privadas).

## 3. Arquitectura de Despliegue C4 y Flujos de Datos

### 3.1 Diagrama de Despliegue C4 (Prototipo 6 EC2 en AWS Sandbox — 11 Sistemas)

```mermaid
graph TB
    subgraph ACTORS["👥 Actores y Clientes"]
        U_EMP["👤 Empleados Planta (2,500)<br/>Win 10/11 Pro · Lubuntu Thin Client"]
        U_VEN["👤 Fuerza de Ventas (3,000)<br/>Laptops · Android"]
        U_CLI["👤 Clientes Externos<br/>Llamadas IVR (NIT + Pedido)"]
        U_ADM["🔐 Administradores TI / Soporte<br/>SSH / RDP vía VPN 2FA"]
    end

    subgraph VPC["☁️ AWS Academy Sandbox — VPC 10.0.0.0/16 (6 EC2 Activas / 3 EC2 Libres de Holgura)"]
        subgraph SUB_PUB["🌐 Subred Pública 10.0.10.0/24 (ZAP / DMZ)"]
            EC2_1["🛡️ SRVDEVEDG001 (EC2-1 | t3.micro | Ubuntu)<br/>Caddy Reverse Proxy (DuckDNS + Let's Encrypt)<br/>OpenVPN + PAM TOTP 2FA | Squid Proxy Filtro"]
        end

        subgraph SUB_APP["⚙️ Subred Privada App 10.0.20.0/24 (RZ / SZ / Nube)"]
            EC2_4["⚙️ SRVDEVERP001 (EC2-4 | t3.medium | Ubuntu)<br/>Docker: Odoo Community ERP"]
            EC2_5["⚙️ SRVDEVCLD001 (EC2-5 | t3.small | Ubuntu)<br/>Docker: Moodle LMS + Wiki.js CMS"]
            EC2_6["📬 SRVDEVOPS001 (EC2-6 | t3.medium | Ubuntu)<br/>Docker: Mailserver+Roundcube · Zammad<br/>Asterisk IVR · Prometheus+Grafana+Loki"]
        end

        subgraph SUB_DAT["🔒 Subred Privada Datos/Gestión 10.0.30.0/24 (HRZ / MZ)"]
            EC2_2["🔐 SRVDEVAD001 (EC2-2 | t3.small | Win Server 2022)<br/>Active Directory DS · 9 GPOs · AppLocker<br/>File Server SMB 3.0 / FTPS"]
            EC2_3[("💾 SRVDEVDB001 (EC2-3 | t3.small | Ubuntu)<br/>PostgreSQL 16 (Motor Único — Cero Archivos)<br/>odoo_db · moodle_db · wiki_db · zammad_db · mail_db · ivr_db")]
        end
    end

    S3[("📦 Amazon S3<br/>Estáticos LMS/CMS y Respaldos")]

    U_EMP & U_VEN -->|"HTTPS 443 / VPN 1194 (2FA)"| EC2_1
    U_CLI -->|"SIP / RTP"| EC2_1
    U_ADM -->|"VPN 2FA -> SSH 22 / RDP 3389"| EC2_1

    EC2_1 -->|"HTTP Interno"| EC2_4 & EC2_5 & EC2_6
    EC2_1 -->|"LDAP/RDP Admin"| EC2_2
    EC2_4 & EC2_5 & EC2_6 -->|"SQL TLS 5432"| EC2_3
    EC2_4 & EC2_5 & EC2_6 -->|"Auth LDAP/LDAPS"| EC2_2
    EC2_5 -->|"S3 API HTTPS"| S3
    EC2_1 & EC2_2 & EC2_3 & EC2_4 & EC2_5 -.->|"Exporters + Promtail Logs"| EC2_6

    classDef actor fill:#FFFACD,stroke:#B8860B,stroke-width:2px,color:#000000
    classDef edge fill:#FFB6C1,stroke:#B22222,stroke-width:2px,color:#000000
    classDef app fill:#87CEEB,stroke:#104E8B,stroke-width:2px,color:#000000
    classDef data fill:#D8BFD8,stroke:#4B0082,stroke-width:2px,color:#000000
    classDef ad fill:#98FB98,stroke:#006400,stroke-width:2px,color:#000000
    classDef s3 fill:#FFDAB9,stroke:#D2691E,stroke-width:2px,color:#000000

    class U_EMP,U_VEN,U_CLI,U_ADM actor
    class EC2_1 edge
    class EC2_4,EC2_5,EC2_6 app
    class EC2_3 data
    class EC2_2 ad
    class S3 s3
```

### 3.2 Diagrama de Flujos de Datos, Identidad y Gestión Administrativa

```mermaid
flowchart LR
    subgraph FL_USER["🌐 Flujo Productivo (HTTPS + VPN 2FA)"]
        C1["👤 Vendedor / Empleado"] -->|"1. Handshake OpenVPN + TOTP"| V1["🔐 OpenVPN + PAM 2FA"]
        V1 -->|"2. Valida Credencial"| AD1["🔐 AD DS (MZ)"]
        C1 -->|"3. HTTPS 443 (TLS CA)"| RP1["🛡️ Caddy Reverse Proxy"]
        RP1 -->|"4. Enruta por Subdominio"| APP1["⚙️ ERP / LMS / CMS / Webmail / Zammad"]
        APP1 -->|"5. Transacción ACID 5432"| DB1[("💾 PostgreSQL 16 (HRZ)")]
    end

    subgraph FL_ADMIN["🔑 Flujo Administrativo (REQ-ADM-03)"]
        ADM["👤 Admin TI"] -->|"VPN 2FA Obligatoria"| V1
        V1 -->|"SSH 22 (Llave) / RDP 3389 (NLA)"| SRVS["🖥️ Servidores Linux / Windows"]
    end

    subgraph FL_OBS["📊 Flujo de Telemetría (REQ-ADM-04/05)"]
        SRVS -.->|"Promtail Logs + Node/Win Exporter"| OBS["📊 Loki + Prometheus + Grafana (SZ)"]
        RP1 -.->|"Access & Squid Filter Logs"| OBS
        AD1 -.->|"Security Event Logs"| OBS
    end

    classDef usr fill:#FFFACD,stroke:#B8860B,stroke-width:2px,color:#000000
    classDef sec fill:#FFB6C1,stroke:#B22222,stroke-width:2px,color:#000000
    classDef app fill:#87CEEB,stroke:#104E8B,stroke-width:2px,color:#000000
    classDef db fill:#D8BFD8,stroke:#4B0082,stroke-width:2px,color:#000000
    classDef obs fill:#E0FFFF,stroke:#008B8B,stroke-width:2px,color:#000000

    class C1,ADM usr
    class V1,RP1,AD1 sec
    class APP1,SRVS app
    class DB1 db
    class OBS obs
```

## 4. Cálculo de Disponibilidad Total y Presupuesto de Caída

### 4.1 Modelo Ejecutivo por Capas (Serie y Paralelo)

La disponibilidad compuesta de cada sistema en **Producción Multi-DC (DC1 + DC2 separados por 30 km)** se modela combinando dependencias en serie ($A_{\text{serie}} = \prod A_i$) y redundancia activa en paralelo entre nodos/datacenters ($A_{\text{paralelo}} = 1 - (1 - A)^n$). Se toman disponibilidades base conservadoras de industria para infraestructura redundante:

- **Red y Enlace Multi-DC (NGFW HA + Doble Fibra):** $A_{\text{red}} = 1 - (1 - 0.999)^2 = 99.9999\%$.
- **Cómputo Hipervisor/SO por Nodo Individual:** $A_{\text{nodo}} = 99.5\%$ (en clúster HA de 2 nodos en DC1/DC2: $A_{\text{HA2}} = 99.9975\%$; en 3 nodos para AD: $A_{\text{HA3}} = 99.9999875\%$).
- **Capa de Base de Datos PostgreSQL 16 (Replicación Streaming DC1–DC2):** $A_{\text{BD-HA}} = 1 - (1 - 0.998)^2 = 99.9996\%$.
- **Nube Pública IaaS (AWS Multi-AZ / Auto-Recovery):** $A_{\text{cloud}} = 99.95\%$ (instancia única con recuperación automática y S3 99.99%).

### 4.2 Presupuesto de Caída Anual (*Downtime Budget*) por Sistema y Tier

| Sistema | Tier | SLA Objetivo | Caída Máx. Permitida / Año | Topología de Producción Aplicada | Disponibilidad Calculada | Caída Estimada / Año | Cumplimiento |
| :--- | :---: | :---: | :---: | :--- | :---: | :---: | :---: |
| **Directorio Activo (AD DS)** | Tier 1 | 99.99% | 52.6 min | 3 Controladores (2 DC1 + 1 DC2) en paralelo sobre Red HA | **99.999%** | 5.3 min | Cumple (+47.3 min margen) |
| **ERP (Odoo Community)** | Tier 1 | 99.95% | 4.38 h | 2 Nodos App HA (DC1/DC2) + PostgreSQL 16 HA + Red HA | **99.997%** | 15.8 min | Cumple (+4.1 h margen) |
| **Concentrador VPN (2FA)** | Tier 1 | 99.95% | 4.38 h | 2 Concentradores Activo-Activo (DC1/DC2) + AD HA + Red HA | **99.996%** | 21.0 min | Cumple (+4.0 h margen) |
| **IVR (Asterisk)** | Tier 2 | 99.90% | 8.76 h | 2 Nodos PBX Activo-Pasivo (DC1/DC2) + Consulta BD HA | **99.996%** | 21.0 min | Cumple (+8.4 h margen) |
| **Correo (Webmail Open-Source)** | Tier 2 | 99.90% | 8.76 h | 2 Nodos MTA/Webmail HA + PostgreSQL HA + Storage Replicado | **99.995%** | 26.3 min | Cumple (+8.3 h margen) |
| **Proxy Web (Squid)** | Tier 2 | 99.90% | 8.76 h | 2 Nodos Squid en paralelo tras NGFW HA | **99.997%** | 15.8 min | Cumple (+8.5 h margen) |
| **SIEM (Logs y Auditoría)** | Tier 2 | 99.90% | 8.76 h | Clúster de 2 nodos con replicación de índices (DC1/DC2) | **99.995%** | 26.3 min | Cumple (+8.3 h margen) |
| **NOC (Monitoreo TI)** | Tier 2 | 99.90% | 8.76 h | 2 Nodos NOC Activo-Pasivo + PostgreSQL HA | **99.996%** | 21.0 min | Cumple (+8.4 h margen) |
| **Mesa de Ayuda (Zammad)** | Tier 3 | 99.50% | 43.80 h | 1 Nodo App en Clúster Proxmox HA + PostgreSQL HA | **99.950%** | 4.38 h | Cumple (+39.4 h margen) |
| **LMS (Moodle)** | Tier 3 | 99.50% | 43.80 h | AWS EC2 Auto-Recovery + S3 + Respaldo Diario | **99.900%** | 8.76 h | Cumple (+35.0 h margen) |
| **CMS / Intranet (Wiki.js)** | Tier 3 | 99.50% | 43.80 h | AWS EC2 Auto-Recovery + S3 + Respaldo cada 4 h | **99.900%** | 8.76 h | Cumple (+35.0 h margen) |

## 5. Matriz de Decisión del Stack Tecnológico

### 5.1 Principios de Selección (Navaja de Ockham y Cero SaaS)

Cada herramienta del stack cumple cuatro restricciones obligatorias: (1) **cero soluciones SaaS**, (2) **cero costos innecesarios de licencias** en el prototipo, (3) **unificación del 100% de las cargas relacionales sobre un único motor de base de datos (`PostgreSQL 16`)** para evitar mantener motores paralelos (eliminando la necesidad de MariaDB/MySQL), y (4) **mínima cantidad de dependencias** mediante despliegue declarativo en contenedores Docker sobre Ubuntu Server LTS (reservando Windows Server 2022 únicamente para AD DS/GPO/SMB).

### 5.2 Matriz Comparativa y Decisión por Sistema

| Sistema | Tecnología Elegida | Alternativas Evaluadas | Criterios Clave de Decisión (Puntuación 1–5) | Justificación Técnica |
| :--- | :--- | :--- | :--- | :--- |
| **Base de Datos (Rol Único)** | **PostgreSQL 16** | MariaDB 11, SQL Server | ACID (5), Motor Único (5), Costo $0 (5), HA Streaming (5) | Único motor relacional capaz de servir nativamente a Odoo, Moodle, Wiki.js, Zammad, Roundcube, Asterisk y Zabbix sin mezclar motores. |
| **ERP (`REQ-COM-01`)** | **Odoo Community (Docker)** | ERPNext, Dolibarr | Cobertura 5 módulos (5), PostgreSQL nativo (5), Ecosistema (5) | Cubre producción, compras, ventas, finanzas y RRHH sobre PostgreSQL; ERPNext obligaría a añadir MariaDB. |
| **Directorio Activo (`REQ-SEC-01`)** | **Windows Server 2022 AD DS + SMB/FTPS** | Samba 4 AD DC, FreeIPA | Soporte nativo 9 GPOs (5), AppLocker (5), SO autorizado (5) | Garantiza compatibilidad 100% con las 9 políticas GPO y AppLocker en Windows 10/11 Pro. |
| **VPN 2FA (`REQ-RED-03`)** | **OpenVPN + PAM Google Authenticator (TOTP)** | WireGuard + portal externo, StrongSwan + FreeRADIUS | 2FA en *handshake* (5), Mínimas dependencias (5), Clientes Win/Android (5) | Integra TOTP directamente en el *handshake* con un solo servicio sin requerir servidores RADIUS adicionales en el prototipo. |
| **Reverse Proxy HTTPS** | **Caddy + DuckDNS/FreeDNS + Let's Encrypt** | Nginx + Certbot, HAProxy | ACME automático (5), Costo $0 (5), Simplicidad (5) | Emite y renueva certificados TLS de CA reconocida automáticamente sobre subdominios gratuitos sin configurar cronjobs externos. |
| **Filtro Web (`REQ-SEC-02`)** | **Squid Proxy (ACLs)** | Squid + Pi-hole, PfSense | Mínimas dependencias (5), Latencia <= 50 ms (5), Control categorías (4) | Bloquea redes sociales, streaming y sitios adultos en un solo demonio ligero y auditable. |
| **IVR (`REQ-COM-02`)** | **Asterisk + AGI/ODBC** | FreePBX, FusionPBX | Bajo consumo RAM (5), PostgreSQL ODBC (5), Latencia <= 500 ms (5) | Evita la sobrecarga web/MySQL de FreePBX y consulta estado de pedido por NIT directamente en PostgreSQL. |
| **Correo (`REQ-COM-03`)** | **Docker-Mailserver + Roundcube** | iRedMail, Mailcow | Webmail ligero *thin clients* (5), Política outbound-only (5), PostgreSQL (5) | Menor huella de RAM/EBS; Roundcube corre fluido en Lubuntu/Thinstation usando PostgreSQL y Postfix bloquea correo entrante externo. |
| **Mesa de Ayuda (`REQ-COM-04`)** | **Zammad (Docker)** | GLPI, osTicket | PostgreSQL nativo (5), ITSM L1/L2 (5), Contenedores (5) | Elimina la dependencia de MySQL/MariaDB que imponen GLPI y osTicket, manteniendo motor único. |
| **LMS (`REQ-OP-01`)** | **Moodle (Docker) + S3** | Chamilo, Canvas OSS | PostgreSQL nativo (5), 500 conc. (5), Ecosistema (5) | Soporta PostgreSQL y descarga de archivos multimedia hacia Amazon S3. |
| **CMS Intranet (`REQ-OP-02`)** | **Wiki.js (Docker) + S3** | WordPress, Drupal | PostgreSQL nativo (5), Bajo consumo (5), Acceso restringido (5) | Evita MariaDB (requerido por WordPress) y ofrece intranet rápida (<= 3 s) con autenticación obligatoria. |
| **SIEM y NOC (`REQ-ADM-04/05`)** | **Prometheus + Grafana + Loki** *(Prod: Wazuh + Zabbix)* | ELK Stack, Wazuh+Zabbix en Dev | Mínimas dependencias Dev (5), EBS <= 35 GB (5), Tablero único (5) | En AWS Sandbox unifica métricas NOC y logs SIEM en un solo ecosistema liviano; en Producción escala a Wazuh + Zabbix sobre PostgreSQL. |

## 6. Política de Nombramiento de Servidores

### 6.1 Estructura Estándar de 11 Caracteres (`[TIPO][AMB][ROL][NUM]`)

Alineada directamente con el ejemplo oficial del enunciado (`SRVPRDAD002`), toda máquina física, virtual o instancia EC2 en cualquier ambiente sigue una nomenclatura fija, determinista y sin caracteres especiales:

| Segmento | Longitud | Valores Permitidos | Descripción |
| :--- | :---: | :--- | :--- |
| **`TIPO`** | 3 caracteres | `SRV` (Servidor), `FWL` (Firewall), `SWC` (Switch Core), `CLI` (Cliente pruebas) | Tipo de activo de infraestructura. |
| **`AMB`** | 3 caracteres | `PRD` (Producción), `STG` (Staging), `QAS` (QA), `DEV` (Desarrollo) | Ambiente del ciclo de vida según Tier. |
| **`ROL`** | 2 o 3 caracteres | `AD` (Active Directory), `DB` (Base de Datos), `ERP`, `VPN`, `PRX` (Proxy), `EDG` (Edge/VPN/Proxy Dev), `IVR`, `EML` (Correo), `HLP` (Mesa Ayuda), `LMS`, `CMS`, `CLD` (LMS+CMS Dev), `LOG` (SIEM), `NOC`, `OPS` (Comms+Obs Dev), `FLS` (File Server) | Rol funcional único del servidor. |
| **`NUM`** | 3 dígitos | `001`–`999` (Impares = DC1 / AZ-a; Pares = DC2 / AZ-b) | Correlativo de alta disponibilidad y ubicación física. |

### 6.2 Ejemplos por Ambiente y Tier

- **Tier 1 (4 Ambientes — AD, ERP, VPN):** `SRVPRDAD001` (DC1), `SRVPRDAD002` (DC2), `SRVSTGAD001`, `SRVQASAD001`, `SRVDEVAD001`.
- **Tier 2 (3 Ambientes — IVR, Correo, Proxy, SIEM, NOC):** `SRVPRDEML001` (DC1), `SRVPRDEML002` (DC2), `SRVQASEML001`, `SRVDEVOPS001`.
- **Tier 3 (2 Ambientes — Mesa Ayuda, LMS, CMS):** `SRVPRDLMS001` (Nube), `SRVDEVCLD001` (Sandbox Dev).

## 7. Levantamiento de Supuestos, Riesgos y Atributos de Calidad

### 7.1 Matriz de Supuestos y Validación Empírica

| Zona de Impacto | Supuesto Técnico y Operativo | Metodología de Validación y Evidencia Requerida | Nivel de Riesgo |
| :--- | :--- | :--- | :---: |
| **ZAP / VPN 2FA** | Los concentradores VPN soportan 3,000 túneles concurrentes con 2FA en *handshake* sin superar 5 s de latencia. | Pruebas de carga sintética de sesiones TLS/OpenVPN y medición de saturación de CPU (AES-NI) bajo 3,000 clientes emulados. | **Alto** |
| **HRZ / Enlace 30 km** | El enlace entre DC1 y DC2 soporta replicación streaming de PostgreSQL 16 y AD DS cumpliendo RPO <= 5–15 min. | Pruebas de latencia RTT (< 2 ms), *jitter* y ráfagas de escritura OLTP (`pgbench`) midiendo retraso de replicación (*replication lag*). | **Alto** |
| **RZ / ERP y IVR** | Odoo soporta 800 usuarios pico (<= 3 s) y Asterisk 50 llamadas simultáneas (<= 500 ms por menú). | Pruebas de estrés con `JMeter` (Odoo) y `SIPp` (50 llamadas RTP concurrentes con DTMF). | **Medio-Alto** |
| **SZ / SIEM y NOC** | La pila de logs absorbe 2,000 EPS (RPO <= 5 min) y el NOC recolecta 500 métricas/min (<= 60 s) sin pérdida. | Inyección de eventos sintéticos vía `syslog-ng`/Promtail y verificación de tasa de descarte y latencia de alerta. | **Medio** |
| **AWS Sandbox** | Las 6 instancias EC2 y sus volúmenes EBS gp2 <= 35 GB operan bajo `IAM Read-only` sin exceder cuotas del lab. | Validación previa de plantilla CloudFormation (`validate-template`), monitoreo de disco (< 80%) y conteo estricto de instancias (<= 6/9). | **Medio** |

### 7.2 Análisis de Riesgos Críticos y Mitigación STRIDE-A

- **Sobrecarga criptográfica en VPN (3,000 túneles):** Concentrar 3,000 túneles en un solo nodo causa agotamiento de CPU y caída de *handshakes*. **Mitigación:** Despliegue activo-activo en DC1 y DC2 con balanceo DNS/GSLB y aceleración AES-NI.
- **Latencia de replicación a 30 km en Base de Datos:** La replicación estrictamente síncrona ante degradación del enlace de fibra bloquea transacciones en planta. **Mitigación:** Replicación asíncrona/semi-síncrona con archivado WAL continuo cada 60 s garantizando RPO <= 5 min sin frenar escritura local.
- **Control STRIDE-A (Tier 1 — Abuso y Elevación de Privilegios):** Se mitiga *Spoofing* mediante 2FA obligatorio en VPN y Kerberos en AD; *Tampering* mediante TLS de CA reconocida y logs centralizados fuera del host origen; *Elevation of Privilege* mediante AppLocker, bloqueo de CMD/Panel de Control y rol único por servidor; *Abuse* mediante bloqueo de puertos 25 entrante, 80/443 directos en LAN y prohibición técnica de TeamViewer/AnyDesk/LogMeIn/Chrome Remote Desktop.

### 7.3 Especificación de Atributos de Calidad

- **Entorno Gráfico y Endurecimiento (`REQ-SEC-01` y `REQ-ADM-02`):** Políticas GPO activas (`GPO_Wallpaper`, `GPO_NoPanelControl`, `GPO_NoCMD`, `GPO_DisableGuest`, `GPO_PasswordPolicy_10Char_Complex`, `GPO_Lockout_3Attempts_SupportUnlock`, `GPO_AppLocker_NoRemoteTools`) y repositorio centralizado SMB 3.0/FTPS accesible exclusivamente por el grupo `GG_Soporte_TI`.
- **Concordancia de Direcciones IP (DHCP + IPAM):** Asignación estática reservada para servidores en HRZ/RZ/MZ/SZ y control de inventario IP sincronizado con ACLs de firewall y Security Groups para evitar deriva de reglas.
- **Observabilidad y Auditoría Continua (`REQ-ADM-04/05`):** El 100% de servidores ejecuta exportadores de métricas (CPU, RAM, disco, ancho de banda) y reenvío de logs en tiempo real hacia la zona SZ, garantizando trazabilidad forense de sesiones SSH/RDP y soporte a auditoría de seguridad.

## 8. Inventario de Servidores y Matriz de Aprovisionamiento

### 8.1 Inventario Funcional por Dominio (Producción vs. Prototipo)

- **Identidad, Acceso y Seguridad Perimetral:** NGFW HA (Punto ZIP), Concentrador OpenVPN + PAM TOTP 2FA, Caddy Reverse Proxy HTTPS (DuckDNS + Let's Encrypt), Proxy Web Squid, Active Directory DS + 9 GPOs y File Server SMB 3.0/FTPS.
- **Sistemas Centrales de Negocio y Comunicaciones:** Odoo Community (ERP), Asterisk (IVR NIT + Pedido), Docker-Mailserver + Roundcube (webmail ligero outbound-only) y Zammad (Mesa de ayuda L1/L2).
- **Base de Datos, Almacenamiento y Nube Pública:** Servidor dedicado PostgreSQL 16 (motor único, cero archivos), Moodle (LMS) + Wiki.js (CMS Intranet) en nube pública y Amazon S3 para estáticos/respaldos.
- **Observabilidad y Gestión:** Prometheus + Grafana + Loki (en prototipo AWS Sandbox) y Wazuh + Zabbix + IPAM (en Producción Multi-DC).

### 8.2 Matriz de Aprovisionamiento — Prototipo de Desarrollo (AWS Academy Sandbox — 6 EC2 Activas)

Cumple estrictamente el tope de **<= 9 EC2** (6 activas + 3 libres para pruebas de clientes Windows/Lubuntu y failover), tipos permitidos (`t3.micro` a `t3.medium`), EBS `gp2` <= 35 GB, key pair `vockey`, cero roles IAM creados y motor único **PostgreSQL 16** (sin RDS):

| Nombre del Servidor | Expuesto en | Tipo / Instancia | Cores | RAM | Disco (EBS gp2) | Sistema Operativo | Dirección IP Privada | Rol Único / Consolidado Dev | Observaciones |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- | :--- | :--- | :--- |
| `SRVDEVEDG001` | Subred Pública (ZAP) | VM EC2 `t3.micro` | 2 vCPU | 1 GB | 20 GB | Ubuntu Server 22.04 LTS | `10.0.10.10` | Edge: Caddy HTTPS + OpenVPN 2FA + Squid | Única EC2 con IP pública; DuckDNS + Let's Encrypt CA; cierra 22/3389 a Internet. |
| `SRVDEVAD001` | Subred Privada Datos/Gestión (MZ) | VM EC2 `t3.small` | 2 vCPU | 2 GB | 35 GB | Windows Server 2022 | `10.0.30.10` | Active Directory DS + 9 GPOs + File Server SMB/FTPS | Controlador de dominio `langustino.local`; repositorio software autorizado solo soporte. |
| `SRVDEVDB001` | Subred Privada Datos/Gestión (HRZ) | VM EC2 `t3.small` | 2 vCPU | 2 GB | 30 GB | Ubuntu Server 22.04 LTS | `10.0.30.20` | Servidor Dedicado de BD (PostgreSQL 16) | **Rol único estricto:** aloja 6 BDs lógicas (`odoo_db`, `moodle_db`, `wiki_db`, `zammad_db`, `mail_db`, `ivr_db`); cero archivos. |
| `SRVDEVERP001` | Subred Privada App (RZ) | VM EC2 `t3.medium` | 2 vCPU | 4 GB | 25 GB | Ubuntu Server 22.04 LTS | `10.0.20.10` | ERP (Odoo Community en Docker) | Conecta a `SRVDEVDB001:5432`; expuesto internamente vía Caddy HTTPS (`erp.<subdominio>`). |
| `SRVDEVCLD001` | Subred Privada App (Nube Pública) | VM EC2 `t3.small` | 2 vCPU | 2 GB | 25 GB | Ubuntu Server 22.04 LTS | `10.0.20.20` | Nube Pública: LMS Moodle + CMS Wiki.js (Docker) | Estáticos en Amazon S3; expuesto vía Caddy HTTPS (`lms.` y `intranet.`). |
| `SRVDEVOPS001` | Subred Privada App (RZ/SZ) | VM EC2 `t3.medium` | 2 vCPU | 4 GB | 35 GB | Ubuntu Server 22.04 LTS | `10.0.20.30` | Correo Webmail + Zammad + Asterisk IVR + Loki/Prometheus/Grafana | Contenedores aislados; SMTP recepción externa bloqueada; recolecta logs y métricas de las 6 EC2. |

### 8.3 Matriz de Aprovisionamiento — Arquitectura Objetivo de Producción (Multi-DC + Nube Pública)

En Producción cada sistema opera con servidores dedicados de rol único en alta disponibilidad entre DC1 (`10.10.x.0/24`) y DC2 (`10.20.x.0/24`) sobre hipervisor **Proxmox VE** (KVM/LXC) y Nube Pública AWS:

| Nombre del Servidor | Expuesto en | Tipo | Cores | RAM | Disco | Sistema Operativo | Dirección IP | Rol del Servidor | Observaciones |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- | :--- | :--- | :--- |
| `SRVPRDAD001` / `002` | DC1 / DC2 (MZ) | VM | 4 vCPU | 8 GB | 100 GB | Windows Server 2022 | `10.10.50.10` / `10.20.50.10` | Directorio Activo (AD DS) | Tier 1 (99.99%); complementado con 3er DC (`003`) para quórum. |
| `SRVPRDFLS001` / `002` | DC1 / DC2 (HRZ) | VM | 4 vCPU | 8 GB | 500 GB | Windows Server 2022 | `10.10.40.15` / `10.20.40.15` | File Server SMB 3.0 / FTPS | Repositorio exclusivo de instaladores autorizados para soporte técnico. |
| `SRVPRDVPN001` / `002` | DC1 / DC2 (ZAP) | VM | 8 vCPU | 16 GB | 80 GB | Ubuntu Server 22.04 LTS | `10.10.10.10` / `10.20.10.10` | Concentrador VPN + 2FA | Tier 1 (3,000 túneles concurrentes con AES-NI y balanceo GSLB). |
| `SRVPRDPRX001` / `002` | DC1 / DC2 (ZAP) | VM | 4 vCPU | 8 GB | 100 GB | Ubuntu Server 22.04 LTS | `10.10.10.20` / `10.20.10.20` | Proxy Web (Squid) + Caddy | Tier 2 (2,000 dispositivos simultáneos, latencia <= 50 ms). |
| `SRVPRDERP001` / `002` | DC1 / DC2 (RZ) | Contenedor / VM | 8 vCPU | 32 GB | 200 GB | Ubuntu Server 22.04 LTS | `10.10.30.10` / `10.20.30.10` | ERP (Odoo Community) | Tier 1 (800 usuarios pico, <= 3 s/transacción). |
| `SRVPRDDB001` / `002` | DC1 / DC2 (HRZ) | Físico / VM Dedicada | 16 Cores Ded. | 64 GB | 2 TB NVMe | Rocky Linux 9 | `10.10.40.10` / `10.20.40.10` | Base de Datos PostgreSQL 16 | Rol único estricto; replicación streaming + WAL archiving (RPO <= 5 min). |
| `SRVPRDIVR001` / `002` | DC1 / DC2 (RZ) | VM | 4 vCPU | 8 GB | 100 GB | Ubuntu Server 22.04 LTS | `10.10.30.20` / `10.20.30.20` | IVR (Asterisk) | Tier 2 (50 llamadas simultáneas en VLAN 10 VoIP). |
| `SRVPRDEML001` / `002` | DC1 / DC2 (RZ) | Contenedor / VM | 8 vCPU | 16 GB | 1 TB | Ubuntu Server 22.04 LTS | `10.10.30.30` / `10.20.30.30` | Correo Webmail Open-Source | Tier 2 (600 usuarios simultáneos; recepción externa bloqueada). |
| `SRVPRDHLP001` | DC1 (RZ) | Contenedor / VM | 4 vCPU | 8 GB | 100 GB | Ubuntu Server 22.04 LTS | `10.10.30.40` | Mesa de Ayuda (Zammad) | Tier 3 (50 agentes simultáneos L1/L2; respaldo hacia DC2). |
| `SRVPRDLOG001` / `002` | DC1 / DC2 (SZ) | VM | 8 vCPU | 32 GB | 4 TB | Ubuntu Server 22.04 LTS | `10.10.60.10` / `10.20.60.10` | SIEM Centralizado (Wazuh) | Tier 2 (2,000 EPS, correlación de incidentes y auditoría). |
| `SRVPRDNOC001` / `002` | DC1 / DC2 (SZ) | VM | 4 vCPU | 8 GB | 300 GB | Ubuntu Server 22.04 LTS | `10.10.60.20` / `10.20.60.20` | Monitoreo NOC (Zabbix) | Tier 2 (500 métricas/minuto, alerta <= 60 s). |
| `SRVPRDLMS001` | Nube Pública AWS | VM EC2 + ASG | 8 vCPU | 16 GB | 200 GB + S3 | Ubuntu Server 22.04 LTS | VPC Pública/Privada | LMS (Moodle) | Tier 3 (500 empleados concurrentes en capacitación, <= 4 s). |
| `SRVPRDCMS001` | Nube Pública AWS | VM EC2 | 4 vCPU | 8 GB | 100 GB + S3 | Ubuntu Server 22.04 LTS | VPC Pública/Privada | CMS / Intranet (Wiki.js) | Tier 3 (400 usuarios concurrentes, <= 3 s, acceso autenticado). |

## 9. Operación del Prototipo DEV

### 9.1 Despliegue Reproducible y Rollback

Las credenciales del lab, la llave `labsuser.pem`, `duckdns.env`, la PKI y las contraseñas generadas viven en `~/.langustino/`, fuera del repositorio. Los scripts nunca usan el perfil AWS por defecto y abortan si la identidad no es `assumed-role/voclabs`.

| Paso | Comando | Resultado |
| :--- | :--- | :--- |
| Inventario sin cambios | `scripts/reset_sandbox.sh --dry-run` | Lista lo que se borraría; omite lo del lab y lo *default* |
| Despliegue | `scripts/deploy.sh --stage production` | Stack `langustino-antipinzas-dev` con 6 EC2 (`staging` para ensayos: Let's Encrypt limita certificados duplicados) |
| Republicar configuración | `scripts/deploy.sh --bundle-only` | Actualiza el bundle; se aplica reejecutando el bootstrap por VPN |
| Verificación | `scripts/verify_e2e.sh --runs 3` | `pass^3` con clientes VPN 2FA y SIP en contenedor (requiere Docker) |
| Rollback total | `scripts/reset_sandbox.sh --execute --confirm-account <id>` | 0 instancias, volúmenes, buckets y stacks propios; deja de consumir presupuesto |
| Pruebas offline | `python -m pytest tests/smoke_test.py` | Plantilla, guards, GPO, Squid, VPN, respaldos e IVR sin tocar AWS |

`AdminCidr` y `AcmeStage` viajan en `UserData`, que se ejecuta una sola vez: cambiarlos exige redesplegar. El Edge hace además de NAT para las subredes privadas y el bucket solo se alcanza por *VPC Endpoint*, sin credenciales IAM.

### 9.2 Controles STRIDE-A del Prototipo

| Amenaza | Control implementado | Riesgo residual |
| :--- | :--- | :--- |
| *Spoofing* | Certificado de cliente + clave validada en AD por LDAPS + TOTP de un solo uso; SSH solo con llave; RDP con NLA | `vpnadmin` es cuenta local de emergencia (*break-glass*) |
| *Tampering* | TLS en HTTPS, LDAPS y PostgreSQL (`hostssl` + SCRAM); SMB 3 cifrado; bucket privado | Caddy → aplicación viaja en HTTP dentro de la VPC |
| *Repudiation* | Logs de las 6 EC2 reenviados a Loki | Retención de 72 h |
| *Information disclosure* | Secretos `NoEcho`, uno por instancia; IMDSv2 con *hop limit* 1; wiki sin lectura anónima | `UserData` es legible con permisos EC2 del lab |
| *Denial of service* | Fail2ban (SSH y SIP en el Edge), límite de tasa TOTP, `statement_timeout` en IVR | EDG único: punto único de falla en DEV |
| *Elevation of privilege* | Security Groups por referencia, 22/3389 solo desde `10.8.0.0/24`, roles SQL sin privilegios | La VPN admin alcanza toda la VPC |
| *Abuse* | Squid por categorías, AppLocker, alertas Loki, correo externo rechazado | SIP público (UDP 5060) expuesto a fuerza bruta mientras el stack esté arriba |

### 9.3 Desviaciones y Límites Declarados

- `REQUERIMIENTOS.md` define **16** identificadores `REQ-*` (RED 3, SEC 2, COM 4, OP 2, ADM 5); su encabezado menciona 15.
- Además de las 7 GPO de la sección 7.3 se crean `GPO_SoftwareRepo_SupportOnly` (repositorio de `REQ-SEC-01`) y `GPO_ProxyWeb` (proxy por GPO de `REQ-SEC-02`).
- La autenticación LDAP/LDAPS de las aplicaciones contra AD (flecha de la sección 3.1) **no** está en DEV: usan cuentas locales. La VPN sí valida contra AD.
- Los logs se envían con Grafana Alloy, sucesor de Promtail (fin de vida en 2026).
- Las GPO se verifican en AD y SYSVOL; no hay un cliente Windows unido al dominio entre las 6 EC2.
- `REQ-RED-02` (VLAN 802.1Q) no es verificable en una VPC.
- AWS restringe TCP 25 saliente: se verifica que el correo externo se acepta y encola; la entrega exige un *relay* (`RELAY_HOST`). No se publican SPF/DKIM porque DuckDNS no lo permite.
- Zammad envía por el correo interno sin validar su certificado autofirmado.
- No hay respaldo de Active Directory. Capacidades (3,000 túneles, 800 usuarios ERP, 2,000 EPS) y SLA no se prueban en DEV.
