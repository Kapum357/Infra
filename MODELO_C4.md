# Modelo C4 - Arquitectura de Sistemas de TI
## Crustáceo y Asociados - Hackathon PhishNoMore Inc.

---

## Introducción al Modelo C4

El **Modelo C4** es un enfoque jerárquico de 4 niveles para visualizar arquitectura de software:

| Nivel | Nombre | Zoom | Audiencia |
|-------|--------|------|-----------|
| **1** | **Context** | 🔴 Macro | Ejecutivos, stakeholders |
| **2** | **Containers** | 🟠 Alto nivel | Arquitectos, líderes técnicos |
| **3** | **Components** | 🟡 Detallado | Desarrolladores senior |
| **4** | **Code** | 🟢 Granular | Desarrolladores |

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
| **OZ** | Help Desk | ServiceNow, Jira | Gestión de tickets | Horizontal | ⭐⭐⭐ |
| **RZ** | Active Directory | Windows Server | Autenticación centralizada | 2 DCs (geo-redundant) | ⭐⭐⭐⭐⭐ |
| **RZ** | Exchange | Windows Server | Correo corporativo | DAG (2+ nodos) | ⭐⭐⭐⭐⭐ |
| **RZ** | BD Pedidos | PostgreSQL 14 | OLTP: órdenes, clientes | Hot standby + read replicas | ⭐⭐⭐⭐⭐ |
| **RZ** | BD Finanzas | PostgreSQL 14 | OLTP: contabilidad, tesorería | Hot standby + read replicas | ⭐⭐⭐⭐⭐ |
| **HRZ** | Vault | HashiCorp Vault | Gestión de secretos, PKI | Raft consensus | ⭐⭐⭐⭐⭐ |
| **HRZ** | Backup Inmutable | MinIO + WORM | Backups encriptados, auditable | Geo-redundante | ⭐⭐⭐⭐ |
| **REZ** | VPN Concentrador | IKEv2/IPSec (Strongswan) | Acceso remoto 3000 túneles | Horizontal (load balanced) | ⭐⭐⭐⭐⭐ |
| **REZ** | Portal B2B | Django / FastAPI | APIs para proveedores | Horizontal | ⭐⭐⭐ |
| **MZ** | SIEM | ELK Stack (Elasticsearch, Logstash, Kibana) | Correlación de eventos, alertas | Cluster distribuidocompletado | ⭐⭐⭐⭐ |
| **MZ** | NOC Dashboard | Prometheus + Grafana | Monitoreo en tiempo real | Alta disponibilidad | ⭐⭐⭐⭐ |
| **MZ** | Bastion | Ubuntu + Hardened SSH | Jump server para administración | Mínimo (solo acceso) | ⭐⭐⭐⭐ |
| **MZ** | Log Central | Loki + promtail | Logs centralizados (no metrics) | Escalable | ⭐⭐⭐⭐ |

---

# NIVEL 3: COMPONENTS (Descomposición de Componentes)

Responde: **¿Cuáles son los componentes internos de cada contenedor importante?**

### **3.1 Componentes de la ZONA DE OPERACIONES (OZ) - ERP**

```mermaid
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

### **3.2 Componentes de la ZONA RESTRINGIDA (RZ) - Datos Críticos**

```mermaid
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

### **3.3 Componentes de la ZONA DE GESTIÓN (MZ) - Monitoreo y Seguridad**

```mermaid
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
            Thresholds["Thresholds<br/>SLA"]
        end
        
        subgraph BastionSystem["🔐 BASTION & ACCESO"]
            BastionHost["Bastion Host<br/>Ubuntu LTS"]
            SSHKeys["SSH Keys Mgmt<br/>PKI"]
            SessionRecording["Session Recording<br/>Auditado"]
            MFA_Local["MFA Local<br/>TOTP"]
        end
        
        subgraph LogCentral["📋 LOGS CENTRALIZADOS"]
            Loki["Loki<br/>Log Aggregation"]
            Promtail["Promtail<br/>Log Shipper"]
            Retention["Retention Policy<br/>WORM"]
            Compliance["Compliance Archival<br/>S3 Glacier"]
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

### **3.4 Componentes de la ZONA DE SEGURIDAD PERIMETRAL (ZAP)**

```mermaid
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

