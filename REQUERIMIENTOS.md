# Investigación Técnica Interna de Requerimientos — LANgustino (Zona Franca Tocancipá)

> **Documento interno de trabajo (Etapa 1 — NO entregable).** Investigación técnica profunda aplicada a cada uno de los 15 requerimientos de `Proyecto_Infra.pdf` (LANgustino, planta en Zona Franca Tocancipá, Cundinamarca: 2,500 trabajadores en sitio, 3,000 vendedores remotos proyectados a 5 años, 2 datacenters separados por 30 km, operación 24/7, prohibición de SaaS y rol único por servidor). No introduce diseño definitivo ni ideas ajenas al enunciado.

## REQ-RED-01: Arquitectura de zonas de seguridad

Establece la creación de al menos tres zonas de seguridad estrictamente segregadas: servidores internos, servidores expuestos a Internet (DMZ) y red LAN de usuarios. Su propósito es contener incidentes mediante defensa en profundidad, evitando que un compromiso en el perímetro público o en un puesto de usuario otorgue acceso directo a sistemas críticos de negocio o bases de datos.

### Fundamentos técnicos y consideraciones clave

- **Separación de dominios de confianza:** El tráfico entre zonas debe atravesar obligatoriamente un punto de inspección con estado (firewall L3/L7) bajo política *default-deny* (denegar todo por defecto y permitir únicamente puertos, protocolos y orígenes explícitos).
- **Tráfico norte-sur vs. este-oeste:** La zona expuesta a Internet (DMZ) recibe conexiones entrantes desde Internet (HTTPS/443, VPN) pero nunca debe iniciar sesiones hacia la LAN ni conectarse directamente a servidores de bases de datos sin intermediarios autorizados.
- **Extensión a entornos multi-datacenter y nube:** En dos datacenters separados por 30 km y en subredes de nube pública (VPC), la zonificación se replica de forma simétrica mediante VRFs, subredes aisladas, *Security Groups* y tablas de enrutamiento dedicadas.

### Componentes clave de la solución

1. Firewalls perimetrales e internos con inspección de paquetes y aplicaciones (NGFW L3/L7).
2. Enrutamiento inter-zona controlado con listas de control de acceso (ACLs) y políticas de estado.
3. Subredes independientes por zona de confianza en ambos datacenters y en la VPC de nube.

### Lógica de diseño

- Aplicar el principio de mínimo privilegio en red: cada zona expone solo los puertos estrictamente necesarios hacia la zona adyacente autorizada.
- Separar físicamente o lógicamente la red de gestión administrativa de la red productiva y de la LAN.

### Alternativas posibles

1. **Modelo de 3 Zonas Clásicas (DMZ, Interna, LAN):** Menor complejidad inicial de configuración y lectura directa en topologías académicas, con menor granularidad para separar bases de datos y telemetría de seguridad.
2. **Modelo Extendido de 7 Zonas + Punto de Interfaz (ZIP):** Separa además bases de datos altamente restringidas (HRZ), gestión administrativa (MZ) y seguridad/monitoreo (SZ), elevando el aislamiento a cambio de mayor disciplina en reglas de firewall.

## REQ-RED-02: Segmentación de tráfico VLAN

Exige segregación estricta mediante redes locales virtuales (VLAN 802.1Q) para garantizar que el tráfico de voz (VoIP) jamás se mezcle con el tráfico de datos de navegación general ni con la red de videovigilancia (CCTV).

### Fundamentos técnicos y consideraciones clave

- **Aislamiento en Capa 2 (IEEE 802.1Q):** Cada tipo de tráfico recibe un identificador de VLAN exclusivo y su propia subred IP, limitando dominios de *broadcast* y bloqueando ataques de escucha (sniffing) o suplantación ARP entre segmentos.
- **Calidad de Servicio (QoS):** La voz IP es altamente sensible a latencia (< 150 ms), *jitter* (< 30 ms) y pérdida de paquetes (< 1%), por lo que requiere prioridad DSCP (EF 46) sobre tráfico masivo de datos o flujos continuos de video CCTV.
- **Puertos de acceso y enlaces troncales (*trunks*):** Los switches de acceso asignan puertos etiquetados/no etiquetados por tipo de dispositivo, restringiendo VLANs permitidas en enlaces troncales.

### Componentes clave de la solución

