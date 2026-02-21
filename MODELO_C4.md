# Modelo C3 - Arquitectura de Sistemas de TI
## Crustáceo y Asociados - Hackathon PhishNoMore Inc.

---

## Introducción al Modelo C3

El **Modelo C3** es un enfoque jerárquico de 3 niveles para visualizar arquitectura de software:

| Nivel | Nombre | Zoom | Audiencia |
|-------|--------|------|-----------|
| **1** | **Context** | 🔴 Macro | Ejecutivos, stakeholders |
| **2** | **Containers** | 🟠 Alto nivel | Arquitectos, líderes técnicos |
| **3** | **Components** | 🟡 Detallado | Desarrolladores senior |

---

# NIVEL 1: CONTEXT DIAGRAM (Visión Global del Sistema)

## Descripción
Responde: **¿Cuál es el sistema? ¿Quiénes lo usan? ¿Cómo interactúa con el mundo exterior?**

```mermaid
graph
    subgraph EXT["Entidades Externas"]
        Clientes["🌐 Clientes Externos<br/>(Compradores, Vendedores)"]
        Internet["☁️ Internet Público<br/>(Proveedores, Partners)"]
    end
    
    subgraph ORG["Crustáceo y Asociados"]
        Empleados["👨‍💼 Empleados (10,000)<br/>- Operarios<br/>- Supervisores<br/>- Administrativos<br/>- Soporte TI"]
        
        Vendedores["🚚 Fuerza de Ventas<br/>(3,000 Remotos)<br/>En campo"]
    end
    
    subgraph SISTEMA["🏢 SISTEMA CENTRAL DE TI - INFRAESTRUCTURA PRIVADA"]
        SistemaIntegrado["<b>Sistema Integrado</b><br/>- Autorización & Seguridad<br/>- Comunicación Empresarial<br/>- Gestión de Operaciones<br/>- Administración de TI<br/>- Monitoreo 24/7"]
    end
    
    Clientes -->|Pedidos, consultas| SistemaIntegrado
    Empleados -->|Acceso LAN<br/>Seguro + MFA| SistemaIntegrado
    Vendedores -->|VPN remota<br/>2FA| SistemaIntegrado
    Internet -->|Integraciones B2B<br/>APIs| SistemaIntegrado
    
    SistemaIntegrado -->|Respuestas<br/>Datos de pedidos| Clientes
    SistemaIntegrado -->|Servicios<br/>Aplicaciones| Empleados
    SistemaIntegrado -->|Datos de ventas<br/>Oportunidades| Vendedores
    SistemaIntegrado -->|APIs<br/>Integraciones| Internet
    
    style EXT fill:#ffebee,stroke:#c62828,stroke-width:2px
    style ORG fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style SISTEMA fill:#e3f2fd,stroke:#1565c0,stroke-width:3px
    style SistemaIntegrado fill:#0047AB,color:#fff,stroke-width:2px
```

---

## Análisis del Contexto (Actores del Sistema)

1. **Clientes Externos**
   - Realizan pedidos de productos
   - Consultan estado de entregas
   - Facturación y pagos
   - **Acceso**: Portal web público (ZAP)

2. **Empleados Internos (10,000)**
   - Operan maquinaria de producción
   - Supervisión de líneas
   - Calidad e inspección
   - Administrativos y RRHH
   - **Acceso**: LAN corporativa segmentada (VLAN)

3. **Fuerza de Ventas (3,000)**
   - Distribuyen productos en campo
   - Capturan pedidos remotos
   - Reportan disponibilidad en tiempo real
   - **Acceso**: VPN remota con 2FA

4. **Partners y Proveedores**
   - Integraciones B2B
   - APIs de pedidos/entregas
   - EDI (Electronic Data Interchange)
   - **Acceso**: Portal B2B seguro (REZ)

---

# NIVEL 2: CONTAINERS (Arquitectura de Contenedores)

## Descripción
Responde: **¿Cuáles son los principales "contenedores" (aplicaciones, servicios, bases de datos)?**