---

# NIVEL 4: CODE (Detalles de Implementación e Integración)

## Descripción
Responde: **¿Cuáles son los servicios, APIs, y patrones específicos de integración?**

### **4.1 Servicios Críticos y APIs**

```yaml
SERVICIOS INTERNOS (Microservicios - OZ):

1. user-service
   - Endpoint: POST /api/v1/auth/login
   - Auth: AD LDAP
   - Response: JWT Token (15 min)
   - Logs: SIEM

2. order-service
   - Endpoint: POST /api/v1/orders
   - Auth: JWT + RBAC
   - Database: BD Pedidos (RZ)
   - Eventos: Kafka topic "orders.created"
   - Logs: ELK SIEM

3. inventory-service
   - Endpoint: GET /api/v1/inventory/{product_id}
   - Cache: Redis (TTL 5 min)
   - Response: Stock + reservas
   - Fallback: BD replica (lectura)

4. ivr-service
   - Endpoint: WebRTC + SIP
   - Auth: Internal PKI
   - Recording: Encriptado en RZ
   - Logs: SIEM + CDR (Call Detail Record)

5. notification-service
   - Email: SMTP a Exchange (RZ)
   - SMS: Gateway externo (REZ)
   - Push: Firebase Cloud Messaging
   - Queue: RabbitMQ con retry

6. report-service
   - BI: Dashboards Tableau/Power BI
   - Datos: PostgreSQL archivos parquet
   - Acceso: AD + RBAC
   - Exportación: Cifrada, auditada

SERVICIOS EXTERNOS (Third-party integrations):

1. Payment Gateway (Stripe/PayU)
   - Endpoint: https://api.stripe.com/v1/payments
   - Tokenización: PCI compliance
   - Webhook: Firmado con HMAC
   - Logs: SIEM + compliance archive

2. Shipping Provider (DHL/FedEx)
   - Endpoint: SFTP + XML EDI
   - Certificado: Mutuo TLS
   - Schedule: Cron job cada 15 min
   - Retry: Exponential backoff

3. Weather Service (OpenWeatherMap)
   - Endpoint: GET /data/2.5/weather
   - APIKey: En Vault (HRZ)
   - Fallback: Cache ingrese 24h
   - Rate limit: 1000 reqs/día
```

---

### **4.2 Patrón de Integración: Usuario Realiza Pedido**

