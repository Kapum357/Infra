## REQ-RED-01: ¿Qué es la arquitectura de seguridad?

La arquitectura de seguridad es el diseño estructurado de zonas, controles y flujos que protege los activos críticos de la organización. En este proyecto, se materializa como una **segmentación estricta de redes** con límites claros, reglas de acceso mínimas necesarias y monitoreo continuo para asegurar **confidencialidad, integridad y disponibilidad (CIA)**. El objetivo es reducir la superficie de ataque, aislar impactos y garantizar operación 24/7.

### Consideraciones sobre la nube

1. **Nube privada en dos datacenters**: servicios críticos (AD, ERP, correo, help desk, logging, monitoreo, IVR) operan activos-activos o activos-pasivos según criticidad.
2. **Nube pública**: LMS y CMS en instancias dedicadas, aisladas en VPC/VNet con subredes privadas y seguridad de capa 7.
3. **Interconexión segura**: enlaces dedicados o VPN site-to-site con cifrado fuerte, MTU ajustado y rutas controladas.
4. **Seguridad por diseño**: WAF para aplicaciones expuestas, control de acceso basado en roles, y registros enviados a SIEM central.
5. **Alta disponibilidad**: balanceadores, clústeres y replicación de datos con RPO/RTO definidos.
6. **Cumplimiento**: cifrado en tránsito y en reposo; secretos gestionados en bóveda central.

### Tabla 1: Mapeo de zonas

| Zona | Descripción | Ejemplos de activos | Controles clave | Flujos permitidos (mínimos) |
| --- | --- | --- | --- | --- |
| **Zona pública (PZ)** | Internet y redes no confiables externas. | Usuarios externos, clientes, proveedores. | DNS público, WAF/Anti-DDoS, filtrado en borde. | Solo hacia ZAP (HTTPS/443), nunca directo a OZ/RZ/HRZ. |
| **Zona de acceso público (ZAP)** | Servicios publicados a Internet. | Portales web, API pública, webmail, landing de ventas. | WAF, reverse proxy, certificados CA, monitoreo 24/7. | ZAP → OZ (solo APIs necesarias), ZAP → RZ (solo si se requiere backend). |
| **Zona de operaciones (OZ)** | Sistemas de negocio expuestos con acceso controlado. | ERP, IVR, bases de datos de pedidos, middleware. | Firewalls internos, microsegmentación, MFA admin. | OZ → RZ (acceso a datos), OZ → HRZ (solo lectura controlada). |
| **Zona restringida (RZ)** | Datos internos sensibles y servicios centrales. | AD/LDAP, base de datos crítica, correo interno. | Segmentación fuerte, cifrado, IAM estricto. | RZ ↔ HRZ (solo servicios autorizados), RZ → MZ (logs/monitoreo). |
| **Zona altamente restringida (HRZ)** | Datos más críticos y secretos. | Bóveda de secretos, PKI interna, backups inmutables. | Zero Trust, MFA fuerte, aislamiento físico/lógico. | HRZ → MZ (telemetría), acceso administrativo solo desde MZ. |
| **Zona de extranet restringida (REZ)** | Acceso controlado a terceros/vendedores. | VPN concentrator, portales B2B, acceso proveedores. | 2FA, control de postura, segmentación por grupos. | REZ → OZ (APIs de negocio), nunca a RZ/HRZ. |
| **Zona de gestión (MZ)** | Administración, monitoreo y seguridad. | SIEM, NOC, herramientas de gestión, bastion. | Jump servers, MFA, registro total de sesiones. | MZ → todas las zonas (solo administración). |

### Punto de interfaz de 3 zonas (ZIP)

El **ZIP** es el punto controlado donde convergen **tres zonas** para inspección y enrutamiento. Se recomienda ubicarlo en el borde interno entre ZAP–OZ–RZ, con un **firewall de nueva generación** y **WAF/IDS/IPS**. En este punto:

- Se aplican políticas de **mínimo privilegio**.
- Se validan identidades y postura de dispositivos.
- Se inspecciona tráfico norte-sur y este-oeste crítico.
- Se registran eventos en el SIEM de la MZ.

### Componentes clave de la solución