1. Switches administrables de capa 2/3 con soporte IEEE 802.1Q y QoS.
2. Enrutador o firewall L3 encargado del enrutamiento inter-VLAN únicamente cuando las políticas lo autoricen.
3. Asignación dinámica o estática de puertos por segmento (VoIP, Datos, CCTV, Invitados, Gestión).

### Lógica de diseño

- Impedir completamente la comunicación directa entre la VLAN de CCTV, la VLAN de VoIP y la VLAN de navegación general.
- Garantizar reservas de ancho de banda y colas prioritarias para VoIP en horas pico de planta.

### Alternativas posibles

1. **Segmentación VLAN estática por puerto:** Fácil de auditar y determinista en plantas industriales con equipos fijos, aunque menos flexible ante cambios frecuentes de puesto.
2. **Asignación dinámica de VLAN vía IEEE 802.1X / RADIUS:** Automatiza la ubicación del dispositivo según identidad o certificado, a costa de mayor complejidad en la infraestructura de autenticación.

## REQ-RED-03: Acceso remoto seguro (Concentrador de VPN)

Requiere soportar 3,000 túneles VPN concurrentes para la fuerza de ventas y distribución con autenticación de doble factor (2FA) integrada directamente en el proceso de *handshake* de la red, bajo un SLA Tier 1 de 99.95% de disponibilidad, RTO <= 1 h, RPO <= 15 min y latencia <= 5 s.

### Fundamentos técnicos y consideraciones clave

- **Cifrado y carga criptográfica:** Mantener 3,000 túneles concurrentes impone alta demanda de CPU para negociación TLS/IKEv2 y cifrado simétrico (AES-256-GCM o ChaCha20-Poly1305), exigiendo aceleración criptográfica por hardware (AES-NI) o balanceo entre múltiples concentradores.
- **Integración de 2FA en el *handshake*:** Protocolos como OpenVPN (vía PAM/RADIUS con TOTP) o IPsec/IKEv2 con EAP-TLS/RADIUS permiten exigir contraseña + código TOTP de un solo uso antes de asignar dirección IP interna y establecer la ruta.
- **Tunelización dividida vs. túnel completo:** Enviar todo el tráfico por la VPN permite aplicar filtrado corporativo pero multiplica el consumo de enlace; *split tunneling* restringido a subredes internas reduce saturación del perímetro.

### Componentes clave de la solución

1. Concentradores VPN en alta disponibilidad (activo-activo o activo-pasivo) ubicados en zona expuesta (DMZ/ZAP).
2. Proveedor de identidad centralizado (Active Directory / LDAP / PAM) acoplado a un motor de segundo factor (TOTP/RADIUS).
3. Gestión de certificados digitales (PKI) y revocación (CRL/OCSP) para dispositivos remotos.

### Lógica de diseño

- Exigir validación simultánea de identidad corporativa y segundo factor antes de otorgar acceso a la red interna.
- Aplicar políticas de acceso mínimo: los vendedores remotos acceden únicamente a los servicios que requiere su rol (ERP, mesa de ayuda, intranet), nunca a la red de gestión.

### Alternativas posibles

1. **OpenVPN / IPsec con RADIUS o PAM TOTP:** Integración directa y madura del 2FA dentro del *handshake* nativo, con amplia compatibilidad en Windows, Linux y Android.
2. **WireGuard con portal/orquestador 2FA:** Rendimiento criptográfico superior en el kernel Linux y menor latencia de reconexión en redes móviles, requiriendo una capa auxiliar para validar el 2FA previo al alta de sesión.

## REQ-SEC-01: Servicio de autenticación

Exige autenticación centralizada para todos los trabajadores y aplicación granular de 9 políticas GPO obligatorias según rol, además de un servidor de repositorio de software autorizado accesible solo por analistas de soporte técnico vía SMB o FTP. Es un sistema Tier 1 con 99.99% de disponibilidad, RTO <= 15 min, RPO <= 5 min, 500 solicitudes/s y latencia <= 200 ms.

### Fundamentos técnicos y consideraciones clave

- **Directorio centralizado (Active Directory Domain Services):** Administra identidades, Kerberos/LDAP, DNS integrado y Unidades Organizativas (OUs) para aplicar las 9 GPOs: bloqueo de Panel de Control (usuarios normales), fondo de pantalla corporativo (todos), bloqueo de CMD (usuarios normales), restricción de instalación de software (todos salvo soporte), cuenta de invitado deshabilitada (todos), contraseña >= 10 caracteres con complejidad de 4 clases (todos), bloqueo tras 3 intentos fallidos con desbloqueo exclusivo por soporte (todos), y repositorio centralizado SMB/FTP para soporte técnico.
- **Alta disponibilidad multi-sitio:** Al requerir 99.99% de disponibilidad (<= 52.6 minutos de caída al año), se necesitan múltiples controladores de dominio replicados entre ambos datacenters con sitios y servicios de AD correctamente configurados.
- **Dispositivos heterogéneos:** Los equipos Windows 10/11 Pro se unen al dominio directamente; los *thin clients* Linux (Lubuntu/Thinstation) se autentican mediante SSSD/LDAP/Kerberos.