```yaml
FLUJO TÉCNICO COMPLETO:

1️⃣ Cliente accede portal (ZAP)
   HTTP GET https://crustaceo.com/portal
   → WAF valida (Anti-DDoS, SQLi check)
   → TLS 1.3 termination en LB
   → JWT token validación

2️⃣ Usuario se autentica
   POST /api/v1/auth/login
   {
     "username": "emp123@crustaceo.corp",
     "password": "P@ssw0rd!123",
     "mfa_code": "654321"
   }
   → AD LDAP bind
   → MFA check (TOTP)
   → JWT generado (RS256, HMAC-SHA256)
   → SIEM log: "login_success" (success=true, user=emp123, ts=2026-02-17T10:30:00Z)

3️⃣ Usuario crea pedido
   POST /api/v1/orders
   Headers: Authorization: Bearer <JWT>
   {
     "customer_id": "CUST-5432",
     "items": [
       { "product_id": "PROD-001", "qty": 100 }
     ],
     "delivery_date": "2026-02-28"
   }
   
   → API Gateway valida JWT
   → order-service recibe
   → BD: INSERT. órdenes (cifrado TDE)
   → Kafka: Publica "orders.created"
     {
       "order_id": "ORD-123456",
       "customer_id": "CUST-5432",
       "status": "pending",
       "timestamp": "2026-02-17T10:30:30Z"
     }
   → inventory-service consume evento
     → Reserva stock
     → Actualiza Redis cache
   → notification-service consume evento
     → Email a cliente (SMTP → Exchange RZ, encriptado)
     → SMS a vendedor asignado (Gateway externo)
   → SIEM log: "order_created" (order_id=ORD-123456, user=emp123, amount=5000)

4️⃣ Reporte generado automáticamente
   Cron job cada hora
   → report-service
   → Query: SELECT * FROM pedidos WHERE fecha >= hoy
   → Genera Parquet file
   → Sube a S3 (Vault keys para encriptación)
   → Notifica a supervisor vía email
   → SIEM log: "report_generated" (user=system, file_size=15MB, duration=45s)

5️⃣ Monitoreo en tiempo real
   Prometheus scrape cada 30 seg:
   - api_requests_total{endpoint="/orders", status="200"} = 523
   - api_latency_p95{endpoint="/orders"} = 145ms
   - db_connections_active = 47
   
   Grafana dashboard muestra:
   - Availability: 99.97%
   - Error rate: 0.03%
   - Latency: 145ms (P95)
   
   Si latency P95 > 500ms:
   → Alertas trigger
   → AlertManager llamada a on-call
   → Escalada: Slack → PagerDuty

6️⃣ Auditoría centralizada
   SIEM Elasticsearch retiene:
   - Todos los logs por 1 año
   - Eventos críticos por 2 años
   - Índices diarios (shard rotation)
   - Querys disponibles vía Kibana
   
   Compliance check:
   - ¿Quién accedió dato X?
   - ¿En qué horario?
   - ¿Desde qué IP?
   - ¿Qué cambios realizó?
   - → Auditoría forense
```

---

### **4.3 Patrón de Integración: Vendedor Remoto Accede VPN**

```yaml
FLUJO TÉCNICO - VPN + 2FA:

1️⃣ Vendedor inicia conexión VPN (desde campo)
   Cliente: strongSwan (Linux) / Windows RRAS
   Servidor: Strongswan IKEv2 + ModeCfg
   
   Parámetros:
   - Protocolo: IKEv2/IPSec
   - Cifrado: AES-256-GCM
   - Integridad: SHA-384
   - DPD (Dead Peer Detection): 30 seg
   - Reauthenticación: cada 8 horas

2️⃣ Phase 1: IKE SA Establishment
   Cliente → Servidor
   {
     "initiator": true,
     "spi": "0x1234567890abcdef",
     "proposal": {
       "encr": "AES-256-GCM",
       "integ": "SHA-384",
       "dh": "DH19" (Curve25519)
     }
   }

3️⃣ Phase 2: IPSec SA + Authentication
   Cliente envía:
   {
     "username": "vend_remoto@crustaceo.corp",
     "password": "P@ssw0rd!456"
   }
   
   Servidor valida:
   → LDAP bind a AD (RZ)
   → Contra hash bcrypt
   → Éxito → Next step: 2FA

4️⃣ 2FA - One Time Password
   Servidor envía:
   "Ingrese código de 6 dígitos de su app autenticadora"
   
   Cliente: Google Authenticator / Authy
   {
     "otp": "654321"
   }
   
   Servidor verifica:
   → TOTP generado localmente
   → Ventana de 30 seg (+/- 1 ventana)
   → Éxito → IPSec SA activado

5️⃣ Tunnel Establecido
   Cliente IP: 10.50.100.50 (asignada por servidor)
   Routes pushed by server:
   - 10.20.0.0/16 (Zona OZ) → via VPN
   - 10.10.0.0/16 (VLAN 10 - VoIP) → BLOQUEADO
   
   Kill switch configurado:
   - Si VPN desconecta → iptables drop all
   - Solo la app VPN puede comunicar
   - Previene data leak

6️⃣ Monitoreo VPN
   SIEM log:
   {
     "event_type": "vpn_connect",
     "user": "vend_remoto",
     "source_ip": "203.0.113.50",
     "vpn_server": "vpn-1.crustaceo.corp",
     "tunnel_cipher": "AES-256-GCM",
     "mfa_status": "verified",
     "timestamp": "2026-02-17T10:30:00Z",
     "session_duration": "4h 23m"
   }
   
   Si anomalía:
   - Login from unusual country?
   - Múltiples VPN connections?
   - Actividad sospechosa?
   → Alerta → Cierre de sesión + investigación
```