```mermaid
graph
    subgraph EXTERIOR["🌐 EXTERIOR"]
        Usuarios["👥 Usuarios Diversos"]
    end
    
    subgraph PERIMETRO["🛡️ ZONA DE ACCESO PÚBLICO (ZAP) - Perimeter Security"]
        WAF["🔒 WAF/IDS/IPS<br/>Reverse Proxy"]
        LBPublico["⚖️ Load Balancer<br/>Público"]
        Portal["🌐 Portal Web<br/>Frontend"]
        API_Publica["📡 API Pública<br/>REST/gRPC"]
    end
    
    subgraph OPERACIONES["🔐 ZONA DE OPERACIONES (OZ) - Business Logic"]
        ERP["📊 ERP Central<br/>Producción/Ventas/Compras"]
        IVR["📞 Sistema IVR<br/>Call Center"]
        HelpDesk["🆘 Help Desk<br/>Ticketing"]
        LB_OZ["⚖️ Load Balancer<br/>OZ"]
    end
    
    subgraph RESTRINGIDA["🔒 ZONA RESTRINGIDA (RZ) - Core Data"]
        AD["🔑 Active Directory<br/>Autenticación LDAP"]
        Correo["📧 Exchange<br/>Correo Corporativo"]
        BD_Pedidos["💾 BD: Pedidos<br/>PostgreSQL"]
        BD_Finanzas["💾 BD: Finanzas<br/>PostgreSQL"]
        LB_RZ["⚖️ Load Balancer<br/>RZ"]
    end
    
    subgraph ALTARESTRINCIDA["🔐🔐 ZONA ALTAMENTE RESTRINGIDA (HRZ) - Secrets"]
        Vault["🗝️ Vault: Secretos<br/>PKI, API Keys"]
        Backup["💿 Backup Inmutable<br/>WORM Storage"]
    end
    
    subgraph EXTRANET["🌉 ZONA EXTRANET (REZ) - Remote Access"]
        VPN["🔌 VPN Concentrador<br/>IKEv2 + 2FA"]
        PortalB2B["🤝 Portal B2B<br/>Partners"]
    end
    
    subgraph GESTION["🎮 ZONA GESTIÓN (MZ) - Monitoring & Admin"]
        SIEM["📡 SIEM<br/>ELK/Splunk"]
        NOC["👀 NOC Dashboard<br/>Prometheus/Grafana"]
        Bastion["🔐 Bastion Host<br/>Jump Server"]
        Logging["📋 Log Central<br/>Loki"]
    end
    
    subgraph OPERACIONALES["⚙️ SISTEMAS OPERACIONALES"]
        LMS["📚 LMS<br/>Moodle/Canvas"]
        CMS["📄 CMS<br/>WordPress/Drupal"]
    end
    
    subgraph ADMINISTRACION["🛠️ HERRAMIENTAS ADMINISTRATIVAS"]
        ConfigMgmt["🖥️ Config Mgmt<br/>Ansible/Terraform"]
        MDM["📱 MDM<br/>Intune"]
        Monitoring["📊 Monitoring<br/>Datadog"]
    end
    
    Usuarios -->|HTTPS/443| WAF
    WAF --> LBPublico
    LBPublico --> Portal
    Portal --> API_Publica
    
    API_Publica -->|REST| LB_OZ
    LB_OZ --> ERP
    LB_OZ --> IVR
    LB_OZ --> HelpDesk
    
    ERP -->|SQL| LB_RZ
    LB_RZ --> BD_Pedidos
    LB_RZ --> BD_Finanzas
    
    ERP -->|LDAP| LB_RZ
    LB_RZ --> AD
    
    Correo -->|Exchange DAG| LB_RZ
    
    ERP -->|Secretos encriptados| Vault
    Vault --> Backup
    
    VPN -->|2FA| REZ
    PortalB2B -->|Autenticado| REZ
    REZ -->|APIs seguras| LB_OZ
    
    ERP -->|Eventos/Logs| SIEM
    ERP -->|Métricas| NOC
    Bastion -->|Acceso admin| LB_RZ
    SIEM --> Logging
    
    LMS -->|Integración| Portal
    CMS -->|Contenido| Portal
    
    ConfigMgmt -->|IaC| ERP
    MDM -->|Políticas| AD
    Monitoring -->|APM| ERP
    
    style EXTERIOR fill:#ffebee,stroke:#c62828
    style PERIMETRO fill:#fff3e0,stroke:#ff9800,stroke-width:2px
    style OPERACIONES fill:#f0f4ff,stroke:#3f51b5,stroke-width:2px
    style RESTRINGIDA fill:#ffe6e6,stroke:#d32f2f,stroke-width:2px
    style ALTARESTRINCIDA fill:#cc0000,color:#fff,stroke-width:2px
    style EXTRANET fill:#e8f5e9,stroke:#388e3c,stroke-width:2px
    style GESTION fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style OPERACIONALES fill:#fce4ec,stroke:#c2185b,stroke-width:2px
    style ADMINISTRACION fill:#e0f2f1,stroke:#00796b,stroke-width:2px
```