### Componentes clave de la solución

1. Controladores de Dominio (AD DS) redundantes con DNS interno integrado y sincronización horaria NTP exacta (crítica para Kerberos).
2. Estructura jerárquica de Unidades Organizativas (OUs) y objetos de Directiva de Grupo (GPOs) + AppLocker/SRP.
3. Servidor de archivos dedicado para el repositorio de instaladores autorizados vía SMB 3.0 cifrado o FTPS.

### Lógica de diseño

- Separar los privilegios administrativos en cuentas dedicadas de soporte técnico (modelo *Tiered Administration*).
- Garantizar replicación continua de AD entre ambos datacenters para cumplir RPO <= 5 min y RTO <= 15 min.

### Alternativas posibles

1. **Microsoft Active Directory (Windows Server 2019/2022):** Soporte nativo completo para las 9 políticas GPO en clientes Windows 10/11 Pro y gestión estándar de AppLocker.
2. **Samba 4 AD DC en Linux:** Alternativa open-source compatible con protocolo AD/GPO sin costo de licencias CAL, aunque con mayor complejidad operativa en escenarios multi-sitio y soporte avanzado de políticas Windows.

## REQ-SEC-02: Inspección de tráfico web (filtro)

Restringe el acceso a Internet de los dispositivos en la LAN, bloqueando explícitamente redes sociales, plataformas de streaming y sitios para adultos. Sistema Tier 2 con 99.9% de disponibilidad, RTO <= 2 h, RPO <= 2 h, 2,000 dispositivos simultáneos y latencia <= 50 ms.

### Fundamentos técnicos y consideraciones clave

- **Proxy web explícito vs. transparente:** Un proxy explícito (configurado por GPO en estaciones de trabajo) simplifica el filtrado por dominio/URL y autenticación de usuario; el modo transparente evita configuración cliente pero complica la inspección HTTPS.
- **Inspección de tráfico cifrado (SNI / SSL Bump):** Dado que casi todo el tráfico web actual usa HTTPS, el filtrado se apoya en inspección del encabezado SNI/TLS (sin descifrado invasivo) o descifrado SSL con CA interna distribuida por GPO.
- **Bloqueo de evasión:** El firewall perimetral debe bloquear salidas directas de la LAN por puertos 80/443 y DNS externo (DoH/DoT) para impedir que los usuarios evadan el proxy.

### Componentes clave de la solución

1. Servidor Proxy web de alto rendimiento con listas de categorías actualizables (redes sociales, streaming, contenido adulto).
2. Reglas de firewall que obliguen a todo el tráfico HTTP/HTTPS de la LAN a pasar exclusivamente por el proxy.
3. Distribución de configuración de proxy mediante GPO a los navegadores corporativos.

### Lógica de diseño

- Minimizar la latencia adicional por petición (<= 50 ms) mediante caché local de DNS/objetos y dimensionamiento adecuado de descriptores de archivo y memoria.
- Registrar todas las solicitudes permitidas y denegadas en logs estructurados enviados al SIEM.

### Alternativas posibles

1. **Squid Proxy con listas ACL / SquidGuard:** Solución open-source madura, de muy bajo consumo de dependencias y gran control sobre ACLs por categoría, horario y grupo de usuarios.
2. **Proxy + Filtrado DNS (Pi-hole / AdGuard Home / NGFW URL Filtering):** Refuerza el bloqueo a nivel de resolución DNS complementando el filtrado HTTP/HTTPS, añadiendo un componente adicional a mantener.

## REQ-COM-01: ERP

Requiere un sistema ERP completamente nuevo e independiente para la sede de Colombia que centralice producción, compras, ventas, finanzas y recursos humanos. Sistema Tier 1 con 99.95% de disponibilidad, RTO <= 1 h, RPO <= 15 min, 800 usuarios en hora pico y latencia <= 3 s por transacción.

### Fundamentos técnicos y consideraciones clave