---

### **4.4 Flujo de Logs y Correlación SIEM**

```yaml
ARQUITECTURA DE LOGS - ELK Stack:

Fuentes de Logs (Múltiples):

┌─ FIREWALL
│  └─ Syslog → Logstash:5140 (UDP)
│     Eventos: acepta/rechaza, DDoS detected, IPS alert
│     Campo clave: source_ip, dest_ip, protocol, rule_id, action

├─ SERVIDORES WINDOWS (Application, Security)
│  └─ Winlogbeat → Logstash:5000 (TCP)
│     Eventos: logon, object_access, privilege_use, policy_change
│     Campo clave: user, computer, event_id, timestamp

├─ APLICACIONES (ERP, IVR, Help Desk)
│  └─ Filebeat (JSON logs) → Logstash:5001
│     Eventos: HTTP requests, DB queries, API calls, errors
│     Campo clave: service, level, message, trace_id, duration_ms

├─ BASES DE DATOS (PostgreSQL, MySQL)
│  └─ pgaudit / MySQL audit → Logstash:5002
│     Eventos: SELECT, INSERT, UPDATE, DELETE, schema changes
│     Campo clave: query, user, database, table, rows_affected

├─ VPN CONCENTRADOR
│  └─ Syslog → Logstash:5003
│     Eventos: connect, disconnect, auth_success, auth_fail
│     Campo clave: user, source_ip, tunnel_id, bytes_transferred

├─ CORREO (Exchange)
│  └─ Message Tracking Logs → Logstash:5004
│     Eventos: HT_RECEIVE, HT_SEND, HT_DELIVER, blocked
│     Campo clave: sender, recipient, message_id, size, action

└─ CONTAINERS / Kubernetes
   └─ Promtail → Loki + Elasticsearch
      Eventos: deployment, pod, container logs
      Campo clave: namespace, pod_name, container, level, message

PROCESAMIENTO EN LOGSTASH:

input {
  udp { port => 5140 tag => "firewall" }
  tcp { port => 5000 tag => "windows" }
  tcp { port => 5001 tag => "applications" }
}

filter {
  # Parsing JSON from apps
  if [type] == "json" { json { source => "message" } }
  
  # Parsing Syslog
  if [tag] == "firewall" { 
    grok { match => { message => "%{FIREWALL_PATTERN}" } }
  }
  
  # Enriquecimiento: agregar info de AD
  if [user] exists {
    elasticsearch {
      hosts => ["elasticsearch:9200"]
      query => "user.keyword:%{user}"
      fields => { "department" => "dept" "manager" => "mgr" }
    }
  }
  
  # Normalización de timestamps
  date { match => ["timestamp", "ISO8601"] }
}

output {
  elasticsearch {
    hosts => ["elasticsearch:9200"]
    index => "logs-%{+YYYY.MM.dd}"
  }
}

CORRELACIÓN EN KIBANA:

1. Detectar Fuerza Bruta:
   Kibana Query:
   event_type: "auth_failure" AND user: "admin*"
   → Agregate: cardinality de source_ip, time_range: last 5 min
   → Si > 5 fuentes diferentes → Alerta (posible ataque)

2. Detectar Exfiltración de Datos:
   Elasticsearch Watcher:
   POST /_watcher/watch/exfil_detect
   {
     "trigger": { "schedule": { "interval": "1m" } },
     "input": {
       "search": {
         "request": {
           "query": "query_type: SELECT AND rows_returned > 10000 AND user != system"
         }
       }
     },
     "condition": { "compare": { "ctx.payload.hits.total.value": { "gt": 5 } } },
     "actions": {
       "incident_create": { "webhook": { "url": "https://incident.corp/api/create" } }
     }
   }

3. Timeline Analytics (Forense Post-Incidente):
   Kibana →Descubrimiento → Timeline Builder
   
   Investigador busca:
   "Todos los accesos de usuario XYZ entre 14:00 y 15:30 el 2026-02-16"
   
   Resultados:
   14:02:15 - Login (IP: 203.0.113.50, MFA: success)
   14:03:22 - DB query: SELECT * FROM financials (50MB)
   14:05:10 - File transfer: "datos_confidenciales.zip" → USB device
   14:05:45 - Logout
   
   → Evidencia clara de exfiltración
   → Incidente escalado a Investigación Forense
```

