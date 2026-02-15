# Diagrama de Flujo de Datos (DFD) - Arquitectura Integral de TI
## Crustáceo y Asociados - Solución Hackathon PhishNoMore Inc.

---

## Diagrama de Flujo de Datos - Nivel 0 (Context Diagram)

```mermaid
---
config:
  look: neo
  theme: neo
---
graph
    Users["👥 Usuarios Externos<br/>(Clientes, Vendedores,<br/>Socios)"]
    Employees["👨‍💼 Empleados Internos<br/>(10,000 personas)"]
    Internet["☁️ Internet Público"]
    Datacenters["🏢 Datacenters Privados<br/>(Dos ubicaciones)"]
    
    Users -->|Acceso VPN 2FA<br/>3000 túneles| Datacenters
    Employees -->|LAN Segmentada<br/>MFA + VLAN| Datacenters
    Internet -->|HTTPS/443<br/>WAF/Anti-DDoS| Datacenters
    Datacenters -->|Respuesta de<br/>Servicios| Users
    Datacenters -->|Respuesta de<br/>Servicios| Employees
    
    style Datacenters fill:#0047AB,color:#fff
    style Internet fill:#ff6b6b,color:#fff
    style Users fill:#51cf66,color:#fff
    style Employees fill:#FFB81C,color:#000
```

---

## Diagrama de Flujo de Datos - Nivel 1 (Zonas de Seguridad)

```mermaid
---
config:
  look: neo
  theme: neo
---
graph LR
    Internet["🌐 Zona Pública<br/>(PZ)"]
    
    subgraph Datacenter ["INFRAESTRUCTURA INTERNA - NUBE PRIVADA"]
        subgraph ZAP ["🔓 ZONA ACCESO PÚBLICO (ZAP)"]
            WAF["🛡️ WAF/IDS/IPS<br/>Reverse Proxy"]
            DomPublico["🌐 Portal Web<br/>API Pública"]
            Webmail["📧 Webmail"]
        end
        
        subgraph OZ ["🔐 ZONA OPERACIONES (OZ)"]
            ERP["📊 ERP<br/>Producción/Ventas"]
            IVR["📞 IVR<br/>Call Center"]
            HelpDesk["🆘 Help Desk<br/>Ticketing"]
        end
        
        subgraph RZ ["🔒 ZONA RESTRINGIDA (RZ)"]
            AD["🔑 Active Directory<br/>Autenticación"]
            CorreoInternal["📬 Correo Corporativo"]
            BDCRITICAL["💾 BD Crítica<br/>Pedidos/Finanzas"]
        end
        
        subgraph HRZ ["🔐🔐 ZONA ALTAMENTE RESTRINGIDA (HRZ)"]
            Bóveda["🗝️ Bóveda de Secretos<br/>PKI/Certificados"]
            BackupImmutable["💿 Backups Inmutables"]
        end
        
        subgraph REZ ["🌉 ZONA EXTRANET RESTRINGIDA (REZ)"]
            VPNConc["🔌 Concentrador VPN<br/>2FA/3000 túneles"]
            PortalB2B["🤝 Portal B2B<br/>Proveedores"]
        end
        
        subgraph MZ ["🎮 ZONA GESTIÓN/MONITOREO (MZ)"]
            SIEM["📡 SIEM<br/>Correlación de eventos"]
            NOC["👀 NOC<br/>Monitoreo 24/7"]
            Logging["📋 Logs Centralizados<br/>Auditoría"]
            Bastion["🔐 Bastion/Jump Server<br/>Acceso Administrativo"]
        end
        
        subgraph OPS ["⚙️ SISTEMAS OPERACIONALES"]
            LMS["📚 LMS<br/>Capacitación"]
            CMS["📄 CMS<br/>Gestión Contenidos"]
        end
        
        subgraph ADMIN ["🛠️ SISTEMAS ADMINISTRATIVOS"]
            GestRemota["🖥️ Gestión Remota<br/>Dispositivos"]
            ControlSoftware["⚖️ Control Software<br/>Prohibición Dual-use"]
            MonitoreoTI["📊 Monitoreo TI<br/>Métricas/Recursos"]
        end
    end
    
    Internet -->|HTTPS/443<br/>Filtrado Anti-DDoS| WAF
    WAF -->|Tráfico legítimo| DomPublico
    WAF -->|Tráfico legítimo| Webmail
    
    DomPublico -->|APIs limitadas<br/>Zona de tránsito| OZ
    Webmail -->|Conexión autenticada| RZ
    
    OZ -->|Consultas BD<br/>Datos necesarios| RZ
    OZ -->|Solicitudes datos<br/>Lectura controlada| HRZ
    
    RZ -->|Autenticación<br/>Políticas GPO| OZ
    RZ -->|Cifrado| HRZ
    
    HRZ -->|Telemetría segura| MZ
    
    REZ -->|APIs autorizadas<br/>Sin acceso a RZ/HRZ| OZ
    VPNConc -->|Túneles cifrados<br/>2FA| REZ
    
    MZ -->|Gestión y Monitoreo| ZAP
    MZ -->|Gestión y Monitoreo| OZ
    MZ -->|Gestión y Monitoreo| RZ
    MZ -->|Acceso restringido<br/>con MFA| HRZ
    
    LMS -->|Integración con<br/>plataforma educativa| OZ
    CMS -->|Contenido corporativo| OZ
    
    GestRemota -->|Políticas y<br/>actualizaciones| AD
    ControlSoftware -->|Restricciones<br/>aplicadas| AD
    MonitoreoTI -->|Recolección<br/>de métricas| SIEM
    
    style Datacenter fill:#e6f2ff,stroke:#0047AB,stroke-width:3px
    style ZAP fill:#fff4e6,stroke:#ff9800,stroke-width:2px
    style OZ fill:#f0f4ff,stroke:#3f51b5,stroke-width:2px
    style RZ fill:#ffe6e6,stroke:#d32f2f,stroke-width:2px
    style HRZ fill:#cc0000,color:#fff,stroke-width:3px
    style REZ fill:#e8f5e9,stroke:#388e3c,stroke-width:2px
    style MZ fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style OPS fill:#fce4ec,stroke:#c2185b,stroke-width:2px
    style ADMIN fill:#e0f2f1,stroke:#00796b,stroke-width:2px
    style Internet fill:#ffebee,stroke:#c62828,stroke-width:3px
```