- **Arquitectura multicapa:** Separación estricta entre capa web/aplicación (con soporte de escalado horizontal de *workers*) y capa de base de datos relacional ACID dedicada (cumpliendo la regla de rol único por servidor).
- **Integridad transaccional y concurrencia:** 800 usuarios concurrentes en planta y ventas generan cargas mixtas OLTP (lecturas de inventario, órdenes de producción, facturación) que demandan *connection pooling* y consultas indexadas para mantener latencia <= 3 s.
- **Aislamiento regional y cuatro ambientes:** Como sistema Tier 1 exige cuatro ambientes segregados (Desarrollo, QA, Staging y Producción) y operación independiente de otros países.

### Componentes clave de la solución

1. Plataforma ERP modular (producción, compras, ventas, finanzas, RRHH) sin licenciamiento SaaS.
2. Servidor de base de datos relacional dedicado con replicación continua (RPO <= 15 min) y respaldo automatizado.
3. Balanceador de carga / proxy inverso con terminación HTTPS mediante certificado de CA reconocida.

### Lógica de diseño

- Desacoplar el almacenamiento de adjuntos/archivos de la instancia de base de datos relacional.
- Configurar réplicas calientes y respaldos incrementales (WAL archiving / point-in-time recovery) para garantizar RTO <= 1 h y RPO <= 15 min.

### Alternativas posibles

1. **Odoo Community (Python + PostgreSQL):** Cobertura modular nativa para manufactura, inventario, compras, ventas, contabilidad y RRHH, con despliegue limpio en contenedores y gran comunidad técnica.
2. **ERPNext / Frappe (Python + MariaDB):** Alternativa open-source integral con fuerte enfoque en manufactura, requiriendo MariaDB como motor de base de datos.

## REQ-COM-02: Procesamiento de voz (IVR)

Permite a los clientes consultar el estado de su pedido ingresando su número único tributario (NIT) y número de pedido. Sistema Tier 2 con 99.9% de disponibilidad, RTO <= 4 h, RPO <= 1 h, 50 llamadas simultáneas y latencia <= 500 ms por paso de menú.

### Fundamentos técnicos y consideraciones clave

- **Telefonía IP (SIP / RTP) y DTMF:** El sistema recibe llamadas sobre troncales SIP, captura tonos DTMF (NIT y número de pedido) y reproduce locuciones pregrabadas o síntesis de voz con respuesta <= 500 ms.
- **Integración de solo lectura con datos de pedidos:** El flujo IVR consulta vía script AGI/API o vista de solo lectura el estado actualizado del pedido en la base de datos del ERP sin exponer privilegios de escritura.
- **Separación en VLAN de VoIP:** El tráfico de señalización y audio se mantiene estrictamente aislado en la VLAN de voz (`REQ-RED-02`).

### Componentes clave de la solución

1. Centralita IP open-source (PBX) con motor IVR y soporte para 50 canales RTP simultáneos.
2. Conector o script de consulta rápida (AGI/ODBC/REST) hacia la base de datos de pedidos con credenciales de solo lectura.
3. Enlace troncal SIP con proveedor de telefonía (o extensión SIP simulada en laboratorio).

### Lógica de diseño

- Mantener consultas indexadas por `(nit, pedido_id)` y tiempos de espera acotados para no superar 500 ms por paso de menú.
- Validar formato de entrada DTMF y limitar reintentos fallidos para prevenir abuso o saturación de canales.

### Alternativas posibles

1. **Asterisk puro con scripts AGI/ODBC:** Huella mínima de recursos, control exacto del plan de marcado (`extensions.conf`) e integración directa con PostgreSQL.
2. **FreePBX sobre Asterisk:** Agrega interfaz web administrativa para gestionar colas y menús IVR a cambio de mayor consumo de memoria y dependencia de servidor web/BD adicional.

## REQ-COM-03: Servidor de correo corporativo

Exige una solución de correo electrónico de alta disponibilidad basada en estándares de código abierto, con acceso exclusivo mediante webmail ligero optimizado para *thin clients* en líneas de producción, y una política estricta de flujo: envío permitido a dominios internos y externos, y recepción denegada de todo correo proveniente de dominios externos. Sistema Tier 2 (99.9%, RTO <= 4 h, RPO <= 1 h, 600 usuarios simultáneos, latencia <= 30 s).

### Fundamentos técnicos y consideraciones clave