---

### **4.5 Patrón de Integración: Active Directory + Políticas GPO**

```yaml
ARQUITECTURA DE AUTENTICACIÓN CENTRAL:

AD FOREST: crustaceo.corp
├── Domain: crustaceo.corp (padre)
├── Subdomain 1: produccion.crustaceo.corp
├── Subdomain 2: ventas.crustaceo.corp
└── Subdomain 3: finanzas.crustaceo.corp

DOMAIN CONTROLLERS:
├── DC1 (Villeta, Datacenter 1) - Primario
│  └─ FSMO Roles: Todos (PDC Emulator, RID Master, etc.)
└── DC2 (30km away, Datacenter 2) - Secundario
   └─ FSMO Roles: None (solo read replica)
   
Replicación: Cada 15 minutos (pull replication)

USERS & GROUPS:

├── OU: Empleados
│  ├── Operarios (500 usuarios)
│  │  └─ GroupPolicy: "OP_Base"
│  │     - Acceso a VLAN 20 solamente
│  │     - Bloquear: CMD, PowerShell, Control Panel
│  │     - Pantalla de bloqueo: "Propiedad de Crustáceo"
│  ├── Supervisores (50 usuarios)
│  │  └─ GroupPolicy: "SUP_Base"
│  │     - Acceso a VLAN 20 + VLAN 40 (Admin)
│  │     - Permitir: CMD, pero logs auditados
│  │     - Restricción: No instalar software
│  └── Administrativos (100 usuarios)
│     └─ GroupPolicy: "ADM_Base"
│        - Acceso a VLAN 40
│        - Permitir: Control Panel
│        
├── OU: Soporte TI
│  ├── Helpdesk Tier 1 (20 usuarios)
│  │  └─ GroupPolicy: "TI_T1"
│  │     - Local admin en: PC soporte
│  │     - Acceso restringido al password reset
│  ├── Helpdesk Tier 2 (10 usuarios)
│  │  └─ GroupPolicy: "TI_T2"
│  │     - Local admin en: Múltiples PCs
│  │     - Acceso a: Cambio de permisos, instalación de software
│  └── Arquitectura (3 usuarios)
│     └─ GroupPolicy: "TI_ARCH"
│        - Enterprise Admin rights (restringido)
│        - Acceso a Bastion con MFA
│        - Auditoría de TODAS las acciones
│
└── OU: Vendedores Remotos
   └─ GroupPolicy: "VEN_Remote"
      - Acceso: Solo VPN + Portal web
      - Bloquear: Local admin
      - Screen lock: 15 min inactividad
      - Antivirus mandatorio

POLÍTICAS GPO DETALLADAS:

1. Password Policy
   Comando: gppedit.msc → Computer Config → Windows Settings → 
            Security Settings → Account Policies → Password Policy
   
   Configuración:
   - Minimum password length: 10 caracteres
   - Password must meet complexity requirements: Enabled
     (Mayúscula + minúscula + número + símbolo)
   - Maximum password age: 90 días
   - Minimum password age: 1 día (evita cycling)
   - Password history: 5 (no se pueden repetir últimas 5)
   
   LDAP Attribute: pwdMaxAge = 7776000 (90 días en 100-nanosecond intervals)

2. Account Lockout Policy
   - Account lockout duration: 30 minutos
   - Account lockout threshold: 3 intentos fallidos
   - Reset account lockout counter after: 15 minutos
   
   Implicación:
   - Intento 1 fallido: Se acepta
   - Intento 2 fallido: Se acepta
   - Intento 3 fallido: BLOQUEADO
   - Después de 15 min sin intentos: Contador reset
   - Cuenta bloqueada por 30 min (solo admin puede desbloquear)

3. Restricción de Software
   Ruta: Computer Config → Policies → Windows Settings → 
         Application Control Policies → AppLocker
   
   Reglas:
   - PERMITIR: C:\Program Files\Microsoft\*
   - PERMITIR: C:\Program Files (x86)\Internet Explorer\*
   - DENEGAR: C:\Hashcat\*
   - DENEGAR: C:\Tools\password-crack-pro\*
   - DENEGAR: *.exe de USB Drive (desabilitar USB)
   
   Auditoría: Todos los intentos de ejecución → SIEM

4. Mapeo de Unidades de Red
   Script de logon (login.bat):
   
   @echo off
   REM Mapear unidades según grupo
   IF /I "%USERNAME%"=="operarios" (
     NET USE Z: \\fileserver\operarios_shared /persistent:yes
   )
   IF /I "%USERNAME%"=="supervisores" (
     NET USE Y: \\fileserver\supervisores_shared /persistent:yes
     NET USE Z: \\fileserver\operarios_shared /persistent:yes
   )
   REM Registrar acceso en SIEM
   powershell -Command "Send-SIEMEvent -User %USERNAME% -Action 'logon' -Workstation %COMPUTERNAME%"

5. Auditoría de Cambios
   Ruta: Computer Config → Policies → Windows Settings → 
         Security Settings → Advanced Audit Policy Configuration
   
   Auditoría Global:
   - Logon/Logoff: Success + Failure
   - Object Access: Success + Failure (archivos críticos)
   - Privilege Use: Success + Failure (comando administrativo)
   - Policy Change: Success (cambios en GPO)
   
   Destino: Windows Event Log → Forwarded Events → SIEM Logstash

DHCP & IP Address Management:

VLAN 10 (VoIP): 10.10.0.0/24
├─ DHCP range: 10.10.1.0 - 10.10.1.200
├─ Gateway: 10.10.0.1 (Firewall)
└─ DNS: 10.20.0.250, 10.20.0.251 (AD DNS servers)

VLAN 20 (Datos corporativos): 10.20.0.0/23
├─ DHCP range: 10.20.1.0 - 10.20.1.254
├─ Gateway: 10.20.0.1 (Firewall)
├─ DNS: 10.20.0.250, 10.20.0.251
└─ Domain search: crustaceo.corp, produccion.crustaceo.corp

VLAN 30 (Vigilancia): 10.30.0.0/24
├─ DHCP range: 10.30.1.0 - 10.30.1.200
├─ Gateway: 10.30.0.1 (Firewall)
└─ DNS: 10.30.0.250 (Standalone DNS para CCTV)

RESOLUCIÓN DE NOMBRES (DNS):

Registro A (Servicios internos):
activedirectory.crustaceo.corp   A  10.20.0.250
exchange.crustaceo.corp          A  10.20.0.251
erp.crustaceo.corp               A  10.20.1.10
ivr.crustaceo.corp               A  10.20.1.11
helpdesk.crustaceo.corp          A  10.20.1.12
vault.crustaceo.corp             A  10.40.0.100

Registro SRV (Servicios Kerberos/LDAP):
_kerberos._tcp.crustaceo.corp    SRV 0 0 88 activedirectory.crustaceo.corp
_ldap._tcp.crustaceo.corp        SRV 0 0 389 activedirectory.crustaceo.corp

KERBEROS AUTHENTICATION FLOW:

Cliente (usuario@crustaceo.corp) accede a recurso (\\fileserver\pedidos):

1. Inicial Authentication (AS - Authentication Service)
   Cliente → KDC (DC1):
   {
     "client": "usuario@CRUSTACEO.CORP",
     "server": "krbtgt/CRUSTACEO.CORP@CRUSTACEO.CORP"
   }
   KDC → Cliente:
   {
     "ticket": TGT (Ticket Granting Ticket) encriptado,
     "session_key": SK
   }
   
   TGT válido por: 10 horas (default)

2. Ticket Request (TGS - Ticket Granting Service)
   Cliente → KDC:
   {
     "tgt": TGT,
     "service": "cifs/fileserver.crustaceo.corp@CRUSTACEO.CORP"
   }
   KDC → Cliente:
   {
     "service_ticket": ST encriptado
   }

3. Service Authentication (AP - Application Protocol)
   Cliente → FileServer:
   {
     "service_ticket": ST
   }
   FileServer valida ST con KDC
   FileServer → Cliente:
   "Acceso otorgado a \\fileserver\pedidos"
   
   Logs registrados:
   - SIEM: "kerberos_auth", user="usuario", service="cifs", status="success"
```