---

## Tabla de Contenedores (Nivel 2)

| Zona | Contenedor | Tecnología | Propósito | Escalabilidad | Criticidad |
|------|-----------|-----------|----------|--------------|-----------|
| **ZAP** | WAF/IDS/IPS | Palo Alto / Fortinet | Inspección L7, DDoS protection | Activo/Pasivo | ⭐⭐⭐⭐⭐ |
| **ZAP** | Portal Web | React + Next.js | Frontend para clientes | Horizontal (K8s) | ⭐⭐⭐⭐ |
| **ZAP** | API Pública | Spring Boot / FastAPI | Backend REST para clientes | Horizontal (K8s) | ⭐⭐⭐⭐ |
| **OZ** | ERP | SAP, Oracle, or custom | Planificación de recursos | Vertical + sharding | ⭐⭐⭐⭐⭐ |
| **OZ** | IVR | Asterisk, Avaya | Call center automático | Horizontal | ⭐⭐⭐⭐ |
| **RZ** | Active Directory | Windows Server | Autenticación centralizada | 2 DCs (geo-redundant) | ⭐⭐⭐⭐⭐ |
| **RZ** | Exchange | Windows Server | Correo corporativo | DAG (2+ nodos) | ⭐⭐⭐⭐⭐ |
| **RZ** | BD Pedidos | PostgreSQL 14 | OLTP: órdenes, clientes | Hot standby + read replicas | ⭐⭐⭐⭐⭐ |
| **RZ** | BD Finanzas | PostgreSQL 14 | OLTP: contabilidad, tesorería | Hot standby + read replicas | ⭐⭐⭐⭐⭐ |
| **HRZ** | Vault | HashiCorp Vault | Gestión de secretos, PKI | Raft consensus | ⭐⭐⭐⭐⭐ |
| **HRZ** | Backup Inmutable | MinIO + WORM | Backups encriptados, auditable | Geo-redundante | ⭐⭐⭐⭐ |
| **REZ** | VPN Concentrador | IKEv2/IPSec (Strongswan) | Acceso remoto 3000 túneles | Horizontal (load balanced) | ⭐⭐⭐⭐⭐ |
| **MZ** | SIEM | ELK Stack (Elasticsearch, Logstash, Kibana) | Correlación de eventos, alertas | Cluster distribuidocompletado | ⭐⭐⭐⭐ |
| **MZ** | NOC Dashboard | Prometheus + Grafana | Monitoreo en tiempo real | Alta disponibilidad | ⭐⭐⭐⭐ |
| **MZ** | Bastion | Ubuntu + Hardened SSH | Jump server para administración | Mínimo (solo acceso) | ⭐⭐⭐⭐ |
| **MZ** | Log Central | Loki + promtail | Logs centralizados (no metrics) | Escalable | ⭐⭐⭐⭐ |

---

# NIVEL 3: COMPONENTS (Descomposición de Componentes)

Responde: **¿Cuáles son los componentes internos de cada contenedor importante?**

## **3.1 Componentes de la ZONA DE OPERACIONES (OZ) - ERP**