- **Separación de roles SMTP / IMAP / Webmail:** Un MTA (ej. Postfix) gestiona envío y recepción SMTP, un MDA (ej. Dovecot) administra buzones IMAP/Maildir, y un cliente webmail ligero (ej. Roundcube) renderiza el correo sin sobrecargar la RAM de *thin clients* Lubuntu/Thinstation.
- **Política estricta de flujo de correo:** Se bloquea la recepción entrante externa mediante reglas en el MTA (`smtpd_recipient_restrictions` / `smtpd_sender_restrictions` aceptando solo remitentes del dominio interno) y bloqueando el puerto 25 entrante desde Internet en el firewall, manteniendo habilitado el envío saliente autenticado (SPF, DKIM y DMARC configurados para entregabilidad).
- **Acceso exclusivo webmail:** Los puertos IMAP/POP3 (143/993/110/995) no se exponen a clientes finales; únicamente el servidor webmail se comunica internamente con el servicio IMAP.

### Componentes clave de la solución

1. MTA open-source (Postfix) con reglas estrictas de rechazo de correo entrante externo y firma DKIM/SPF saliente.
2. Servidor IMAP/almacenamiento de buzones (Dovecot) con almacenamiento replicado.
3. Cliente webmail ligero (Roundcube) expuesto vía HTTPS con certificado de CA reconocida.

### Lógica de diseño

- Garantizar cumplimiento técnico de la política de ciberseguridad en dos capas simultáneas: firewall perimetral (bloqueo de SMTP entrante) y configuración del MTA.
- Optimizar el cliente webmail con compresión HTTP y mínima carga JavaScript para operar fluidamente en *thin clients*.

### Alternativas posibles

1. **Docker-Mailserver (Postfix + Dovecot) + Roundcube:** Despliegue liviano, declarativo y reproducible en contenedores con soporte PostgreSQL para Roundcube.
2. **iRedMail / Mailcow:** Suites completas con panel de administración, antispam y antivirus integrados, pero con mayor consumo de RAM y más servicios internos.

## REQ-COM-04: Sistema de mesa de ayuda

Alojado en la nube privada para la resolución de incidencias básicas de TI de la fuerza de ventas (soporte técnico de nivel 1 y 2). Sistema Tier 3 con 99.5% de disponibilidad, RTO <= 8 h, RPO <= 4 h, 50 agentes simultáneos y latencia <= 5 s.

### Fundamentos técnicos y consideraciones clave

- **Gestión de incidentes ITSM (L1/L2):** Requiere registro de tickets, categorización, asignación a colas de soporte L1/L2, escalamiento, control de SLAs y base de conocimiento.
- **Acceso desde fuerza de ventas remota:** Al alojarse en la nube privada, los 3,000 vendedores acceden a la mesa de ayuda a través del túnel VPN corporativo (`REQ-RED-03`) o mediante portal HTTPS autenticado contra AD/LDAP.
- **Separación de persistencia:** La aplicación ITSM almacena sus tablas en el servidor dedicado de bases de datos y sus adjuntos en almacenamiento de archivos independiente.

### Componentes clave de la solución

1. Plataforma ITSM open-source con flujos de soporte L1/L2 y autenticación integrada.
2. Conexión segura a la base de datos relacional dedicada.
3. Integración con el servidor de correo corporativo para notificaciones salientes de estado de tickets.

### Lógica de diseño

- Mantener dos ambientes (Desarrollo y Producción) conforme a clasificación Tier 3.
- Integrar trazabilidad de tickets con el repositorio de software autorizado y desbloqueo de cuentas de `REQ-SEC-01`.

### Alternativas posibles

1. **Zammad (Open-Source, PostgreSQL):** Interfaz moderna, soporte nativo para PostgreSQL, flujos de escalamiento L1/L2 y despliegue oficial en Docker.
2. **GLPI / osTicket (PHP + MariaDB/MySQL):** Estándares consolidados en mesas de ayuda e inventario de activos TI, aunque requieren motor MySQL/MariaDB.

## REQ-OP-01: Despliegue del sistema de gestión de aprendizaje (LMS)

Desplegado en nube pública como instancia exclusiva para la nueva sede, soportando picos estacionales de hasta 500 empleados simultáneos realizando capacitaciones en horario laboral. Sistema Tier 3 con 99.5% de disponibilidad, RTO <= 24 h, RPO <= 24 h y latencia <= 4 s.

### Fundamentos técnicos y consideraciones clave