1. **Seguridad perimetral**: WAF, Anti-DDoS, DNS seguro.
2. **Segmentación VLAN y microsegmentación**: separación de voz, datos, videovigilancia.
3. **Control de acceso centralizado**: AD/LDAP, MFA, RBAC.
4. **Bastion/jump servers**: administración solo desde MZ.
5. **VPN con 2FA**: soporte 3000 túneles concurrentes (REQ-RED-03).
6. **SIEM + logging centralizado**: correlación de eventos (REQ-ADM-04).
7. **Monitoreo NOC**: métricas de recursos y red (REQ-ADM-05).
8. **Certificados TLS**: HTTPS obligatorio en servicios expuestos.

### Lógica de diseño

- La **exposición a Internet** se limita a la ZAP.
- Los **sistemas críticos** se aíslan en RZ/HRZ.
- El **acceso de terceros** se restringe a REZ.
- La **administración** se centraliza en MZ, evitando accesos directos.
- La **interconexión** entre nubes se cifra y se limita por rutas.

### Alternativas posibles

1. **Modelo de dos zonas (DMZ + interna)**: más simple, pero menos seguro y menos granular.
2. **Zero Trust completo sin zonas**: control por identidad y políticas dinámicas; más costoso en complejidad inicial.
3. **SD-WAN con segmentación lógica**: útil para sucursales, depende de proveedor y licencias.

### Posibles mejoras

- Implementar **CASB** para control de datos en nube pública.
- Automatizar políticas con **IaC** y control de cambios.
- Aplicar **seguridad adaptativa** con UEBA.
- Incorporar **segmentación por aplicaciones** (app-centric).

### Limitaciones

- Mayor complejidad operativa y necesidad de personal especializado.
- Costos de hardware/software de seguridad (WAF, SIEM, NGFW).
- Requiere gobierno de identidades sólido y mantenimiento continuo.

## REQ-RED-02: ¿Qué es la segmentación de red?

La segmentación de red es la división lógica de una red física en **subredes o dominios de broadcast aislados**, con el fin de mejorar rendimiento, control de acceso y seguridad. En este proyecto, se implementa principalmente mediante **VLAN** para cumplir la separación estricta entre voz (VoIP), datos y videovigilancia.

### ¿Qué tipos y configuraciones de VLAN existen?

1. **VLAN basadas en puertos**: el puerto del switch determina la VLAN del dispositivo. Simples de administrar.
2. **VLAN basadas en etiquetas (802.1Q)**: las tramas llevan una etiqueta VLAN, lo que permite transportar múltiples VLAN por enlaces troncales.
3. **VLAN basadas en protocolos**: la VLAN se asigna según el protocolo (p. ej., IPv4/IPv6). Menos comunes hoy.
4. **VLAN de voz**: prioriza tráfico VoIP con QoS y aislamiento.
5. **VLAN basadas en subredes IP**: asignación por rango IP/subred. Útil en entornos con direccionamiento consistente.
6. **VLAN de gestión**: dedicada a administración de equipos (switches, routers, firewalls), aislada del tráfico de usuarios.

### ¿Cuáles son los modos de configuración de VLAN?

1. **Modo de acceso**: el puerto transporta una sola VLAN (dispositivos finales).
2. **Modo troncal**: el puerto transporta múltiples VLAN con etiquetas 802.1Q (entre switches/routers/hypervisors).
3. **Modo híbrido**: combina tráfico etiquetado y sin etiquetar en el mismo puerto (útil para voz + datos).

### Objetivos prácticos de la segmentación VLAN

- **Segmentar la red** en partes más pequeñas y manejables, mejorando rendimiento y seguridad.
- **Priorizar tráfico** según tipo de datos (voz, video, datos) para garantizar QoS.
- **Aislar invitados** para acceso a Internet sin exponer la red principal.
- **Habilitar comunicación entre máquinas virtuales** en redes virtuales aisladas de la red principal.

## Componentes clave de la solución

1. **Switches gestionables L2/L3** con soporte 802.1Q.
2. **Firewalls o routers L3** para enrutamiento inter-VLAN.
3. **QoS** para priorización de VoIP y video.
4. **NAC** para control de acceso por identidad.
5. **Herramientas de monitoreo** para auditoría y visibilidad.

## Lógica de diseño

- VLAN dedicadas para **voz, datos y videovigilancia** (REQ-RED-02).
- VLAN de gestión aislada para administración.
- Troncales limitadas a las VLAN necesarias.
- Enrutamiento entre VLAN solo por dispositivos controlados.

## Alternativas posibles

1. **Segmentación por microsegmentación SDN** en lugar de VLAN.
2. **VRF-lite** para aislamiento adicional en capas 3.
3. **VXLAN** para escalabilidad en entornos virtualizados.