---

## Diagrama de Flujo de Datos - Nivel 2 (Procesos Detallados)

```mermaid
---
config:
  theme: neo
  look: neo
  layout: elk
---
graph
 subgraph ENTRADA["📥 ENTRADA DE DATOS"]
        UsuarioInterno["Usuario LAN"]
        UsuarioVPN["Usuario VPN Remoto"]
        UsuarioWeb["Usuario Web Público"]
  end
 subgraph AUTH["🔑 CAPA DE AUTENTICACIÓN & SEGMENTACIÓN"]
        VLANSeg["VLAN Segmentación<br>- Voz (VoIP)<br>- Datos (navegación)<br>- Vigilancia (CCTV)"]
        Autenticacion["Active Directory<br>Políticas GPO<br>- Longitud mín: 10 chars<br>- Complejidad requerida<br>- Bloqueo 3 intentos"]
        Firewall["Firewall Next-Gen<br>Mínimo privilegio<br>Microsegmentación"]
  end
 subgraph CONTROL["🚫 CAPA DE CONTROL & FILTRADO"]
        FiltroWeb["Filtro Web<br>- Bloquear: RRSS<br>- Bloquear: Streaming<br>- Bloquear: Adultos"]
        WAF["WAF/IDS/IPS<br>Inspección de capa 7<br>Protección DDoS"]
        2FA["2FA/MFA<br>Dispositivos confiables<br>TrustScore"]
  end
 subgraph NEGOCIO["💼 CAPA DE NEGOCIOS"]
        ERP["ERP Central<br>- Producción<br>- Compras<br>- Ventas<br>- Finanzas<br>- RRHH"]
        IVR["IVR/Call Center<br>Ruteo automático<br>Grabación segura"]
        Correo["Correo Corporativo<br>Cifrado en tránsito<br>Almacenamiento seguro"]
        HelpDesk["Help Desk<br>Ticketing<br>Control de software"]
  end
 subgraph DATOS["📊 CAPA DE DATOS"]
        BDPedidos["BD Crítica:<br>Pedidos &amp; Órdenes"]
        BDFinanzas["BD Crítica:<br>Datos Financieros"]
        BDAD["BD AD:<br>Directorio"]
        BóvedaSecr["Bóveda de Secretos<br>API Keys<br>Certificados"]
  end
 subgraph OPERACIONES["⚙️ SISTEMAS OPERACIONALES"]
        LMS["LMS<br>Plataforma educativa<br>Capacitaciones"]
        CMS["CMS<br>Gestión de contenidos<br>Portal corporativo"]
  end
 subgraph GESTION["🎮 GESTIÓN & MONITOREO"]
        GestRemota["Gestión Remota<br>- Actualizaciones<br>- Parches<br>- Inventario"]
        ControlSOFT["Control Software<br>- Prohibición dual-use<br>- Whitelist/Blacklist<br>- Auditoría uso"]
        SIEM["SIEM<br>- Correlación eventos<br>- Alertas sec.<br>- Investigación"]
        NOC["NOC 24/7<br>- CPU/Memoria<br>- Ancho de banda<br>- Disponibilidad"]
        Logs["Logs Centralizados<br>- Auditoría<br>- Compliance<br>- Forense"]
  end
 subgraph SALIDA["📤 RESPUESTA"]
        RespuestaInternal["Datos/Servicios<br>Autorizados"]
        RespuestaVPN["Acceso Remoto<br>Seguro"]
        RespuestaWeb["Contenido Público<br>Filtrado"]
  end
    UsuarioInterno -- Credenciales --> Autenticacion
    UsuarioVPN -- Credentials + 2FA --> Autenticacion
    UsuarioWeb -- HTTPS --> WAF
    Autenticacion -- Asigna VLAN --> VLANSeg
    Autenticacion -- Aplica reglas --> Firewall
    VLANSeg -- Tráfico segregado --> Firewall
    Firewall -- Tráfico autorizado --> FiltroWeb
    WAF -- Validado --> FiltroWeb
    FiltroWeb -- Solicitud legítima --> 2FA
    2FA -- Acceso confirmado --> NEGOCIO
    NEGOCIO -- Lectura/Escritura --> DATOS
    NEGOCIO -- Eventos --> GESTION
    NEGOCIO -- Integración pedagógica --> OPERACIONES
    OPERACIONES -- Contenido --> NEGOCIO
    GESTION -- Log de acciones --> Logs
    GESTION -- Monitoreo --> NOC
    GESTION -- "Alertas sec." --> SIEM
    NEGOCIO -- Respuesta --> RespuestaInternal & RespuestaVPN & RespuestaWeb

    style NEGOCIO fill:#f1f8e9,stroke:#558b2f
    style DATOS fill:#ede7f6,stroke:#512da8
    style GESTION fill:#e0f2f1,stroke:#004d40
    style OPERACIONES fill:#f0f4c3,stroke:#f57f17
    style ENTRADA fill:#e3f2fd,stroke:#1565c0
    style AUTH fill:#fff3e0,stroke:#e65100
    style CONTROL fill:#fce4ec,stroke:#ad1457
    style SALIDA fill:#f3e5f5,stroke:#6a1b9a
    ```
    