- **Elasticidad ante picos estacionales:** A diferencia de la carga base, los 500 usuarios concurrentes durante jornadas de capacitación generan ráfagas de lectura de contenidos multimedia y envío de cuestionarios, justificando su ubicación en nube pública (IaaS/PaaS, sin SaaS).
- **Descarga de activos estáticos:** Alojar materiales pesados (PDFs, presentaciones, videos) en almacenamiento de objetos (como Amazon S3) reduce la carga de disco y ancho de banda de la instancia de aplicación.
- **Exposición HTTPS segura:** Debe operar bajo dominio externo y certificado TLS emitido por una CA reconocida.

### Componentes clave de la solución

1. Instancia de aplicación LMS open-source en nube pública (sin modalidad SaaS).
2. Base de datos relacional dedicada y almacenamiento de objetos (S3) para recursos didácticos.
3. Proxy inverso o balanceador con HTTPS obligatorio y caché de sesiones/objetos.

### Lógica de diseño

- Separar contenido estático de la capa de cómputo para sostener 500 sesiones concurrentes por debajo de 4 s de latencia.
- Aplicar respaldo diario automatizado alineado con RPO <= 24 h y RTO <= 24 h.

### Alternativas posibles

1. **Moodle (PHP + PostgreSQL/MySQL):** Estándar global de LMS open-source, soporta PostgreSQL nativamente y ofrece control granular de cursos, evaluaciones y certificaciones.
2. **Chamilo / Canvas LMS Open-Source:** Opciones alternativas con enfoque corporativo/académico, aunque con mayor complejidad de operación o menor adopción en despliegues livianos.

## REQ-OP-02: Sistema de gestión de contenidos (CMS)

Alojado en nube pública para publicar información interna de interés exclusivo para los empleados de la nueva sede (Intranet). Sistema Tier 3 con 99.5% de disponibilidad, RTO <= 8 h, RPO <= 4 h, 400 usuarios concurrentes y latencia <= 3 s.

### Fundamentos técnicos y consideraciones clave

- **Acceso restringido a empleados:** Aunque resida en nube pública, al ser una Intranet corporativa exclusiva debe exigir autenticación obligatoria (LDAP/OAuth/cuentas corporativas) o acceso filtrado por origen corporativo/VPN, evitando indexación pública.
- **Carga predominantemente de lectura:** 400 usuarios concurrentes consultando boletines, procedimientos y políticas se benefician enormemente de caché de páginas y proxy inverso HTTPS.
- **Restricción de no-SaaS:** Debe desplegarse como aplicación autoalojada sobre IaaS/PaaS en la nube pública.

### Componentes clave de la solución

1. Motor CMS/Intranet open-source desplegado en nube pública con autenticación obligatoria.
2. Conexión a base de datos relacional dedicada y respaldo cada <= 4 h (cumpliendo RPO).
3. Terminación HTTPS con certificado válido de CA reconocida bajo dominio externo.

### Lógica de diseño

- Bloquear acceso anónimo por defecto para garantizar confidencialidad de la información interna de la sede.
- Mantener la capa de presentación liviana para responder en <= 3 s ante 400 lecturas simultáneas.

### Alternativas posibles

1. **Wiki.js (Node.js + PostgreSQL):** Plataforma de intranet/documentación muy liviana, soporte nativo de PostgreSQL, control de acceso por grupos y despliegue mínimo en Docker.
2. **WordPress / Drupal (PHP + MariaDB/MySQL):** Amplio ecosistema editorial para portales intranet, aunque exige motor MySQL/MariaDB y mayor endurecimiento frente a vulnerabilidades de plugins.

## REQ-ADM-01: Sistemas operativos para servidores y dispositivos de usuarios

Estandariza los sistemas operativos permitidos en la organización: estaciones de trabajo/laptops con Windows 10/11 Professional, *thin clients* con Lubuntu o Thinstation, celulares Android, y servidores estrictamente sobre Windows Server 2019/2022, Ubuntu Server o Rocky Linux.

### Fundamentos técnicos y consideraciones clave

- **Homogeneidad operativa:** Limitar el parque a tres sistemas operativos de servidor autorizados reduce la matriz de parcheo, simplifica el endurecimiento (CIS Benchmarks) y estandariza agentes de monitoreo y seguridad.
- **Alineación por carga de trabajo:** Windows Server 2019/2022 se reserva estrictamente para roles que exigen integración nativa Windows (AD DS, GPO, SMB); Ubuntu Server o Rocky Linux cubren cargas Linux, contenedores, red y bases de datos sin costos de licenciamiento.
- **Compatibilidad de clientes:** Los *thin clients* (Lubuntu/Thinstation) consumen servicios vía navegador web ligero (webmail, ERP, LMS, CMS), mientras Windows 10/11 Pro soporta unión plena a dominio AD y GPOs.