```mermaid
---
config:
  layout: elk
  look: neo
  theme: neo
---
graph
    subgraph ERP_Container["📊 ERP CENTRAL - Contenedor"]
        subgraph Produccion["🏭 MÓDULO PRODUCCIÓN"]
            MRP["MRP Planning<br/>Scheduling"]
            Linea["Línea Manager<br/>Shop Floor"]
            Trabajo["Work Orders<br/>Traceability"]
        end
        
        subgraph Ventas["💰 MÓDULO VENTAS"]
            Pedidos["Pedido Manager<br/>Order Entry"]
            Inventario["Inventory<br/>Stock Levels"]
            Facturacion["Facturación<br/>Invoice Gen"]
        end
        
        subgraph Compras["🛒 MÓDULO COMPRAS"]
            PO["PO Manager<br/>Purchase Orders"]
            Proveedores["Supplier Mgmt<br/>Evaluation"]
            Recepcion["Recepción<br/>Receiving"]
        end
        
        subgraph Finanzas["💳 MÓDULO FINANZAS"]
            Contabilidad["Contabilidad<br/>GL"]
            Tesoreria["Tesorería<br/>Pagos"]
            Presupuesto["Presupuesto<br/>Planning"]
        end
        
        subgraph RRHH["👥 MÓDULO RRHH"]
            Nomina["Nómina<br/>Sueldos"]
            Asistencia["Asistencia<br/>Control"]
            Desempeno["Desempeño<br/>Evaluaciones"]
        end
        
        subgraph INTEGRACION["🔗 CAPA DE INTEGRACIÓN"]
            Queue["Message Queue<br/>RabbitMQ/Kafka"]
            EventBus["Event Bus<br/>Pub/Sub"]
            Cache["Cache Layer<br/>Redis"]
            API_Internal["Internal APIs<br/>gRPC"]
        end
    end
    
    Produccion -.->|Eventos| INTEGRACION
    Ventas -.->|Eventos| INTEGRACION
    Compras -.->|Eventos| INTEGRACION
    Finanzas -.->|Eventos| INTEGRACION
    RRHH -.->|Eventos| INTEGRACION
    
    INTEGRACION -->|Pubsub| Queue
    Queue -->|Async| EventBus
    EventBus -->|Cache| Cache
    Cache -->|Sync| API_Internal
    
    style Produccion fill:#fff9c4,stroke:#f57f17,stroke-width:2px
    style Ventas fill:#a1887f,color:#fff,stroke-width:2px
    style Compras fill:#d7ccc8,stroke:#5d4037,stroke-width:2px
    style Finanzas fill:#b2dfdb,stroke:#00796b,stroke-width:2px
    style RRHH fill:#f8bbd0,stroke:#c2185b,stroke-width:2px
    style INTEGRACION fill:#e0f2f1,stroke:#004d40,stroke-width:2px
```

---

## **3.2 Componentes de la ZONA RESTRINGIDA (RZ) - Datos Críticos**

```mermaid
---
config:
  layout: elk
  look: neo
  theme: neo
---
graph
    subgraph RZ_Container["🔒 ZONA RESTRINGIDA - Contenedor"]
        subgraph AD_System["🔑 ACTIVE DIRECTORY"]
            DomainController["Domain Controller<br/>Windows Server 2022"]
            LDAP["LDAP Service<br/>Autenticación"]
            GPO["Group Policy<br/>Políticas"]
            DFS["DFS<br/>Replicación"]
        end
        
        subgraph CorreoSystem["📬 EXCHANGE CORPORATIVO"]
            Mailbox["Mailbox Server<br/>Buzones"]
            DAG["DAG (Cluster)<br/>High Availability"]
            Transport["Transport Service<br/>Enrutamiento"]
            Antimalware["Antimalware<br/>+ Anti-spam"]
        end
        
        subgraph DataLayer["💾 CAPA DE DATOS"]
            BD_OLTP["BD OLTP<br/>PostgreSQL 14"]
            BD_Replica["Replica (Standby)<br/>Hot Standby"]
            Indices["Índices y<br/>Particiones"]
            Snapshots["Snapshots<br/>Punto de recuperación"]
        end
        
        subgraph Seguridad["🔐 SEGURIDAD DE DATOS"]
            Encryption["Cifrado TDE<br/>Transparent Encryption"]
            Audit["Auditoría<br/>Query logs"]
            Firewall_DB["Firewall BD<br/>IP whitelist"]
            RowLevelSec["Row Level Security<br/>RBAC BD"]
        end
    end
    
    AD_System -->|Autenticación| CorreoSystem
    AD_System -->|Autenticación| DataLayer
    CorreoSystem -->|DAG| Transport
    DataLayer -->|Replica sincrónica| BD_Replica
    DataLayer -->|Protección| Seguridad
    
    style AD_System fill:#fff3e0,stroke:#e65100,stroke-width:2px
    style CorreoSystem fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style DataLayer fill:#ede7f6,stroke:#512da8,stroke-width:2px
    style Seguridad fill:#ffebee,stroke:#c62828,stroke-width:2px
```

---

## **3.3 Componentes de la ZONA DE GESTIÓN (MZ) - Monitoreo y Seguridad**