---

## 📈 Métricas de Éxito

```yaml
Disponibilidad:
  - Target: 99.95% (4.4 horas downtime/año)
  - Medida: SLA por zona, alertas en tiempo real

Seguridad:
  - Target: TTD (Time to Detect) < 5 minutos
  - Medida: % de eventos maliciosos detectados automáticamente

Performance:
  - Target: Latencia ERP P95 < 200ms
  - Medida: APM, dashboard NOC

Compliance:
  - Target: 100% auditoría de acceso a datos críticos
  - Medida: Logs centralizados, reportes SIEM

Costo:
  - Target: ROI positivo en 18 meses
  - Medida: TCO anual vs beneficios evitados (breach prevention)
```

---

## 📚 Referencias Estándares

- **ISO 27001**: Gestión de seguridad (control de acceso, logs)
- **NIST Cybersecurity Framework**: Defense in Depth (7 zonas)
- **Zero Trust Architecture** (NIST SP 800-207): Evolución futura
- **GDPR/CCPA**: Privacidad de datos (cifrado, auditoría)
- **PCI DSS**: Si se procesan tarjetas (aplicable a pedidos)

---

## 🎯 Conclusión

Este diseño de **Arquitectura Integral de TI** para Crustáceo y Asociados:

✅ **Cumple requisitos** de escalabilidad (10,000 empleados + 3000 vendedores)  
✅ **Garantiza seguridad** mediante 7 zonas + microsegmentación + SIEM  
✅ **Asegura disponibilidad 24/7** con replicación activo-activo  
✅ **Permite crecimiento 20% anual** sin rediseño mayor  
✅ **Es auditable** para cumplimiento regulatorio  

El diagrama de flujo de datos muestra cómo cada componente interactúa de forma **segura y controlada**, desde el usuario hasta el dato, con logs y monitoreo en cada paso.

---

**Documento generado para Hackathon de Innovación - PhishNoMore Inc.**  
*Villeta, Cundinamarca - 2026*