### Componentes clave de la solución

1. Imágenes base endurecidas (*golden images*) únicamente de los SO autorizados.
2. Política de cumplimiento y escaneo periódico de inventario para detectar SO no autorizados.
3. Gestión centralizada de actualizaciones (WSUS para Windows; repositorios internos/unattended-upgrades para Ubuntu/Rocky).

### Alternativas posibles

1. **Ubuntu Server LTS como estándar Linux principal:** Amplio soporte de paquetes, contenedores Docker y disponibilidad inmediata en AMIs oficiales de AWS Sandbox.
2. **Rocky Linux como estándar Linux principal:** Compatibilidad binaria con RHEL y SELinux habilitado por defecto, ideal para entornos empresariales tradicionales.

## REQ-ADM-02: Prohibición de software de acceso remoto

Prohíbe a administradores y trabajadores instalar o ejecutar herramientas comerciales o gratuitas de escritorio remoto (TeamViewer, AnyDesk, LogMeIn, Chrome Remote Desktop, etc.), exigiendo controles técnicos preventivos que impidan su instalación y ejecución.

### Fundamentos técnicos y consideraciones clave

- **Prevención en capas (Endpoint + Red):** No basta una política escrita; se requieren controles técnicos en el sistema operativo (GPO + AppLocker bloqueando binarios, instaladores y rutas de ejecución en `%APPDATA%` donde suelen ejecutarse versiones portables) y en la red (bloqueo en Squid Proxy y firewall de dominios/puertos de relay de TeamViewer, AnyDesk, LogMeIn y CRD).
- **Cobertura de versiones portables:** Herramientas como AnyDesk o TeamViewer pueden ejecutarse sin privilegios de administrador; por ello, restringir solo instalaciones MSI es insuficiente sin políticas de lista blanca de aplicaciones (AppLocker).
- **Detección continua:** El SIEM debe generar alertas inmediatas si se detecta intento de ejecución de procesos o conexiones hacia dominios prohibidos.

### Componentes clave de la solución

1. Reglas de AppLocker / Software Restriction Policies aplicadas vía GPO en todos los equipos Windows.
2. Reglas de bloqueo de dominios y puertos en el Proxy web (`REQ-SEC-02`) y firewall perimetral.
3. Reglas de detección y alerta en el SIEM ante intentos de ejecución o tráfico hacia servicios de acceso remoto no autorizados.

### Alternativas posibles

1. **AppLocker + Bloqueo en Proxy/Firewall:** Nativamente integrable en Windows Pro/Server con GPO sin herramientas comerciales adicionales.
2. **EDR / MDM corporativo (ej. Wazuh FIM/SCA + bloqueo de red):** Añade visibilidad en tiempo real en clientes Linux y Android además de Windows.

## REQ-ADM-03: Estandarización de gestión remota

Exige que todo acceso administrativo a servidores se realice estrictamente vía SSH (entornos Linux) y RDP (entornos Windows), exclusivamente a través de una red de gestión dedicada o una VPN administrativa.

### Fundamentos técnicos y consideraciones clave

- **Cero exposición administrativa a Internet:** Los puertos TCP 22 (SSH) y TCP 3389 (RDP) nunca deben estar abiertos hacia `0.0.0.0/0` en Internet; solo se permiten desde la subred de gestión (MZ) o desde el concentrador VPN administrativo autenticado con 2FA.
- **Endurecimiento de SSH y RDP:** SSH debe exigir autenticación por llave criptográfica (`PasswordAuthentication no`, `PermitRootLogin no`) y protección contra fuerza bruta (Fail2ban); RDP debe requerir Network Level Authentication (NLA) y cifrado TLS.
- **Trazabilidad de sesiones:** Centralizar el acceso a través de un salto controlado (Bastion / VPN administrativa) permite auditar quién accedió, a qué servidor y en qué horario.

### Componentes clave de la solución

1. Red de gestión dedicada (VLAN 50 / MZ) y túnel VPN administrativo con 2FA obligatorio.
2. Reglas estrictas de firewall / Security Groups restringiendo puertos 22 y 3389 exclusivamente al origen administrativo.
3. Endurecimiento de demonios SSH (llaves, Fail2ban) y RDP (NLA, bloqueo de cuenta).

