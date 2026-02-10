**De:** Capitán Cabeza de Chorlito

**Para:** Equipo de operaciones de TI

**Asunto:** \[RETO INTERNO\] Hackathon de innovación: Infraestructura para Crustáceo y asociados

Estimado equipo de Operaciones de TI,

Tengo el placer de anunciar que PhishNoMore Inc. ha sido seleccionada para liderar la infraestructura tecnológica de **Crustáceo y asociados**, una potencia mexicana en el procesamiento y distribución de alimentos perecederos con presencia en toda América Latina.

Este proyecto es de una escala ambiciosa y, en lugar de recurrir a proveedores externos, queremos que la solución nazca del talento de nuestra propia casa. Por ello, lanzamos oficialmente una **Hackathon interna de operaciones** para diseñar la arquitectura de este desafío regional.

**El desafío:**

Crustáceo y asociados cuenta con 10000 empleados y una cadena logística crítica que depende de tres pilares: procesamiento, gestión de suministro y distribución. Necesitamos propuestas que garanticen una operatividad 24/7, escalabilidad para su crecimiento del 20% y una seguridad robusta.

**¿Cómo participar?**

Queremos ver su capacidad técnica y también su espíritu de equipo. Por eso, la dinámica, será la siguiente:

- Formen sus escuadrones: organícense en grupos dentro del equipo de Operaciones.
- Identidad propia: **Elijan un nombre creativo para su equipo.** Este nombre los representará durante toda la competencia y en las presentaciones de sus propuestas ante el comité. ¡Queremos ver esa identidad tecnológica en acción!
- Propuesta técnica: En el archivo adjunto encontrarán los requisitos detallados para comenzar a trabajar en su solución.

Los invito al **Kickoff técnico**, donde presentaré al gerente líder del proyecto y resolveremos dudas para el inicio del primer sprint. En dicha sesión, deberán registrar formalmente el **nombre de su equipo** y sus integrantes.

Esta es la oportunidad perfecta para demostrar que el mejor equipo de TI está aquí adentro. ¡Confío plenamente en su capacidad para entregar una solución de clase mundial para Crustáceo y asociados!

Saludos cordiales,

\_**\_**\_**\_**\_**\_**\_**\_**\__

Capitán Cabeza de Chorlito

Gerente de infraestructura de TI - PhishNoMore Inc.

Donde ningún camarón se rinde.

# Documento de especificación de requisitos v1.0

**Proyecto:** Zona Franca - Nuevo Campus en Villeta, Cundinamarca (Colombia)

**Cliente:** Crustáceo y asociados

## Contexto

Crustáceo y asociados inaugurará una nueva planta de producción en una Zona Franca de rápido desarrollo del municipio de Villeta, Cundinamarca, Colombia, con 2500 trabajadores en sitio (operarios de producción, supervisores de línea, inspectores de calidad, soporte de TI, personal administrativo). La fuerza de ventas y distribución esperada es de 3000 trabajadores en los próximos 5 años. El consorcio operador de la Zona Franca dispone de dos datacenters separados por 30 kilómetros, donde Crustáceo y asociados tiene como objetivo desplegar su **Nube Privada** de alta densidad.

A continuación, se detallan los requerimientos para el despliegue de la red y los sistemas priorizados.

**REQ-RED-01: Arquitectura de zonas de seguridad**

La infraestructura de red debe implementarse mediante la creación de tres zonas de seguridad estrictamente segregadas: una para servidores internos, otra para servidores expuestos a internet y otra para la red LAN.

**REQ-RED-02: Segmentación de tráfico VLAN**

La arquitectura debe implementar una segregación estricta mediante VLAN. El tráfico de voz (VoIP) no debe mezclarse jamás con el tráfico de datos de navegación general ni con la red de videovigilancia.

**REQ-RED-03: Acceso remoto seguro (Concentrador de VPN)**

La infraestructura debe soportar 3000 túneles VPN concurrentes para los vendedores. Se requiere autenticación de doble factor (2FA) integrada en el proceso de _handshake_ de la red.

**REQ-SEC-01: Servicio de autenticación**

Todos los trabajadores de Crustáceo y asociados deben contar con una forma centralizada de autenticarse en los dispositivos y sistemas de información de la empresa, y se deben aplicar políticas en cada uno dependiendo del usuario y su rol.

Se deben implementar las siguientes políticas de GPO:

- Deshabilitar el acceso al panel de control (usuarios normales).
- Cambiar el fondo de pantalla de los usuarios (todos los usuarios).
- Deshabilitar el acceso al símbolo del sistema (CMD) (usuarios normales).
- Restringir las instalaciones de software (todos los usuarios excepto soporte técnico).
- Deshabilitar la cuenta de invitado (todos los usuarios).
- La longitud mínima de las contraseñas debe ser de 10 caracteres (todos los usuarios).
- La complejidad de las contraseñas debe incluir mayúsculas, minúsculas, números y caracteres especiales (todos los usuarios).
- Las cuentas deben bloquearse después de tres intentos fallidos de inicio de sesión, y solo soporte técnico podrá desbloquearlas (todos los usuarios).
- Los analistas de soporte técnico son los únicos que pueden instalar software autorizado para otros usuarios. Este software estará ubicado en un servidor y los analistas podrán acceder a él mediante los protocolos SMB o FTP.

**REQ-SEC-02: Inspección de tráfico web (filtro)**

Los dispositivos en la LAN deben tener acceso restringido a Internet y debe haber bloqueo de navegación a redes sociales, plataformas de streaming y sitios para adultos.

**REQ-COM-01: ERP**

La nueva sede en Colombia utilizará un sistema ERP completamente nuevo e independiente de las operaciones en los otros países, el cual debe centralizar las operaciones de producción, compras, ventas, finanzas y recursos humanos.

**REQ-COM-02: Procesamiento de voz (IVR)**

Los clientes deben poder consultar a este sistema el estado de su pedido indicando su número único tributario NIT y el número de su pedido.

**REQ-COM-03: Servidor de correo corporativo**

Se debe implementar una solución de correo electrónico de alta disponibilidad basada en estándares de código abierto. Esta arquitectura permite evitar costos de licenciamiento masivo manteniendo la robustez necesaria.

El acceso se realizará exclusivamente a través de un cliente web (webmail) ligero, optimizado para ejecutarse en las terminales brutas (thin clients) instaladas en las líneas de producción.

La política de seguridad del flujo de correo aprobada por la gerencia de ciberseguridad de Crustáceo y asociados para los agentes es la siguiente: envío permitido tanto a dominios internos como externos y recepción denegada de todo correo proveniente de dominio externo.

**REQ-COM-04: Sistema de mesa de ayuda**

Este sistema debe alojarse en la nube privada y permite la resolución de incidencias básicas de TI para la fuerza de ventas, ofreciendo soporte técnico de nivel 1 y 2.

**REQ-OP-01: Despliegue del sistema de gestión de aprendizaje (LMS)**

Este sistema se debe desplegar en nube pública, como una instancia exclusiva para esta nueva sede. Se estima que, en ciertas épocas del año, habrá hasta 500 empleados al tiempo realizando alguna capacitación en horario laboral.

**REQ-OP-02: Sistema de gestión de contenidos (CMS)**

Este sistema debe alojarse en nube pública y su función es permitir el despliegue de información interna de interés exclusivo para los empleados de esta nueva sede (Intranet).

**REQ-ADM-01: Sistemas operativos para servidores y dispositivos de usuarios**

Dependiendo del rol, un trabajador de Crustáceo y asociados puede tener alguno de estos dispositivos:

- Estación de trabajo o laptop: Windows 10/11 Professional
- Terminal bruta (thin client): Lubuntu, Thinstation
- Celular inteligente Android

Los sistemas operativos autorizados para despliegue de servidores son: Windows Server 2019 o 2022, Ubuntu Server o CentOS.

**REQ-ADM-02: Prohibición de software de acceso remoto**

Por políticas de seguridad de la información, los administradores de infraestructura no pueden instalar ni ejecutar soluciones de escritorio remoto comercial o gratuito, tales como TeamViewer, AnyDesk, LogMeIn, Chrome Remote Desktop, etc. Así mismo, los administradores deben configurar reglas para impedir que algún trabajador de Crustáceo y asociados instale dichas aplicaciones.

**REQ-ADM-03: Estandarización de gestión remota**

El acceso administrativo a la infraestructura de servidores debe realizarse estrictamente vía SSH para entornos Linux y RDP para entornos Windows, a través de una red de gestión o una VPN administrativa.

**REQ-ADM-04: Sistema centralizado de gestión de logs y auditoría**

La infraestructura debe contar con un sistema centralizado para la ingesta, indexación y visualización de eventos y registros (logs) generados por los componentes críticos de la red. Este sistema debe permitir al personal de TI de Crustáceo y asociados correlacionar eventos de diferentes fuentes para la resolución de incidentes y auditoría de seguridad.

**REQ-ADM-05: Monitoreo de TI**

Cada servidor debe monitorearse para verificar el consumo de memoria, almacenamiento, procesamiento y ancho de banda de la red. Estos servidores deben ser monitoreados por el NOC (Centro de operaciones de red).