---

## ✅ Validacion Requisitos Cubiertos por Nivel C4

| Requisito | Level 1 | Level 2 | Level 3 | Level 4 |
|-----------|---------|---------|---------|---------|
| RED-01 (7 Zonas) | ✅ Overview | ✅ Zonas como contenedores | ✅ Componentes por zona | ✅ APIs/Firewall rules |
| RED-02 (VLAN) | ✅ Segregación | ✅ Tráfico entre zonas | ✅ VLAN tagging | ✅ DHCP/DNS/Kerberos |
| RED-03 (VPN 3000) | ✅ Acceso remoto | ✅ REZ contenedor | ✅ VPN + 2FA | ✅ IKEv2 tunnel setup |
| SEC-01 (AD) | ✅ Central auth | ✅ RZ contenedor | ✅ DC + LDAP | ✅ Kerberos flow |
| SEC-02 (Web Filter) | ✅ User segurity | ✅ ZAP WAF | ✅ URL filtering rules | ✅ Proxy transparent |
| COM-01 (ERP) | ✅ Business | ✅ OZ ERP | ✅ 5 módulos | ✅ Microservicios |
| COM-02 (IVR) | ✅ Communication | ✅ OZ IVR | ✅ Call routing | ✅ SIP + WebRTC |
| COM-03 (Correo) | ✅ Communication | ✅ RZ Exchange | ✅ DAG + transport | ✅ SMTP/MAPI |
| COM-04 (Help Desk) | ✅ Business | ✅ OZ ticketing | ✅ Ticket workflow | ✅ API integrations |
| OP-01 (LMS) | ✅ Learning | ✅ Nube pública | ✅ Course modules | ✅ OAuth2 + SCORM |
| OP-02 (CMS) | ✅ Content | ✅ Nube pública | ✅ Content types | ✅ WordPress themes |
| ADM-01 (SO) | ✅ Infrastructure | ✅ Múltiples containers | ✅ Windows/Linux | ✅ Kernel configs |
| ADM-02 (Dual-use) | ✅ Security | ✅ ZAP WAF + endpoint | ✅ AppLocker rules | ✅ Whitelist enforcement |
| ADM-03 (Remote Mgmt) | ✅ Administration | ✅ MZ contenedor | ✅ Config Mgmt | ✅ Ansible playbooks |
| ADM-04 (Logs) | ✅ Auditable | ✅ MZ SIEM | ✅ Logstash + Elasticsearch | ✅ Kibana queries |
| ADM-05 (Monitoring) | ✅ Observable | ✅ MZ NOC | ✅ Prometheus + Grafana | ✅ Alert rules |

---

## Conclusiones del Modelo C4

✅ **Level 1**: Define qué es el sistema y sus actores (ejecutivos entienden)  
✅ **Level 2**: Muestra arquitectura de zonas y contenedores principales (arquitectos diseñan)  
✅ **Level 3**: Proporciona detalles de componentes internos (desarrolladores implementan)  
✅ **Level 4**: Especifica APIs, flujos de datos, y detalles técnicos (debugging y mantenimiento)

Este modelo C4 es **escalable, comunicable, y auditable**, permitiendo que diferentes stakeholders entiendan la arquitectura desde su nivel de detalle requerido.