### Alternativas posibles

1. **Acceso vía VPN Administrativa con 2FA hacia SSH/RDP internos:** Cumple literalmente el requerimiento sin introducir software comercial y funciona de forma uniforme en producción y en AWS Sandbox.
2. **Bastion Host / AWS Systems Manager Session Manager:** Evita incluso abrir puertos de gestión entre subredes en AWS, aunque depende de agente SSM y permisos IAM específicos (limitados por IAM Read-only en Sandbox).

## REQ-ADM-04: Sistema centralizado de gestión de logs y auditoría

Exige un sistema centralizado para ingesta, indexación y visualización de eventos y registros (logs) de los componentes críticos de la red, permitiendo correlacionar eventos de múltiples fuentes para resolución de incidentes y auditoría de seguridad. Sistema Tier 2 con 99.9% de disponibilidad, RTO <= 4 h, RPO <= 5 min y capacidad de 2,000 eventos por segundo (EPS).

### Fundamentos técnicos y consideraciones clave

- **Recolección heterogénea y normalización:** Debe ingerir eventos de firewalls, switches, Active Directory (Windows Event Logs), servidores Linux (syslog/auditd), proxy web, VPN y aplicaciones, normalizándolos con marcas de tiempo sincronizadas por NTP.
- **Correlación y retención:** Para 2,000 EPS y RPO <= 5 min, la arquitectura productiva requiere colas de amortiguación, indexación rápida y almacenamiento dimensionado con rotación (*hot/warm/cold*) para auditoría histórica.
- **Integridad de registros:** Los logs deben enviarse fuera del servidor origen en tiempo real para que un atacante que comprometa un host no pueda borrar la evidencia de su intrusión.

### Componentes clave de la solución

1. Agentes livianos o reenviadores (`rsyslog`, `Promtail`, agentes SIEM) instalados en cada servidor crítico.
2. Motor centralizado de ingesta, indexación y correlación de eventos ubicado en la zona de seguridad (SZ).
3. Tableros de visualización, búsqueda forense y alertas automáticas por reglas de correlación.

### Alternativas posibles

1. **Wazuh (basado en OpenSearch):** Solución SIEM/XDR open-source completa con reglas de correlación predefinidas, cumplimiento normativo y monitoreo de integridad de archivos (FIM), adecuada para producción multi-datacenter.
2. **Grafana Loki + Promtail:** Pila de agregación e indexación por etiquetas de muy bajo consumo de RAM y disco, ideal para entornos con límites estrictos de memoria y volumen EBS (<= 35 GB) en desarrollo/prototipo.

## REQ-ADM-05: Monitoreo de TI

Exige monitorear cada servidor para verificar consumo de memoria, almacenamiento, procesamiento y ancho de banda de red, supervisados por el NOC (Centro de Operaciones de Red). Sistema Tier 2 con 99.9% de disponibilidad, RTO <= 2 h, RPO <= 5 min, 500 métricas por minuto y latencia <= 60 s.

### Fundamentos técnicos y consideraciones clave

- **Cuatro señales obligatorias por servidor:** CPU (uso, *load average*), memoria RAM (uso, swap), almacenamiento en disco (capacidad, IOPS) y red (ancho de banda entrante/saliente, errores de interfaz).
- **Recolección activa/pasiva y umbrales:** Los agentes o exportadores reportan métricas cada 15–60 segundos, permitiendo alertas proactivas (Warning al 75–80%, Critical al 90%) antes de que un recurso provoque caída de servicio.
- **Independencia del plano monitoreado:** El NOC debe operar en una zona dedicada (SZ) con canales de notificación redundantes para alertar incluso cuando un sistema de negocio cae.

### Componentes clave de la solución

1. Agentes/exportadores de métricas (`Node Exporter`, `Windows Exporter` o agente Zabbix) en el 100% de servidores Linux y Windows.
2. Servidor recolector de series temporales y motor de alertas (NOC).
3. Tableros en tiempo real para el equipo de operaciones con visualización de estado de disponibilidad y tendencias de capacidad.

### Alternativas posibles

1. **Prometheus + Grafana (+ Node/Windows Exporter):** Ecosistema unificado, liviano en contenedores, de mínima huella en memoria/disco y compartible con Loki en un mismo panel Grafana.
2. **Zabbix Server:** Solución NOC empresarial clásica con autodescubrimiento SNMP/agentes, soporte nativo de PostgreSQL y fuerte orientación a redes y datacenters físicos.
