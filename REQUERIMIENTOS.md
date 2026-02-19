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

### Componentes clave de la solución

1. **Switches gestionables L2/L3** con soporte 802.1Q.
2. **Firewalls o routers L3** para enrutamiento inter-VLAN.
3. **QoS** para priorización de VoIP y video.
4. **NAC** para control de acceso por identidad.
5. **Herramientas de monitoreo** para auditoría y visibilidad.

### Lógica de diseño

- VLAN dedicadas para **voz, datos y videovigilancia** (REQ-RED-02).
- VLAN de gestión aislada para administración.
- Troncales limitadas a las VLAN necesarias.
- Enrutamiento entre VLAN solo por dispositivos controlados.

### Alternativas posibles

1. **Segmentación por microsegmentación SDN** en lugar de VLAN.
2. **VRF-lite** para aislamiento adicional en capas 3.
3. **VXLAN** para escalabilidad en entornos virtualizados.

### Posibles mejoras

- Automatizar la configuración con **IaC** y plantillas.
- Integrar **telemetría avanzada** y analítica.
- Implementar **segmentación por identidad** con NAC/Zero Trust.

### Limitaciones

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

## REQ-SEC-01: Autenticación digital

La autenticación digital es el conjunto de procesos, tecnologías y políticas que **verifican la identidad** de usuarios, dispositivos y servicios antes de permitir acceso a recursos. En esta solución se combina **autenticación centralizada**, **MFA** y **control de acceso por roles**, alineados con normativa y políticas internas.

### Marco normativo

- **ISO/IEC 27001/27002** como referencia para controles de acceso, clasificación y gestión de incidentes.
- **Ley de protección de datos personales** aplicable en Colombia (principios de finalidad, consentimiento y seguridad).
- **Buenas prácticas de ciberseguridad** (NIST, OWASP) para autenticación segura, manejo de credenciales y auditoría.

### Componentes clave de la solución

1. **Directorio centralizado** (AD/LDAP) con políticas GPO.
2. **MFA** para acceso remoto y administrativo.
3. **SSO** para aplicaciones críticas.
4. **Gestión de identidades** (IAM) con roles y segregación.
5. **Auditoría y SIEM** para trazabilidad y cumplimiento.

### Lógica de diseño

- Alineación con controles ISO 27001/27002.
- Enfoque en **mínimo privilegio** y **seguridad por defecto**.
- Integración con VPN y servicios críticos.

### Alternativas posibles

1. **IAM en nube privada** con autenticación federada.
2. **ZTNA** para reemplazar VPN tradicional.
3. **Autenticación sin contraseña (FIDO2)** como estándar.

### Posibles mejoras

- Implementar **Risk-Based Authentication**.
- Automatizar el ciclo de vida de cuentas (JML).
- Monitoreo de comportamiento con UEBA.

### GPO: Políticas a implementar (resumen operativo)

Se definen las siguientes GPO centralizadas en el dominio, con delegación al grupo de soporte técnico (GRUPO_SOPORTE_TECNICO) cuando corresponda.

- Prohibir acceso al Panel de Control (usuarios normales)
	- GPO: "GPO_NoPanelControl" (User Configuration > Policies > Administrative Templates > Control Panel > "Prohibit access to Control Panel and PC settings" = Enabled)
	- Objetivo: aplicar a OU=Usuarios, excluir GRUPO_SOPORTE_TECNICO.