## Posibles mejoras

- Automatizar la configuración con **IaC** y plantillas.
- Integrar **telemetría avanzada** y analítica.
- Implementar **segmentación por identidad** con NAC/Zero Trust.

## Limitaciones

- La segmentación VLAN por sí sola **no reemplaza** controles L7.
- Requiere gestión cuidadosa de IDs y troncales.
- Puede aumentar complejidad operativa y de troubleshooting.

## REQ-RED-03: ¿Qué es un concentrador VPN?

Un concentrador VPN es un dispositivo o servicio que **termina, cifra y gestiona** múltiples túneles VPN simultáneos, centralizando la autenticación, el control de acceso y el enrutamiento seguro hacia la red corporativa. En este proyecto, debe soportar **3000 túneles concurrentes** y **2FA** en el _handshake_.

### ¿Cómo funciona un concentrador VPN?

1. **Red privada virtual (VPN)**: crea un canal cifrado entre el usuario remoto y la red interna.
2. **Túneles VPN**: encapsulan el tráfico del usuario y lo transportan de forma segura sobre Internet.
3. **Protocolos VPN**: definen el cifrado, autenticación y negociación de claves.

Flujo típico:

- El usuario inicia sesión en el cliente VPN.
- El concentrador valida credenciales y 2FA.
- Se negocia el protocolo de cifrado.
- Se crea el túnel y se enruta el tráfico a las VLAN permitidas.

### Beneficios del concentrador VPN

- **Integración perfecta** con directorios (AD/LDAP) y políticas.
- **Control centralizado** de accesos y permisos.
- **Capacidades de enrutamiento avanzadas** (split-tunnel, rutas por rol).
- **Escalabilidad eficiente** para miles de usuarios.
- **Gestión de acceso** con auditoría y registros centralizados.

### Desventajas del concentrador VPN

- **Alta inversión inicial** (licencias, hardware o capacidad cloud).
- **Limitaciones del ancho de banda** si no se dimensiona bien.
- **Complejidad en la gestión** de usuarios y políticas.
- **Techo de rendimiento** según CPU/cifrado.
- **Preocupaciones sobre la escalabilidad** en picos de demanda.
- **Punto único de fallo** si no hay alta disponibilidad.

### Tipos de protocolos de cifrado en concentradores VPN

- **PPTP/MPPE**: antiguo y menos seguro; no recomendado.
- **L2TP/IPsec**: tunelización L2 con cifrado IPsec.
- **IPsec**: cifrado robusto en capa 3, ampliamente usado.
- **SSL/TLS**: acceso VPN vía navegador o cliente ligero.

### Configurar la autenticación de dos factores (2FA)

Se pueden usar múltiples opciones como segunda fuente de autenticación:

- **App TOTP** (Google Authenticator, Microsoft Authenticator, etc.).
- **Mensajes de texto** (SMS) como respaldo.
- **Clave de paso** (passkey) basada en FIDO2.
- **Clave de seguridad** (hardware token).

### Componentes clave de la solución

1. **Concentrador VPN redundante** en HA (activo-activo o activo-pasivo).
2. **Integración con AD/LDAP** para autenticación centralizada.
3. **Servidor 2FA** (TOTP/FIDO2) integrado en el handshake.
4. **Firewall/ACL** para limitar acceso por rol y VLAN.
5. **Monitoreo y logging** centralizado en la MZ (SIEM).

### Lógica de diseño

- Se dimensiona para **3000 túneles concurrentes**.
- Se aplica **MFA obligatorio** en el acceso remoto.
- Se limita el acceso remoto a **OZ** y servicios necesarios, nunca a **RZ/HRZ**.
- Se evita el punto único de fallo con **HA**.

### Alternativas posibles

1. **VPN en la nube** (IaaS/PaaS) con escalado automático.
2. **Zero Trust Network Access (ZTNA)** en lugar de VPN tradicional.
3. **SD-WAN con acceso remoto integrado**.

### Posibles mejoras

- Implementar **evaluación de postura del dispositivo** (device posture).
- Automatizar la provisión de usuarios y políticas.
- Incorporar **segmentación por identidad** (NAC + ZTNA).

### Limitaciones

- Dependencia de la calidad del enlace de Internet del usuario.
- Costos de licenciamiento y escalado.
- Mayor complejidad operativa en entornos híbridos.