# Proyecto para la asignatura de Infraestructura de TI

El estudiante deberá leer cuidadosamente los siguientes documentos:

- **Asunto:** \[RETO INTERNO\] Hackathon de innovación: Infraestructura para Crustáceo y asociados
- Documento de especificación de requisitos v1.0

En dichos documentos encontrará todo el contexto del caso de estudio que le permitirá a su equipo de trabajo presentar los siguientes entregables:

## Fase 1: Planificación y diseño (Sprint 0)

**Plazo máximo de entrega: 24 de febrero, 1:00 PM**

Se debe presentar un Documento de Diseño de la solución que, como mínimo, considere lo siguiente:

- Diagrama de topología de red que detalle todas las zonas de seguridad identificadas.
- Plan de direccionamiento IP para todas las zonas identificadas.
- Diagrama de flujo de datos de los sistemas descritos.
- Otros diagramas, modelos y/o representaciones que complementen la arquitectura.
- Levantamiento de información y supuestos con los que se llegó al diseño propuesto.
- Especificación de atributos de calidad.
- Incluir todos los servidores y servicios necesarios para cumplir con todos los requisitos.
- Incluir los servicios locales en los dos datacenters y los de nube pública (si los hay).
- Debe incluirse una "Matriz de aprovisionamiento" con la siguiente estructura para la especificación de los servidores. El siguiente es un ejemplo.

| Nombre del servidor | Expuesto en: | Tipo | Dirección IP | Rol del servidor | Observaciones |
| --- | --- | --- | --- | --- | --- |
| SRVPRDAD002 | Zona Franca 2 | Físico<br><br>Máquina virtual<br><br>Contenedor<br><br>Instancia<br><br>RDS<br><br>Bucket<br><br>etc | 192.168.1.113 | Directorio activo | El servidor contará con el servicio de directorio activo para gestionar los equipos de la organización. |

## FASE 2: Primer sprint

**Plazo máximo de entrega: 14 de abril, 1:00 PM**

Se debe presentar una versión actualizada del Documento de Diseño de la solución, luego de la retroalimentación hecha por el gerente de infraestructura y el cliente. En esta fase, la matriz de aprovisionamiento debe tener diligenciadas las siguientes nuevas columnas para cada servidor:

- Cantidad de cores (indicar si son físicos, virtuales o dedicados)
- Cantidad de memoria RAM
- Almacenamiento en disco
- Sistema operativo

Además, se debe presentar un producto mínimo viable (MVP) para todos los sistemas identificados, con las disposiciones de red implementadas según el diseño.

Un MVP es la primera implementación de una solución con capacidad mínima, pero diseñada para escalar de acuerdo con el crecimiento proyectado, además de cumplir características de arquitectura de producción mínimas para procesar datos en producción, incluido seguridad y cumplimiento.

## FASE 3: Sprint definitivo

**Plazo máximo de entrega del documento: 15 de mayo, 11:59 PM**

**Presentación del proyecto: 26 de mayo**

Se debe entregar la versión definitiva del Documento de Diseño de la solución, como resultado de la retroalimentación en las fases anteriores. En el documento se debe especificar cómo organizar y distribuir al personal de TI para la administración, entrada en operación y soporte de toda la infraestructura propuesta. Durante la presentación, se debe hacer un demo funcional del MVP en vivo.

## Consideraciones generales importantes

- Aunque no estén explícitamente mencionados, hay servicios básicos necesarios para que la infraestructura funcione correctamente.
- La red es esencial para que el prototipo funcione, por lo que debe pensar en cómo conectar varias máquinas a la misma red. Por ejemplo, si se desplegaron máquinas virtuales en distintas computadoras, ¿cómo se conectarán a la misma red?
- No se permiten soluciones SaaS, pero se puede usar cualquier solución IaaS o PaaS.
- Cada servidor debe tener un rol específico. Por ejemplo, el servidor de bases de datos puede alojar cualquier número de bases de datos, pero no debe alojar archivos.
- Se debe adquirir un dominio externo para los servicios expuestos y todos los servicios web expuestos deben usar HTTPS con un certificado proporcionado por una autoridad certificadora reconocida.
- Se puede usar cualquier proveedor de nube para el prototipo.
- Se puede usar cualquier hipervisor para el prototipo, pero procure no incurrir en costos de licencias.
- El proyecto está diseñado para que se haga muchas preguntas al gerente. Si esto no ocurre, probablemente el proyecto no tendrá un buen resultado.
- Cada clase de la asignatura otorgará el conocimiento básico. El proyecto está diseñado para que se investigue (tutoriales, ChatGPT, YouTube, etc.) hasta diseñar e implementar la infraestructura necesaria.