- Cambiar fondo de pantalla (todos los usuarios)
	- GPO: "GPO_Wallpaper" (User Configuration > Policies > Administrative Templates > Desktop > "Desktop Wallpaper" = \"\\fileserver\SYSVOL\company\wallpaper\corp_bg.jpg\", Style = Fill)
	- Objetivo: aplicar a todo el dominio (Group Policy enforced) para uniformidad.

- Deshabilitar acceso al Símbolo del sistema (CMD) (usuarios normales)
	- GPO: "GPO_NoCMD" (User Configuration > Policies > Administrative Templates > System > "Prevent access to the command prompt" = Enabled)
	- Excluir GRUPO_SOPORTE_TECNICO si necesitan acceso.

- Restringir instalaciones de software (todos excepto soporte técnico)
	- GPO: "GPO_RestrictInstall" (Computer Configuration > Policies > Windows Settings > Security Settings > Software Restriction Policies / AppLocker)
	- Política: permitir instalación solo a miembros de Administradores locales y GRUPO_SOPORTE_TECNICO. Firmar/centrar instaladores en \"\\fileserver\approved-software\" y publicar como recurso corporativo (SMB/FTP). Delegar permisos NTFS y compartir sólo a GRUPO_SOPORTE_TECNICO.

- Deshabilitar cuenta Invitado (todos los equipos)
	- GPO: "GPO_DisableGuest" (Computer Configuration > Windows Settings > Security Settings > Local Policies > Security Options > "Accounts: Guest account status" = Disabled)

- Política de contraseñas
	- GPO: "GPO_PasswordPolicy" (Computer Configuration > Policies > Windows Settings > Security Settings > Account Policies > Password Policy)
		- Minimum password length = 10
		- Password must meet complexity requirements = Enabled

- Bloqueo de cuentas tras 3 intentos fallidos (desbloqueo sólo por soporte técnico)
	- GPO: "GPO_AccountLockout" (Computer Configuration > Policies > Windows Settings > Security Settings > Account Policies > Account Lockout Policy)
		- Account lockout threshold = 3
		- Account lockout duration = 0 (requires manual unlock)
		- Reset account lockout counter after = 30 minutes
	- Delegación: conceder al GRUPO_SOPORTE_TECNICO el permiso de "Reset account lockout" en Active Directory (delegación de control) para que sólo ellos puedan desbloquear.

- Instalación autorizada por analistas de soporte técnico
	- Procedimiento: todo software autorizado se almacena en \\fileserver\approved-software; los analistas de soporte (miembros de GRUPO_SOPORTE_TECNICO) realizan la instalación mediante credenciales elevadas o mediante un mecanismo centralizado (PSExec / SCCM / Intune) que ejecute instaladores desde el share via SMB/FTP.
	- GPO/Control: asegurar que AppLocker o SRP permita ejecuciones desde la ruta de red sólo para GRUPO_SOPORTE_TECNICO y bloquear instalación desde ubicaciones no autorizadas.

Notas operativas:
- Documentar cada GPO (objetivo, alcance, exclusiones, pruebas, rollback).
- Probar en OU de laboratorio antes de desplegar en producción.
- Auditar cambios y registro de acciones de GRUPO_SOPORTE_TECNICO en SIEM.

### Otras Políticas y Complementos

- Política de Cumplimiento de Derechos de Propiedad Intelectual
- Política de Seguridad del Talento Humano
- Política de Escritorio Despejado y Pantalla Limpia
- Política de Manejo de Medios
- Política de Trabajo Remoto y Dispositivos Móviles
- Política de Uso de los Servicios de Red
- Política para el Uso de Internet
- Política de Segmentación de Redes
- Política de Continuidad de Negocio
- Política de Desarrollo Seguro
- Política de Protección Contra Códigos Maliciosos
- Política de Revisiones de Seguridad de la Información
- Política de Seguridad en las Operaciones
- Política de Mantenimiento de Hardware y Software
- Política de Gestión de la Vulnerabilidad Técnica
- Política Sobre el Uso de Servicios en la Nube

### Limitaciones

- Requiere alta coordinación entre TI, legal y talento humano.
- Costos asociados a licencias y capacitación.
- Dependencia de disciplina organizacional para cumplimiento.

## REQ-SEC-02: ¿Qué es la inspección HTTPS?

La **inspección HTTPS** es el proceso de **desencriptar, analizar y reencriptar** tráfico TLS/HTTPS en un punto controlado (proxy o firewall) para aplicar políticas de seguridad, detección de amenazas y filtrado de contenido. Se usa para **evitar fuga de datos**, bloquear malware y cumplir políticas de uso aceptable, sin perder visibilidad por el cifrado.

### Qué es el bloqueo por DNS y por qué lo utiliza tu operador

El **bloqueo por DNS** ocurre cuando los servidores DNS del operador **no resuelven** (o devuelven una IP nula) para dominios restringidos. Se utiliza porque:

- Es **simple y barato** de implementar.
- Cumple requerimientos legales cuando se ordena bloquear sitios.
- La mayoría de usuarios **no cambia sus DNS**, por lo que el bloqueo suele ser efectivo a nivel masivo.

Limitación clave: si el usuario cambia DNS (p. ej., a un proveedor público), el bloqueo puede **evitarse**.

### Qué son las DNS

Las DNS traducen **nombres de dominio a direcciones IP** y definen “quién eres” en términos de **resolución de nombres**. Algunos servicios DNS alternativos prometen **más privacidad**, **mejor desempeño** y **una capa extra de seguridad** (filtros anti‑malware). Sin embargo, **no evitan** que el operador vea a qué redes te conectas, ya que el tráfico aún viaja por su infraestructura.

### Qué es un bloqueo por DNS

Cuando el DNS del operador **no responde** o devuelve un destino inválido al consultar un dominio bloqueado. El usuario puede **cambiar el DNS en su dispositivo** para evitarlo, por eso es un método **parcial**.

### Por qué se sigue utilizando este bloqueo

- Cumplimiento de órdenes regulatorias.
- Bajo costo y rápida implementación.
- La mayoría de usuarios **no intenta saltarse el bloqueo**.

### ¿Todos los operadores utilizan este bloqueo?

Muchos sí, usando sistemas como filtros DNS o plataformas similares (ej. enfoques tipo “Castor”). Algunos además inspeccionan **cabeceras HTTP**, **SNI** o **IPs** para aplicar bloqueos más efectivos, incluso con HTTPS. También existen métodos como **proxies** o **VPN** que cambian la ruta del tráfico.

### Componentes clave de la solución

1. **Proxy/Firewall con inspección TLS** en el perímetro.
2. **PKI corporativa** para certificados internos.
3. **DNS filtrado** con listas de reputación.
4. **Políticas de navegación** (bloqueo redes sociales, streaming, adultos).
5. **Registro y SIEM** para auditoría y cumplimiento.

### Lógica de diseño

- El cifrado HTTPS **reduce visibilidad**; la inspección restaura control.
- DNS filtrado **complementa** la inspección para eficiencia.
- Se aplica **mínimo impacto** a servicios críticos y privacidad.

### Alternativas posibles

1. **Filtrado solo por DNS** (menos intrusivo, pero evitable).
2. **ZTNA** para controlar acceso por identidad en lugar de inspección total.

### Posibles mejoras

- Políticas dinámicas con **Threat Intelligence**.
- **Inspección selectiva** por categoría de tráfico.
- Aislamiento de navegación con **browser isolation**.

### Limitaciones

- Complejidad legal y de privacidad.
- Impacto en rendimiento si no se dimensiona.
- No todo tráfico se puede inspeccionar (p. ej., aplicaciones con pinning TLS).

## REQ-COM-01: Sistema de planificación de recursos empresariales (ERP)

El ERP es un sistema integrado que **centraliza procesos clave** (finanzas, cadena de suministro, RRHH, producción y ventas), ofreciendo visibilidad en tiempo real y control transversal de la operación. En Crustáceo y asociados, el ERP debe operar **independiente** de otros países, pero con capacidad de integración futura.

### Integración del sistema ERP e intercambio de datos

Preguntas clave:

1. **¿El sistema actual está haciendo el trabajo que necesitas?**
2. **Si el sistema actual es protector, ¿hay un conector disponible** del proveedor de ERP o un tercero?
3. **¿El conector funciona en tiempo real** y mantiene datos completos bidireccionales?

### 12 ventajas de implementar sistemas ERP

1. Ahorro de recursos
2. Visibilidad del flujo de trabajo
3. Informes y análisis
4. Datos centralizados
5. Cumplimiento normativo
6. Gestión de riesgos a través de la movilidad
7. Seguridad de datos
8. Incremento de la productividad
9. Escalabilidad
10. Flexibilidad
11. Servicio al cliente y gestión de socios
12. Previsiones

### 6 desafíos de la implementación de ERP

1. Consideraciones presupuestarias
2. Formación de los empleados
3. Retos de migración y conversión de datos
4. Resistencia al cambio
5. Recursos de TI especializados
6. No resuelve problemas de procesos y políticas por sí solo

### El futuro del ERP

- **IA y machine learning** para automatizar predicciones y decisiones.
- **Blockchain** para trazabilidad en la cadena de suministro.
- **Realidad aumentada (RA)** para asistencia en planta y logística.
- **IoT** para monitoreo de equipos y producción en tiempo real.
- **ERP unificado** con integración total de ecosistema digital.

### Cómo elegir el sistema ERP adecuado

1. **Evaluar necesidades** del negocio y requisitos regulatorios.
2. **Evaluar proveedores** y su capacidad de soporte local.
3. **Personalización y escalabilidad** según crecimiento proyectado.
4. **TCO** (costo total de propiedad) y retorno de inversión.

### Componentes clave de la solución

1. **Base de datos central** y repositorio maestro de datos.
2. **Módulos ERP prioritarios** para producción, compras, inventario y RRHH.
3. **Integración con IVR y CRM** para seguimiento de pedidos.
4. **Controles de acceso** alineados con REQ-SEC-01.
5. **Alta disponibilidad y respaldo** en nube privada.

### Lógica de diseño

- ERP independiente para Colombia, con conectores futuros.
- Módulos críticos desplegados primero (finanzas, SCM, HRM).
- Datos centralizados con gobierno fuerte.

### Alternativas posibles

1. **Suite ERP modular** (solo módulos esenciales).
2. **ERP open source** con desarrollo interno.
3. **ERP híbrido** combinando núcleo local y módulos cloud.

### Posibles mejoras

- Integración con **BI avanzado** y analítica predictiva.
- Automatización con **RPA** para procesos repetitivos.
- Integrar **IoT** en línea de producción.

### Limitaciones

- Implementación compleja y con alto impacto organizacional.
- Dependencia de calidad de datos históricos.
- Requiere gestión del cambio y formación continua.

## REQ-COM-02: Respuesta de voz interactiva (IVR)

La **respuesta de voz interactiva (IVR)**, también conocida como árbol telefónico, es un sistema de telefonía automatizado que **gestiona llamadas entrantes** mediante tonos DTMF o reconocimiento de voz, ofreciendo autoservicio y enrutamiento inteligente. En este proyecto, la IVR debe integrarse con el ERP para consultar el estado de pedidos usando **NIT y número de pedido**.

### ¿Cómo funciona una IVR?

- El IVR responde la llamada, reproduce un menú y captura la selección.
- La lógica consulta sistemas internos (ERP/BD) y devuelve la respuesta.
- Si no resuelve, enruta al agente correcto mediante ACD.

### ¿Cómo interactúan las personas que llaman con un sistema IVR?

1. El cliente llama y el IVR presenta un menú telefónico.
2. El usuario selecciona opciones con **DTMF** o voz.
3. El IVR guía al usuario con preguntas y validaciones (NIT/pedido).
4. Si no se resuelve, se enruta con **skill‑based routing**.
5. El IVR entrega la llamada a un agente vía **ACD**.

### Cómo la respuesta de voz interactiva beneficia a la organización

- Reduce tiempos de espera y costos operativos.
- Mejora el autoservicio y la satisfacción del cliente.
- Enruta llamadas con contexto y prioridad.
- Escala en temporadas de alta demanda.

### Componentes clave de la solución

1. **PBX/IVR** en nube privada (alta disponibilidad).
2. **Base de datos** y API segura para consultas de pedidos.
3. **Integración con ERP** (REQ-COM-01).
4. **ACD** para colas y enrutamiento.
5. **Monitoreo y registros** en SIEM.

### Lógica de diseño

- Autoservicio para consultas de pedido con NIT y número.
- Separación de flujos: clientes, proveedores y soporte.
- Alta disponibilidad en datacenters separados.

### Alternativas posibles

1. **IVR básica sin ASR** (solo DTMF) para reducir complejidad.
2. **Centro de contacto local** con PBX tradicional.
3. **IVR híbrida** (PBX local + motor TTS/ASR autohospedado).

### Posibles mejoras

- Analítica de llamadas y mejora continua del menú.
- Detección de intención con NLP autohospedado.
- Integración con CRM para personalización.

### Limitaciones

- Requiere mantenimiento de flujos y grabaciones.
- Puede frustrar usuarios si el menú es muy largo.
- ASR/TTS autohospedado demanda recursos computacionales.

## REQ-COM-03: Servicio de Correo Corporativo Empresarial

Se implementará una solución de correo electrónico **de alta disponibilidad** basada en **estándares de código abierto**, evitando costos de licenciamiento masivo sin sacrificar robustez. El acceso será **exclusivamente por webmail** ligero, optimizado para **clientes livianos** en líneas de producción. La política de seguridad indica: **envío permitido a dominios internos y externos** y **recepción denegada de correos provenientes de dominio externo**.

### Componentes clave de la solución

1. **MTA** (Postfix o Exim) en HA para envío y enrutamiento.
2. **IMAP/POP** (Dovecot) para almacenamiento y acceso.
3. **Webmail ligero** (Roundcube o RainLoop) optimizado para thin clients.
4. **Antispam/Antimalware** (Rspamd/ClamAV).
5. **Directorios e identidad** (AD/LDAP) para autenticación.
6. **Balanceadores y clúster** en dos datacenters.
7. **Backups y retención** con snapshots y cifrado.

### Lógica de diseño

- **Alta disponibilidad** con nodos redundantes en DC1/DC2.
- **Webmail-only** reduce dependencia de clientes locales y facilita soporte.
- **Política de flujo**: salida permitida a cualquier dominio; **entrada externa bloqueada**.
- **Seguridad**: TLS, SPF/DKIM/DMARC para reputación y control de salida.

### Reglas de flujo (política aprobada)

- **Inbound externo**: denegado (bloqueo por dominio de origen externo).
- **Inbound interno**: permitido.
- **Outbound interno y externo**: permitido.

### Alternativas posibles

1. **Correo híbrido** (núcleo on‑prem + relay en nube privada).
2. **Groupware open source** con calendarios integrados (Zimbra/Nextcloud Mail).
3. **Cluster de correo activo‑activo** con almacenamiento distribuido.

### Posibles mejoras

- Archivado legal (eDiscovery) y retención avanzada.
- DLP para evitar fuga de información sensible.
- Seguridad avanzada con sandbox de adjuntos.

### Limitaciones

- Bloquear correo entrante externo puede afectar comunicaciones con clientes/proveedores.
- Operación en HA requiere monitoreo y personal especializado.
- Webmail-only puede ser menos cómodo para usuarios avanzados.

## REQ-COM-04: Software de Mesa de Ayuda en Colombia

La mesa de ayuda debe operar en **nube privada** (no SaaS), brindando soporte **Nivel 1 y 2** a la fuerza de ventas y al personal local. Se implementará como una plataforma **ITSM** con gestión de tickets, base de conocimiento, SLAs y métricas operativas.

### ¿Qué son los servicios informáticos gestionados en la nube?

Son servicios donde un equipo especializado administra infraestructura, seguridad y aplicaciones **en un entorno cloud** (privado o híbrido), permitiendo a la organización enfocarse en su operación principal.

### Componentes básicos de los servicios informáticos gestionados en la nube

- **Gestión y supervisión de infraestructuras**.
- **Seguridad en la nube y supervisión del cumplimiento**.
- **Optimización del rendimiento y escalado**.
- **Copias de seguridad y recuperación ante desastres**.
- **Gestión y optimización de costes**.
- **Soporte técnico y respuesta a incidentes 24/7**.
- **Gestión y actualización de aplicaciones**.

### 5 ventajas clave de los servicios informáticos gestionados en la nube

1. **Optimización de costes** mediante análisis continuo de consumo.
2. **Seguridad y cumplimiento mejorados** con controles centralizados.
3. **Escalabilidad y flexibilidad** según demanda.
4. **Acceso a conocimientos especializados**.
5. **Fiabilidad y rendimiento mejorados** por operación proactiva.

### Tendencias futuras de los servicios informáticos gestionados en la nube

- **Integración y automatización de IA**.
- **Edge computing** para latencias bajas.
- **Sostenibilidad** y eficiencia energética.
- Gestión proactiva basada en telemetría avanzada.

### ¿En qué se diferencian los servicios gestionados en la nube del uso directo del proveedor?

- En servicios gestionados hay **operación 24/7**, gobierno, seguridad y soporte especializado.
- El uso directo exige que la empresa asuma **toda la operación** y el conocimiento técnico.

### ¿Qué tipos de cargas de trabajo se adaptan mejor a servicios gestionados?

- Sistemas críticos con SLA altos (ERP, correo, ITSM).
- Plataformas con alta variabilidad de demanda.
- Infraestructura regulada o con auditorías frecuentes.

### ¿Cómo abordan los servicios gestionados en la nube los problemas de seguridad?

- Monitoreo continuo y gestión de vulnerabilidades.
- Controles de acceso y cumplimiento.
- Respuesta a incidentes y respaldo automatizado.

### Componentes clave de la solución (Mesa de ayuda)

1. **Plataforma ITSM** (código abierto) en nube privada.
2. **Portal de autoservicio** con base de conocimiento.
3. **Catálogo de servicios** y flujos de aprobación.
4. **Integración con AD/LDAP** para SSO.
5. **Motor de reportes y SLAs**.
6. **Backups y DR** en el segundo datacenter.

### Lógica de diseño

- Nube privada para cumplir la restricción de **no SaaS**.
- Soporte L1/L2 con flujos estandarizados.
- Integración con monitoreo y SIEM para trazabilidad.

### Alternativas posibles

1. **ITSM modular** con solo ticketing y conocimiento.
2. **Solución híbrida** (núcleo local + módulos en nube privada).
3. **Plataforma de código abierto** con desarrollo interno adicional.

### Posibles mejoras

- Automatización con **chatbots** internos.
- Integración con inventario de activos (CMDB).
- Análisis predictivo de incidentes.

### Limitaciones

- Requiere personal para administración continua.
- La experiencia de usuario depende del diseño del portal.
- Integraciones avanzadas demandan mayor esfuerzo técnico.

## REQ-OP-01: Sistema de gestión de aprendizaje (LMS)

El LMS se desplegará en **nube pública** como instancia dedicada para la sede Colombia, soportando picos de **hasta 500 empleados concurrentes** durante períodos de capacitación en horario laboral. Se prioriza elasticidad, disponibilidad y costos operativos previsibles, manteniendo controles de seguridad equivalentes a on‑premises.

### ¿Qué es una nube pública?

El proveedor de nube **posee y administra** los centros de datos y el hardware donde se ejecutan las cargas de trabajo. Ofrece conectividad de alta capacidad, administra la capa de **virtualización** y opera un modelo **multi‑tenant**, donde los recursos se aprovisionan bajo demanda a través de autoservicio.

### Servicios de nube pública

- **Infraestructura como servicio (IaaS)**: recursos de cómputo, red y almacenamiento bajo demanda (incluye bare metal o virtualizado).
- **Plataforma como servicio (PaaS)**: plataforma completa para construir, desplegar y operar aplicaciones sin gestionar hardware.

### Nube pública frente a nube privada

**Ventajas de nube privada:**

- Mayor personalización de infraestructura.
- Más control (detrás del firewall del inquilino).
- Percepción de cumplimiento simplificado.

**Cuándo elegir nube pública:**

- Se requiere **escalabilidad/elasticidad** rápida.
- Se busca evitar CAPEX y preferir OPEX.
- Se necesita acceso a recursos avanzados del proveedor.

### Seguridad en la nube pública

Los proveedores ofrecen **controles certificados** y servicios de seguridad avanzados. Con contenedores y arquitecturas nativas, es posible lograr una postura de seguridad equivalente o superior a on‑premises mediante:

- Cifrado en tránsito y en reposo.
- WAF y protección DDoS.
- Monitorización y cumplimiento continuo.

### Componentes clave de la solución (LMS)

1. **Instancia LMS dedicada** en nube pública (IaaS/PaaS).
2. **Base de datos gestionada** con backups automáticos.
3. **Balanceador de carga** y autoescalado.
4. **WAF/Firewall** para protección L7.
5. **Integración con SSO** (AD/LDAP federado).
6. **Monitoreo y logs** centralizados.

### Lógica de diseño

- Nube pública permite **elasticidad** ante picos de capacitación.
- Instancia exclusiva garantiza **aislamiento** de datos.
- Autoscaling reduce costos en periodos de baja demanda.

### Alternativas posibles

1. **LMS on‑premises** en nube privada (más control, menos elasticidad).
2. **LMS híbrido** (contenido en nube pública, usuarios en privada).
3. **Contenedores gestionados** para despliegue portable.

### Posibles mejoras

- CDN para distribución de contenido multimedia.
- Analítica avanzada de aprendizaje.
- Integración con HRM para planes de capacitación automáticos.

### Limitaciones

- Dependencia de conectividad a Internet.
- Costos variables si no se controlan escalados.
- Requiere gestión de identidad y permisos robusta.

## REQ-OP-02: Sistema de gestión de contenidos (CMS)

El CMS se desplegará en **nube pública** para la intranet de la sede Colombia, permitiendo publicar información interna de forma ágil. Se prioriza elasticidad, disponibilidad y costos operativos previsibles.

### ¿Qué son los servicios de nube pública?

Son recursos de computación (servidores, almacenamiento, redes y aplicaciones) **provistos por un proveedor** y disponibles bajo demanda a través de Internet. Se consumen con modelo **pago por uso**, permitiendo a las organizaciones enfocarse en objetivos estratégicos.

### Tipos de servicios de nube pública

1. **Platform as a Service (PaaS)**
2. **Infrastructure as a Service (IaaS)**
3. **Storage as a Service**
4. **Database as a Service**
5. **Backup as a Service**
6. **Security as a Service**
7. **Function as a Service (FaaS)**
8. **Disaster Recovery as a Service (DRaaS)**

### Componentes clave de la solución (CMS)

1. **CMS open source** desplegado en IaaS/PaaS.
2. **Base de datos gestionada** (DBaaS).
3. **Almacenamiento de contenido** (Storage as a Service).
4. **CDN opcional** para distribución rápida.
5. **WAF/Seguridad** (Security as a Service).
6. **Backups automáticos** (Backup as a Service).

### Lógica de diseño

- La nube pública permite **rápida publicación** y escalado.
- El modelo pay‑as‑you‑go reduce costos fijos.
- Controles de seguridad centralizados mantienen la integridad de la intranet.

### Alternativas posibles

1. **CMS en nube privada** (más control, menos elasticidad).
2. **CMS híbrido** (contenido en nube pública, autenticación en privada).
3. **Headless CMS** con frontend desacoplado.

### Posibles mejoras

- Integración con SSO corporativo.
- Analítica de consumo de contenidos.
- Automatización de despliegues (CI/CD).

### Limitaciones

- Dependencia de conectividad a Internet.
- Riesgo de costos elevados si no se controla el consumo.
- Requiere políticas claras de publicación y revisión.

## REQ-ADM-01: ¿Qué es la estandarización de sistemas operativos?

La estandarización de sistemas operativos es la definición formal de plataformas autorizadas para servidores y dispositivos de usuario, garantizando compatibilidad, seguridad, soporte técnico y gobernanza tecnológica. En este proyecto, se limita explícitamente el uso a sistemas aprobados para reducir superficie de ataque, facilitar administración centralizada y asegurar cumplimiento normativo.

### El objetivo es:

- Reducir complejidad operativa.
- Facilitar gestión mediante políticas centralizadas.
- Asegurar compatibilidad con herramientas corporativas.
- Mantener soporte oficial y actualizaciones de seguridad.

### Sistemas operativos autorizados

#### Dispositivos de usuario:

- Estaciones de trabajo / Laptops → Windows 10/11 Professional.
- Terminales brutas (thin clients) → Lubuntu o Thinstation.
- Celulares inteligentes → Android corporativo.

#### Servidores autorizados:

- Windows Server 2019 / 2022.
- Ubuntu Server LTS.
- CentOS (cuando sea estrictamente necesario).

### Lógica de diseño

- Windows Professional permite unión a dominio y aplicación de GPO.
- Thin clients reducen almacenamiento local y riesgos de fuga de información.
- Android corporativo se integra con MDM y VPN.
- Ubuntu Server LTS ofrece estabilidad, seguridad y ausencia de licenciamiento.
- Windows Server se utiliza donde se requiere integración nativa con Active Directory.

### Componentes clave de la solución

- Active Directory para gestión centralizada.
- Imágenes estandarizadas para despliegue.
- MDM para dispositivos móviles.
- Control de versiones y parches.
- Inventario de activos (CMDB).

### Alternativas posibles

- Estandarización 100% Linux (mayor ahorro, menor compatibilidad con entorno Windows).
- Uso de virtualización completa de escritorios (VDI).
- Migración futura a Windows Server Core para menor superficie de ataque.

### Posibles mejoras

- Automatización de despliegues mediante IaC.
- Implementación de hardening CIS Benchmarks.
- Gestión centralizada de parches automatizada.

### Limitaciones

- Dependencia de licencias Windows para usuarios.
- Necesidad de capacitación técnica especializada.
- Compatibilidad limitada con software heredado.

---

## REQ-ADM-02: ¿Qué es la prohibición de software de acceso remoto?

La prohibición de software de acceso remoto consiste en impedir la instalación y ejecución de aplicaciones de escritorio remoto no autorizadas (TeamViewer, AnyDesk, LogMeIn, Chrome Remote Desktop, etc.) para evitar accesos no auditados y riesgos de fuga de información.

El objetivo es garantizar que todo acceso administrativo se realice exclusivamente por canales controlados y auditables.

### Lógica de diseño

- Todo acceso remoto debe pasar por VPN corporativa.
- Se bloquea instalación por GPO/AppLocker.
- Se restringen privilegios administrativos locales.
- Se bloquean conexiones salientes a servidores conocidos de herramientas remotas.

### Componentes clave de la solución

- GPO con Software Restriction Policies o AppLocker.
- Firewall perimetral con listas de bloqueo.
- Inspección SSL/TLS.
- SIEM para detección de intentos de instalación.
- Políticas disciplinarias formales.

### Alternativas posibles

- Lista blanca (allow-list) en lugar de lista negra.
- NAC con control de aplicaciones por identidad.
- EDR con bloqueo dinámico de procesos no autorizados.

### Posibles mejoras

- Integración con EDR/XDR corporativo.
- Automatización de alertas en SIEM.
- Implementación de Zero Trust para endpoints.

### Limitaciones

- Usuarios pueden intentar evasión con aplicaciones portables.
- Requiere actualización constante de listas de bloqueo.
- Puede generar resistencia del usuario final.

---

## REQ-ADM-03: ¿Qué es la estandarización de gestión remota?

La estandarización de gestión remota define los protocolos y rutas autorizadas para la administración de infraestructura, limitando el acceso exclusivamente a SSH (Linux) y RDP (Windows) mediante una red de gestión o VPN administrativa.

El objetivo es eliminar accesos informales, reducir exposición y centralizar auditoría.

### Arquitectura de gestión

- Se implementa una Zona de Gestión (MZ) con VLAN dedicada.
- Acceso administrativo solo vía VPN con MFA.
- Servidores accesibles únicamente desde la MZ.
- Registro completo de sesiones.

### Protocolos autorizados

- SSH (Linux).
- RDP (Windows).
- Prohibido cualquier otro protocolo remoto.

### Componentes clave de la solución

- VLAN exclusiva de gestión.
- Bastion host / Jump server.
- VPN administrativa con 2FA.
- Registro de sesiones.
- Integración con SIEM.

### Lógica de diseño

- Principio de mínimo privilegio.
- Separación total entre tráfico productivo y administrativo.
- Reducción de superficie de ataque.
- Auditoría obligatoria.

### Alternativas posibles

- Acceso mediante bastion único en lugar de VLAN completa.
- Implementación de PAM (Privileged Access Management).
- ZTNA administrativo.

### Posibles mejoras

- Grabación completa de sesiones SSH/RDP.
- Gestión de accesos temporales (Just-In-Time).
- Integración con bóveda de secretos.

### Limitaciones

- Mayor complejidad de red.
- Dependencia de disponibilidad de VPN.
- Requiere personal capacitado en segmentación.

---

## REQ-ADM-04: ¿Qué es un sistema centralizado de logs y auditoría?

Un sistema centralizado de logs (SIEM) es una plataforma que recopila, indexa y correlaciona eventos de múltiples fuentes para detectar incidentes, cumplir auditorías y facilitar investigaciones forenses.

En esta solución, permite correlacionar eventos entre firewalls, servidores, ERP, VPN y servicios críticos.

### Componentes clave de la solución

- Servidor SIEM (ELK o equivalente).
- Agentes de recolección (Filebeat, Winlogbeat).
- Base de datos indexada.
- Dashboards personalizados.
- Alertas automáticas.

### Lógica de diseño

- Centralización de logs en la Zona de Gestión.
- Retención mínima de 12 meses.
- Alertas por comportamiento anómalo.
- Correlación de intentos fallidos y accesos administrativos.

### Alternativas posibles

- SIEM comercial on-prem.
- Plataforma open source alternativa.
- Sistema distribuido con replicación en ambos datacenters.

### Posibles mejoras

- Integración con Threat Intelligence.
- UEBA (análisis de comportamiento).
- Automatización de respuesta (SOAR).

### Limitaciones

- Alto consumo de almacenamiento.
- Requiere ajuste constante de reglas.
- Necesita analistas capacitados.

---

## REQ-ADM-05: ¿Qué es el monitoreo de TI?

El monitoreo de TI es el proceso continuo de supervisión del estado y desempeño de servidores, red y servicios para garantizar disponibilidad y detectar fallos antes de que impacten la operación.

Este sistema será operado por el NOC corporativo.

### Métricas monitoreadas

- Uso de CPU.
- Consumo de memoria.
- Espacio en disco.
- Ancho de banda.
- Disponibilidad de servicios.
- Estado de bases de datos.

### Componentes clave de la solución

- Plataforma de monitoreo (Zabbix o equivalente).
- Agentes en cada servidor.
- Dashboard NOC.
- Sistema de alertas escalables.
- Integración con Help Desk.

### Lógica de diseño

- Monitoreo proactivo 24/7.
- Umbrales definidos por criticidad.
- Escalamiento automático a soporte L1/L2.
- Integración con SIEM para correlación.

### Alternativas posibles

- Monitoreo basado en SNMP únicamente.
- Plataforma APM avanzada.
- Monitoreo híbrido con telemetría cloud.

### Posibles mejoras

- Automatización de remediación.
- Predicción de fallos mediante IA.
- Capacity planning automatizado.

### Limitaciones

- Puede generar falsos positivos.
- Requiere ajuste de umbrales.
- Dependencia de agentes correctamente configurados.