```mermaid
---
config:
  layout: elk
  look: neo
  theme: neo
---
graph
    subgraph MZ_Container["🎮 ZONA DE GESTIÓN - Contenedor"]
        subgraph SIEM_System["📡 SIEM - Correlación de Eventos"]
            Logstash["Logstash<br/>Log Ingestion"]
            Elasticsearch["Elasticsearch<br/>Full-text Search"]
            Kibana["Kibana<br/>Visualization"]
            Alertas["Alertas<br/>Rules Engine"]
        end
        
        subgraph Monitoreo["📊 MONITOREO NOC"]
            Prometheus["Prometheus<br/>Metrics Scraper"]
            Grafana["Grafana<br/>Dashboards"]
            AlertManager["AlertManager<br/>Paging"]
        end
        
        subgraph BastionSystem["🔐 BASTION & ACCESO"]
            BastionHost["Bastion Host<br/>Ubuntu LTS"]
            SessionRecording["Session Recording<br/>Auditado"]
        end
        
        subgraph LogCentral["📋 LOGS CENTRALIZADOS"]
            Loki["Loki<br/>Log Aggregation"]
            Promtail["Promtail<br/>Log Shipper"]
        end
    end
    
    SIEM_System -->|Logs| Logstash
    Logstash -->|Index| Elasticsearch
    Elasticsearch -->|Query| Kibana
    Kibana -->|Reglas| Alertas
    
    Monitoreo -->|Scrape| Prometheus
    Prometheus -->|Datos| Grafana
    Grafana -->|Triggers| AlertManager
    
    LogCentral -->|Ingest| Loki
    Loki -->|Tail| Promtail
    BastionHost -->|SSH audit| SessionRecording
    
    style SIEM_System fill:#e0f2f1,stroke:#004d40,stroke-width:2px
    style Monitoreo fill:#f0f4c3,stroke:#f57f17,stroke-width:2px
    style BastionSystem fill:#fce4ec,stroke:#ad1457,stroke-width:2px
    style LogCentral fill:#e8eaf6,stroke:#3949ab,stroke-width:2px
```

---

## **3.4 Componentes de la ZONA DE SEGURIDAD PERIMETRAL (ZAP)**

```mermaid
---
config:
  layout: elk
  look: neo
  theme: neo
---
graph
    subgraph ZAP_Container["🛡️ ZONA ACCESO PÚBLICO - Contenedor"]
        subgraph EdgeSecurity["🔒 SEGURIDAD DE BORDE"]
            AntiDDoS["Anti-DDoS<br/>Rate limiting"]
            GeoBlocking["Geo-blocking<br/>IP filtering"]
            TLS_Termination["TLS Termination<br/>Offload"]
            ReverseProxy["Reverse Proxy<br/>Routing"]
        end
        
        subgraph WAF_System["🔐 WAF & IDS/IPS"]
            SQLi["SQL Injection<br/>Detection"]
            XSS["XSS/CSRF<br/>Protection"]
            RateLimit["Rate Limiting<br/>Per IP"]
            PatternMatch["Pattern Matching<br/>Signature-based"]
            Anomaly["Anomaly Detection<br/>ML-based"]
        end
        
        subgraph LoadBalancing["⚖️ LOAD BALANCING"]
            LB["Load Balancer<br/>HAProxy/F5"]
            HealthCheck["Health Check<br/>Probes"]
            SessionAffinity["Session Affinity<br/>Sticky"]
            Failover["Failover Logic<br/>Activo/Pasivo"]
        end
        
        subgraph APIGateway["🚪 API GATEWAY"]
            Auth["Autenticación<br/>OAuth2/JWT"]
            RateQuota["Rate Quota<br/>API limits"]
            Versioning["Versioning<br/>API v1/v2"]
            Logging["Logging API<br/>Request/Response"]
        end
    end
    
    EdgeSecurity -->|Tráfico| GeoBlocking
    GeoBlocking -->|HTTPS| TLS_Termination
    TLS_Termination -->|Inspección| ReverseProxy
    
    ReverseProxy -->|Validación| WAF_System
    WAF_System -->|Tráfico limpio| LoadBalancing
    LoadBalancing -->|Distribución| APIGateway
    
    style EdgeSecurity fill:#ffebee,stroke:#c62828,stroke-width:2px
    style WAF_System fill:#fff3e0,stroke:#e65100,stroke-width:2px
    style LoadBalancing fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style APIGateway fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```
