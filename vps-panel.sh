#!/usr/bin/env bash
# ======================================================================
#  VPS PANEL v4.3.2 - instalador y administrador de protocolos para tuneles
#  Compatible con HTTP Custom y apps similares.
#  SSH, Dropbear, SSL, WebSocket, SOCKS Python, WS-ePro, Squid, V2Ray,
#  BadVPN-UDPGW, UDP Custom, HCR Tunnel, SlowDNS, OpenVPN (TCP y UDP), WireGuard y Psiphon
#  Sistemas: Ubuntu 20.04/22.04/24.04 y Debian 11/12/13 (como root)
#
#  Uso:
#    bash vps-panel.sh                 registro del VPS (1a vez) + menu ("vpspanel")
#    bash vps-panel.sh --install-all   instala los protocolos que falten, sin menu (lo ya instalado no se toca)
#
#  Valores por defecto: banner SSH desactivado, auto-inicio del panel activado.
#  Cuentas SSH nuevas: contrasena xxxx, 30 dias y 1 conexion. En los campos con valor por
#  defecto ([30], [1]...) ENTER escribe ese valor en el campo para que quede a la vista.
#  Atajo "1.1" en el menu principal: crea al instante user1, user2, user3... (contrasena xxxx,
#  30 dias, 1 conexion) sin preguntar nada. La secuencia se guarda en /etc/vpspanel/quick.seq.
#  Atajo "1.2": cuentas de prueba prueba1, prueba2, prueba3... (contrasena xxxx, 3 conexiones) que
#  duran 24 horas exactas desde que se crean (no hasta medianoche). La hora exacta de cada una
#  queda en /etc/vpspanel/users.exp y la secuencia en /etc/vpspanel/test.seq.
#  Usuarios SSH: la opcion 2 elimina varios a la vez (1,5,6,9) y la 8 elimina todos. En la 2,
#  hasta 3 usuarios (DEL_NOWARN) se borran directo, sin advertencia; con mas de 3 sale la
#  advertencia y se esperan 3 segundos (DEL_WAIT_SEL). En la 8 la espera es de 7 (DEL_WAIT).
#  Opcion 0: toda pantalla con opciones o preguntas muestra "[0] > VOLVER" y el 0 vuelve a la anterior
#  sin cambiar nada (tambien en las preguntas de varios pasos: usuario, clave, dias, puertos...).
#  En LIMITE DE CONEXIONES el 0 tambien vuelve atras: para no limitar las conexiones se escribe 999.
#  Proxy de WebSocket, SOCKS, WS-ePro y SSL (vps-proxy.py): acepta como payload cualquier texto
#  ("GET / HTTP/1.1", "CF-RAY / HTTP/1.1", "HTTP/2.0  200"...), con o sin linea vacia al final (si no llega
#  nada mas en 1 s se da por completo). Responde 101 (o 200 en SOCKS) y pasa el resto al SSH; lo binario
#  (TLS, SOCKS5) y el banner SSH siguen directo. Al actualizar el panel, el archivo nuevo se instala solo al
#  abrirlo (HELPERS_V) y los proxies (vps-ws, vps-socks, vps-wsepro, SSL) que sigan con el motor anterior se
#  reinician solos (un corte de 1-2 s). Una VPS nueva no necesita nada: el motor se escribe antes de crear los
#  servicios.
#  Los puertos se cambian en Preparacion del sistema y se guardan en /etc/vpspanel/ports.conf
#    UDPCUSTOM_URL=<url> vpspanel      (opcional) usar otro binario de udp-custom
#    HCR_URL=<url> vpspanel            (opcional) usar otro hcr-server (por ejemplo, uno mas nuevo que publique ePro)
#    SLOWDNS_NS=<ns> vpspanel --install-all   (opcional) incluir SlowDNS sin preguntar
#
#  Instalacion desde cero (VPS nuevo): el panel espera a que terminen las actualizaciones
#  automaticas del sistema, actualiza la lista de paquetes, abre cada puerto en el firewall
#  (ufw, firewalld e iptables; servicio vps-firewall para que sigan abiertos al reiniciar) y
#  comprueba cada protocolo con una conexion real antes de darlo por activo.
#  Registro de errores: todo lo que hacen los comandos queda en /var/log/vpspanel/<protocolo>.log
#  y, si algo falla, el error real (salida del comando o journal del servicio) sale en pantalla.
#
#  Copias de seguridad (opcion 9): /var/backups/vpspanel, fuera de /etc/vpspanel. Actualizar,
#  reinstalar o cambiar el script no las toca y desinstalar las conserva salvo que pidas borrarlas.
#  Se crea una copia sola cada vez que cambian usuarios o configuracion (y una diaria), y otra antes
#  de actualizar, restaurar o desinstalar. Si el panel se instala de nuevo sin datos, recupera solo
#  los usuarios (con su contrasena, vencimiento y limite), los puertos, llaves y clientes.
#  Actualizar (opcion 8): con el enlace RAW del instalador nuevo (https). Antes se guardan los
#  datos y la version actual; si algo sale mal, "vps-rollback" vuelve a la version anterior.
#  Aviso de actualizacion: el panel revisa tu GitHub en segundo plano (al abrirse y, con el menu
#  abierto, cada 5 minutos). Si lo publicado es distinto de lo instalado, en el lugar de la opcion 8
#  aparece "ACTUALIZACION DISPONIBLE >>>": al pulsarla se descarga y se instala la ultima version
#  sin pedir el enlace, con la misma copia de seguridad y el mismo vps-rollback de siempre. No se
#  ofrece un archivo roto, que no sea VPS PANEL o de una version menor. GitHub tarda hasta 5 minutos
#  en servir un archivo recien subido. Sin internet no pasa nada: la opcion 8 sigue como siempre.
#    vpspanel --backup               crear una copia ahora
#    vpspanel --restore ARCHIVO      restaurar una copia (tambien una traida de otro VPS)
#    vpspanel --update [ENLACE]      actualizar el panel
#    vps-rollback                    volver a la version anterior del panel
#
#  Optimizacion de red (PREPARACION DEL SISTEMA > 17): se aplica sola. Buffers UDP de 16 MB para
#  UDP Custom, cola de red, conntrack, RPS (todos los nucleos procesan la red), BadVPN con 256
#  conexiones UDP por usuario (antes 64 y 20) con menos memoria, ventana de Dropbear segun la
#  RAM y TCP con BBR.
#  Muestra donde esta el cuello de botella de cada VPS y se puede deshacer.
#
#  Rendimiento y estabilidad (3.6.0):
#  - Proxy (WebSocket, SOCKS, WS-ePro y SSL): motor nuevo sin tareas intermedias, con uvloop
#    (python3-uvloop, opcional) y un proceso por nucleo segun la RAM. Hacia SSH/Dropbear sale desde
#    127.x.y.z (una direccion por cliente): el limite de Dropbear de 5 inicios de sesion a la vez por
#    IP ya no frena a todos los usuarios juntos.
#  - AUTO-REPARAR (PREPARACION DEL SISTEMA > 28, activado): cada minuto levanta los servicios caidos
#    y reinicia el que falle su prueba de conexion 3 veces seguidas (/var/log/vpspanel/watchdog.log).
#  - Menos cortes: al reinstalar o aplicar cambios un servicio solo se reinicia si algo cambio (o si
#    no responde) y el firewall solo se vuelve a poner si cambiaron sus reglas. En las VPN se ajusta
#    el MSS (evita paginas que no cargan).
#  - SSL recuerda las sesiones TLS (reconexion rapida) y detecta clientes caidos; Squid admite mas
#    conexiones y systemd lo levanta si se cae; V2Ray no registra cada conexion y aguanta mas las
#    conexiones sin trafico; OpenVPN TCP sin retardo (tcp-nodelay) y ChaCha20 primero sin AES.
#  - Red: buffers iniciales mas grandes y mas conexiones nuevas a la vez (se suma a lo de arriba).
#  - Limite de conexiones: una conexion de mas se corta a los 2-3 minutos (deja reconectar sin
#    cortar la sesion nueva mientras se cierra la caida).
#  - Panel mas rapido: estado de los servicios en una sola consulta, listas de cuentas sin lanzar un
#    programa por fila y la IP publica recordada 1 hora.
#  Al actualizar desde una version anterior estos ajustes se aplican solos a lo ya instalado: cada
#  servicio que cambia se reinicia una vez (sus usuarios se reconectan).
#
#  3.6.1: con varias sesiones abiertas solo una aplica cambios a la vez (la otra espera), lo que
#  corrige el aviso "cannot stat health.list.tmp". El diagnostico de red cuenta las perdidas UDP
#  despues de reiniciar los servicios y, con la CPU llena, muestra que programas la usan.
#
#  3.8.0: OPENVPN UDP (protocolo nuevo: PREPARACION DEL SISTEMA > [30]). Una conexion UDP real con las mismas
#  cuentas SSH del panel (usuario y contrasena; el vencimiento y el limite de las cuentas se respetan igual
#  que en OpenVPN TCP), para las apps que piden OpenVPN en UDP. Es un servicio aparte
#  (openvpn-server@server-udp, puerto 1194/udp, red 10.8.1.0/24, archivo del cliente
#  /etc/vpspanel/openvpn/cliente-udp.ovpn): OpenVPN TCP, UDP Custom, WireGuard y el resto no se tocan. UDP
#  Custom ya deja libre el 1194/udp; si no lo hiciera (o con otro puerto) se le excluye y se reinicia una vez.
#  INSTALAR TODOS LOS PROTOCOLOS (opcion 5 y --install-all) ahora instala SOLO lo que falta: lo que ya esta
#  instalado ni se reinstala ni se modifica (sin duplicados), y el protocolo nuevo se instala solo.
#
#  3.8.1: APT SIN MEMORIA. En un VPS con poca RAM y varios servicios activos, el sistema mataba a apt-get
#  ("Killed", codigo 137) y no se podia instalar nada. Ahora, SOLO si apt termina asi, el panel dice cuanta RAM
#  hay, activa un swap temporal de 1 GB (/vpspanel-apt.swap; no toca /etc/fstab ni el swap que ya exista) y
#  reintenta; al terminar lo quita. Si apt no falla, nada cambia. Swap permanente: PREPARACION DEL SISTEMA > 18.
#  3.8.2: el swap temporal solo se quita si la RAM libre alcanza para devolverle lo que tiene guardado; si no, se
#  queda activo hasta reiniciar (quitarlo con la RAM agotada hacia que el sistema matara el propio swapoff).
#
#  3.9.0: DISFRAZ VEIL para OpenVPN UDP (opcional: PREPARACION DEL SISTEMA > [30] > ACTIVAR DISFRAZ VEIL). Hay
#  operadores moviles que reconocen OpenVPN por su primer paquete y cortan el flujo (con Wi-Fi conecta, con datos
#  moviles no), mientras que UDP Custom pasa porque va cifrado y salta de puerto. VEIL hace lo mismo con OpenVPN:
#  un rele (vps-veil.py, servicio vpspanel-veil) escucha en una ventana de puertos UDP (por defecto 6000-6063),
#  abre los datagramas cifrados de Tunelo 1.5 o mas nuevo y se los pasa al OpenVPN UDP de siempre. Genera
#  /etc/vpspanel/openvpn/cliente-udp-veil.ovpn (con la clave). No instala nada que falte ni reinicia nada: UDP
#  Custom, OpenVPN UDP y el resto siguen igual; una regla de nat deja la ventana libre de UDP Custom (el rele la
#  repone solo). INSTALAR TODOS (5) no lo activa: es opcional. Quitarlo: [30] > QUITAR DISFRAZ VEIL.
#  3.9.1: VEIL ya no se come a UDP Custom. Los clientes de UDP Custom saltan por los puertos 1-9999 y algunos de sus
#  datagramas caian en la ventana del rele (6000-6063), que no los entendia y los descartaba. Ahora, si UDP Custom
#  esta instalado, el rele (FALLBACK en veil.conf) se los pasa tal cual y devuelve sus respuestas por el mismo
#  puerto de la ventana, como hacia el DNAT. En un VPS que ya tiene VEIL se aplica repitiendo [30] > ACTIVAR DISFRAZ
#  VEIL (conserva la clave y reinicia solo el rele). Nada mas cambia.
#
#  3.10.0: RENDIMIENTO. La interfaz no cambia.
#  - Motor nativo (vps-motor, en C; se compila solo al instalar) para WebSocket, SOCKS, WS-ePro y SSL. Tras el saludo
#    entrega la conexion a SSH y se quita de en medio: los datos ya no pasan dos veces por el VPS. SSL atiende TLS el
#    mismo, sin stunnel detras de otro proxy. Si no se puede compilar o no funciona en un VPS, siguen los motores de
#    siempre (vps-proxy.py y stunnel). Para forzarlos: touch /etc/vpspanel/motor.off y REPARAR el protocolo.
#  - Reiniciar WebSocket, SOCKS, WS-ePro o SSL (puerto, banner, certificado) ya no corta a los conectados.
#  - Cuentas de tunel por OpenSSH: sin sesion de escritorio (systemd --user) ni mensajes de bienvenida por cada
#    conexion (la mitad de RAM por usuario) y sin compresion (el trafico ya va cifrado).
#  - V2Ray: crear una cuenta muestra antes las que ya hay; crear, eliminar o vencer una ya no reinicia V2Ray.
#  - WireGuard: crear un cliente muestra antes los que ya hay. Eliminar una cuenta SSH corta tambien sus sesiones de
#    Dropbear.
#
#  4.0.0: RENDIMIENTO EN TODOS LOS PROTOCOLOS. La interfaz no cambia. Las cifras son medidas (3.10.0 -> 4.0.0).
#  - Un solo motor nativo (vps-motor) atiende ahora tambien Dropbear, BadVPN-UDPGW y VEIL. Cada servicio conserva su
#    programa de siempre como respaldo: si el motor falla en uno, solo ese vuelve al anterior (motor.off.CLAVE).
#  - SSH y Dropbear: las sesiones salen de un proceso ya cargado que se duplica (como hacen los servidores web), en vez de
#    arrancar un sshd entero por cliente: la mitad de RAM y un tercio menos de CPU por conexion. Si cambia la configuracion,
#    las llaves o el programa, el molde se rehace solo.
#  - Dropbear ya no rechaza inicios de sesion cuando muchos moviles comparten IP (su limite era 5 a la vez por IP).
#  - BadVPN-UDPGW: 256 conversaciones por usuario (antes 64), 4 veces mas paquetes por segundo y casi sin RAM por usuario; el
#    trafico pequeno (juegos, llamadas) ya no espera detras de las descargas. Con RAM de menos de 900 MB son 128.
#  - VEIL: el rele pasa de Python a C (la sexta parte de CPU por paquete), mismo formato, misma clave y mismos perfiles.
#  - OpenVPN: una clave equivocada ya no congela a los demas usuarios (hasta 2 segundos cada vez); un tercio menos de CPU en
#    UDP; el tope de 250 clientes pasa a 500, 1500 o 4000 segun la RAM. Los .ovpn entregados siguen valiendo.
#  - V2Ray: memoria por conexion segun la RAM del VPS y menos CPU. La lista de cuentas muestra tambien las creadas fuera del
#    panel, y una cuenta vencida deja de funcionar aunque la eliminacion automatica este apagada. El certificado de dominio
#    nuevo se pide con clave ECDSA (28 veces menos CPU al firmar cada conexion).
#  - SlowDNS y Psiphon: memoria segun la RAM del VPS. Squid: sin lo que un tunel no usa, y se instala sin esperas.
#  - Si el VPS cambia de RAM (otro plan) o sube de version del sistema, los ajustes y el motor se rehacen solos al abrir el
#    panel (o en la copia diaria).
#  - Firewall: las reglas se cambian de una sola vez (ningun puerto queda cerrado mientras tanto).
#  - Descargas y compilaciones: un paso que falla detiene la instalacion (antes una suma SHA256 distinta en Go no la paraba).
#  - Panel: las pantallas salen varias veces mas rapido.
#
#  4.1.0: UDP CUSTOM MUCHO MAS RAPIDO Y SIN LIMITES. La interfaz no cambia.
#  - Es el programa oficial de HTTP Custom (de su repositorio, commit fijo y SHA256), con sus mismos valores y sin los topes
#    de memoria que le puso la 4.0.0. El archivo no se modifica.
#  - El oficial tiene un fallo: si la app pide mas velocidad (RX) de la que da la linea del movil, reenvia cada vez mas y la
#    descarga se ahoga, hasta 0 Mbps. El acelerador (udp-acelera, se compila en el VPS) lo corrige en memoria al arrancar:
#    mide lo que entrega la linea de cada movil y va a esa velocidad, tanto si la app pide de mas como si pide de menos.
#    El limite es 1 Gbps por movil (o el RX de la app, si es mayor). Con lineas que cambian (4G) sube y baja en decimas.
#  - Subida: un movil que envia mas de lo que da su linea tampoco se ahoga. La velocidad de subida la sigue poniendo la app (TX).
#  - Menos CPU por MB: los paquetes salen en grupos (una sola llamada al sistema) y la ofuscacion usa las instrucciones SHA
#    del procesador.
#  - Si el programa no es exactamente el oficial, o el acelerador falla, UDP Custom sigue solo con el programa oficial.
#    Para apagarlo: touch /etc/vpspanel/motor.off.udp && systemctl restart udp-custom   (REPARAR lo vuelve a activar)
#
#  4.2.0: HCR TUNNEL (PREPARACION DEL SISTEMA > 31), el transporte nuevo de HTTP Custom. Lo demas no cambia.
#  - Es el servidor oficial (hcr-server de ePro, la version que admite la app nueva), comprobado con SHA256. Lleva el SSH en
#    muchas conexiones cortas, una por peticion, en vez de una larga. Se entra con las mismas cuentas SSH.
#  - Por defecto: puerto 8888, con y sin TLS a la vez (auto). El certificado es el del dominio (GEN DOMI/CERT-SSL) si lo hay;
#    si no, uno propio, y en la app hay que activar "Permitir inseguro".
#  - Corre con un usuario sin privilegios y admite miles de sesiones a la vez, tambien desde la misma IP (de fabrica: 32, y 16
#    por IP; los moviles de un operador comparten IP).
#  - Cada sesion SSH sale del vivero del motor nativo (un tercio menos de RAM por usuario), y cada respuesta sale con una
#    ventana inicial de 24 paquetes en vez de 10: en lineas simuladas, de un 16 a un 32 % mas de velocidad con 4G y fibra, e
#    igual con 3G. Si algo de esto no funciona en un VPS, HCR sigue sin ello.
#
#  4.3.0: USUARIO LEGENDARIO (PREPARACION DEL SISTEMA > 29): un usuario para unas 700 personas a la vez. Lo demas no cambia.
#  - Sin limite de conexiones y con la fecha de vencimiento que se elija, o SIN LIMITE (no vence nunca). Es una cuenta SSH (sirve
#    en todos los protocolos) y una de V2Ray con el mismo nombre: se crean, se renuevan, vencen y se eliminan juntas.
#  - Al eliminarlo o al vencer se desconecta a TODOS los que lo usan, tambien en UDP Custom y V2Ray (antes seguian dentro hasta
#    que se iban solos). Al cambiar la clave, si se quiere.
#  - Al crear el primero, el VPS se prepara para 700 conexiones (opcion 8: tambien se quita). Quitar el limite no bastaba. Los
#    cambios salen de poner 700 moviles simulados con el mismo usuario y buscar donde se atascaban:
#      SSH directo: de 700 a la vez entraban 534; ahora entran las 700.
#      V2Ray VMess, con 1000 conexiones nuevas por segundo: a los 2 minutos rechazaba casi todas; ahora falla 1 de cada 3.000, y
#      con menos de la mitad de RAM.
#      V2Ray VLESS: nuevo, en otro puerto y con las mismas cuentas. Un tercio menos de CPU que VMess.
#      WebSocket, SSL y SOCKS: con poca RAM libre las sesiones pasan a Dropbear (0,3 MB por persona en vez de 2,8).
#      CPU llena: cada servicio tiene su parte. Antes, cientos de sesiones SSH dejaban sin turno a UDP Custom.
#      UDP Custom y WebSocket ya aguantaban 700 a la vez sin cortes: no se tocan.
#  - Arreglado: con nombres de mas de 8 letras no se cumplia el limite de conexiones ni salian en el monitor; con AUTO-ELIMINAR
#    apagado una cuenta vencida seguia entrando por UDP Custom; y al recuperar una copia en un VPS nuevo no volvia V2Ray.
#
#  4.3.1: SSH YA NO SATURA EL PROCESADOR CON EL USUARIO LEGENDARIO. La interfaz no cambia.
#  - El modo de 700 personas subia las entradas de SSH a 1400, pero no su limite de archivos abiertos (1024 de fabrica). sshd
#    vigila un sitio por cada entrada posible: con mas sitios que archivos, el sistema rechaza la espera ("ppoll: Invalid
#    argument") y se quedaba dando vueltas sin parar: un nucleo al 100 % sin nadie conectado y el puerto 22 sin responder.
#    Ahora el limite sube a la vez y, si el VPS no deja subirlo, las entradas se ajustan a lo que cabe.
#    Medido con 2 nucleos y 700 entrando a la vez por SSH directo: entran las 700 en 17 s y, ya dentro, 0 % de CPU en reposo.
#  - El vigilante solo miraba si SSH estaba caido, y colgado seguia saliendo como activo: ahora prueba que responda, como con
#    los demas servicios, y si no lo reinicia (sin cortar a quien ya esta conectado).
#  - Se aplica solo al abrir el panel actualizado. Solo se reinicia SSH, y las sesiones abiertas siguen.
#
#  4.3.2: VMESS SIN SORPRESAS AL CAMBIAR DE PUERTO.
#  - VLESS viene apagado y el usuario legendario sale solo con VMess. Antes se encendia al preparar el VPS, en un puerto aparte
#    que muchos proveedores tienen cerrado, y su enlace salia el primero: parecia que el usuario no funcionaba. Al actualizar se
#    apaga donde estaba, sin cortar a los de VMess. Para encenderlo: PREPARACION DEL SISTEMA > V2RAY.
#  - Oracle, AWS y otros tienen un firewall propio, fuera del VPS, y el panel no avisaba: el cambio de puerto se hacia bien pero
#    no entraba nadie. Ahora, antes de cambiar un puerto y al instalar, comprueba si llega desde Internet y, si no, lo dice.
#  - Al crear una cuenta de V2Ray o ver los datos de un usuario legendario, el panel entra con ella por VMess y dice si funciona.
#  - Con dos sesiones del panel abiertas, la otra seguia con los puertos de antes: los daba en los enlaces y podia volver a
#    ponerlos. Ahora cada sesion toma los puertos nuevos antes de hacer nada.
#
#  Interfaz: replica el panel de referencia (colores RGB exactos, lineas de 53
#  columnas). Todo el aspecto visual esta en el bloque "Interfaz".
#    VPSPANEL_COLOR=256 vpspanel       terminal sin colores de 24 bits (aproximado)
#    VPSPANEL_COLOR=16  vpspanel       colores del tema de la terminal
# ======================================================================

set -u
shopt -s extglob
export DEBIAN_FRONTEND=noninteractive
export VPSPANEL_ACTIVE=1
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin${PATH:+:$PATH}

# ------------------------------ Configuracion -------------------------
VERSION=4.3.2
PREP_V=3      # version de la preparacion del sistema (se repite si cambia)
NAME_MAX=24        # largo maximo del nombre del VPS (se muestra en el titulo)
DEF_PASS=xxxx      # contrasena por defecto de las cuentas SSH (ENTER en el campo la escribe sola)
BASE=${VPSPANEL_BASE:-/etc/vpspanel}
LOG_DIR=${VPSPANEL_LOGDIR:-/var/log/vpspanel}   # registros de instalacion y errores
RUN_DIR=${VPSPANEL_RUN:-/run/vpspanel}          # estado temporal (se borra al reiniciar el VPS)
USERDB=$BASE/users.db
V2DB=$BASE/v2ray.db
BANNER=$BASE/banner
CERT=$BASE/cert.pem
DOMAIN_F=$BASE/domain
NAME_F=$BASE/vps.name
REG_F=$BASE/vps.reg
HIDE_F=$BASE/hide.conf     # partes del panel ocultas (una por linea: name, server, services)

# Atajo "1.1" del menu principal: cuentas user1, user2, user3... creadas sin preguntar nada
QUICK_PREFIX=user          # nombre base; el numero lo pone la secuencia
QUICK_PASS=xxxx            # contrasena fija
QUICK_DAYS=30              # dias de validez
QUICK_LIMIT=1              # conexiones simultaneas (igual que el valor por defecto de NUEVO USUARIO SSH)
SEQ_F=$BASE/quick.seq      # ultimo numero usado: la secuencia sigue despues de cerrar o reiniciar
QUICK_LOCK=$BASE/quick.lock  # candado: dos sesiones del panel no pueden tomar el mismo numero

# Atajo "1.2" del menu principal: cuentas de prueba prueba1, prueba2, prueba3... sin preguntar nada
TEST_PREFIX=prueba         # nombre base; el numero lo pone su propia secuencia
TEST_PASS=xxxx             # contrasena fija
TEST_HOURS=24              # duracion exacta en horas (24 = 1 dia): vence a esa hora, no a medianoche
TEST_LIMIT=3               # conexiones simultaneas
TEST_SEQ_F=$BASE/test.seq  # ultimo numero usado de prueba1, prueba2... (no se reutilizan)
PX_DB=$BASE/users.exp      # vencimiento exacto de las cuentas de prueba: usuario|segundos desde 1970
DB_LOCK=$BASE/cleanup.lock # candado de las bases de cuentas (el mismo de vps-cleanup: nunca escriben a la vez)

# Copias de seguridad y actualizaciones: fuera de $BASE, sobreviven a actualizar y reinstalar
BK_DIR=${VPSPANEL_BKDIR:-/var/backups/vpspanel}
BK_KEEP=30                 # copias automaticas que se conservan
BK_KEEP_EV=15              # copias manuales y de antes de actualizar, restaurar o desinstalar
BK_FORMAT=1                # formato de las copias (MANIFEST: format=1)
SCRIPT_BK=$BK_DIR/scripts  # versiones anteriores del panel (vps-rollback)
PANEL_BIN=${VPSPANEL_BIN:-/usr/local/bin/vpspanel}
HELPERS_V=14               # version de los ayudantes (vps-proxy.py, cron...) y ajustes de servicios: si cambia, se aplican solos
# Enlace RAW del instalador en tu repositorio: en ACTUALIZAR PANEL basta con ENTER. Si alguna vez
# actualizas desde otro enlace, el panel recuerda ese (/etc/vpspanel/update.url) y lo usa primero.
UPDATE_URL='https://raw.githubusercontent.com/kevinred09/vps-panel-happyservers/main/vps-panel.sh'
HCR_BIN_URLS=(https://raw.githubusercontent.com/zuri360/hcr/e75b4144812a6185ff989f438e6a9675d79ec631/hcr-server
              https://raw.githubusercontent.com/Lacasot8/Epro/5da42ad744a8cde3044ae3fefad4ab5effdf4ef5/bin/hcr-server
              https://raw.githubusercontent.com/Lacasx1/Rag/57da86d64b34971da5406d4cff0073446c7d4ee9/assets/hcr-server-linux-amd64.tar.gz
              https://raw.githubusercontent.com/CT40-77/Rag/0b959d674569f2516b3e6fb78d80c5b6946546bd/assets/hcr-server-linux-amd64.tar.gz
              "${UPDATE_URL%/*}/hcr-server")     # ver HCR_BIN_SHA256
# Aviso de version nueva: lo ultimo que se vio en GitHub se guarda en /run (se borra al reiniciar y
# no entra en las copias de seguridad). UPD_EVERY: segundos minimos entre dos revisiones.
UPD_EVERY=300
UPD_DIR=${VPSPANEL_UPDDIR:-/run/vpspanel}
UPD_AVAIL=$UPD_DIR/avail   # "sha256 version" de lo publicado (no existe si lo publicado no sirve)
UPD_STAMP=$UPD_DIR/stamp   # hora (en segundos) de la ultima revision

# Optimizacion de red (ver el bloque "Optimizacion de red")
NETOPT_V=3                 # version de la optimizacion: si cambia, se vuelve a aplicar sola
NETOPT_CONF=/etc/sysctl.d/60-vpspanel-red.conf   # el /etc/sysctl.conf del administrador sigue mandando
NETOPT_MODS=/etc/modules-load.d/vpspanel.conf     # modulos que se cargan antes de aplicar los ajustes
NETOPT_HASH=/etc/modprobe.d/vpspanel.conf         # tamano de la tabla de conntrack al cargar el modulo
NETOPT_ORIG=$BASE/netopt.orig                     # valores que tenia el sistema (para deshacer)
UDP_RESERVA=/etc/sysctl.d/60-vpspanel-udp.conf    # puertos del panel apartados (ver udp_reserve)
BADVPN_CONNS=64            # conexiones UDP por usuario en BadVPN con la optimizacion (40 con menos de 1 GB; sin ella, 20)
BADVPN_MTU=16384           # datagrama maximo de BadVPN (por defecto 65520). Debe superar la MTU de la TUN de las apps
                           # (1500 o 9000): un datagrama mayor no se descarta, udpgw corta la sesion UDP del usuario

DEL_WAIT=7                 # segundos de espera con la advertencia antes de eliminar TODAS las cuentas (opcion 8)
DEL_WAIT_SEL=3             # segundos de espera con la advertencia al eliminar varias cuentas (opcion 2)
DEL_NOWARN=3               # opcion 2: hasta este numero de cuentas se borran directo, sin advertencia
V2CFG=/usr/local/etc/v2ray/config.json
V2PATH=/v2ray
V2TLS_DIR=${V2CFG%/*}/tls      # copia del certificado del dominio que V2Ray (usuario nobody) puede leer
V2TLS_ON=$BASE/v2tls.on        # existe si V2Ray atiende TLS con el certificado del dominio

PORT_DROPBEAR=${PORT_DROPBEAR:-110}
PORT_SSL=${PORT_SSL:-443}
PORT_WS=${PORT_WS:-80}
PORT_V2RAY=${PORT_V2RAY:-8080}
PORT_BADVPN=${PORT_BADVPN:-7300}
PORT_SQUID=${PORT_SQUID:-3128}
PORT_UDP=${PORT_UDP:-36712}
PORT_SLOWDNS=${PORT_SLOWDNS:-5300}
PORT_SOCKS=${PORT_SOCKS:-8880}       # SOCKS Python (proxy HTTP/SOCKS5 -> SSH)
PORT_WSEPRO=${PORT_WSEPRO:-2082}     # WS-ePro (WebSocket -> Dropbear o SSH)
PORT_OVPN=${PORT_OVPN:-1194}         # OpenVPN (TCP)
PORT_OVPNUDP=${PORT_OVPNUDP:-1194}   # OpenVPN UDP (el 1194/udp y el 1194/tcp son puertos distintos: pueden coincidir)
PORT_WG=${PORT_WG:-51820}            # WireGuard (UDP)
PORT_PSIPHON=${PORT_PSIPHON:-3001}   # Psiphon: OSSH en este puerto y MEEK en el siguiente
PORT_HCR=${PORT_HCR:-8888}           # HCR Tunnel (TCP): con y sin TLS en el mismo puerto
PORT_VLESS=${PORT_VLESS:-2052}       # VLESS por WebSocket en V2Ray (viene apagado; solo con el modo del usuario legendario)
UDPCUSTOM_URL=${UDPCUSTOM_URL:-}

# Puertos personalizables (Protocolos > Cambiar puerto). PVAR: variable de cada protocolo.
declare -A PVAR=([dropbear]=PORT_DROPBEAR [ssl]=PORT_SSL [badvpn]=PORT_BADVPN [ws]=PORT_WS
                 [squid]=PORT_SQUID [v2ray]=PORT_V2RAY [udp]=PORT_UDP [slowdns]=PORT_SLOWDNS
                 [socks]=PORT_SOCKS [wsepro]=PORT_WSEPRO [openvpn]=PORT_OVPN [wireguard]=PORT_WG
                 [psiphon]=PORT_PSIPHON [ovpnudp]=PORT_OVPNUDP [hcr]=PORT_HCR [vless]=PORT_VLESS)
declare -A PDEF=([dropbear]=110 [ssl]=443 [badvpn]=7300 [ws]=80
                 [squid]=3128 [v2ray]=8080 [udp]=36712 [slowdns]=5300
                 [socks]=8880 [wsepro]=2082 [openvpn]=1194 [wireguard]=51820 [psiphon]=3001 [ovpnudp]=1194 [hcr]=8888 [vless]=2052)
PORT_KEYS=(dropbear ssl ws squid v2ray badvpn udp slowdns socks wsepro openvpn wireguard psiphon ovpnudp hcr)

# UDP Custom: binario oficial de HTTP Custom (x86_64), descargado automaticamente. La URL apunta a un commit
# exacto del repositorio (no a "main") y el archivo se verifica con SHA256 antes de
# instalarlo, asi no puede cambiar sin que el panel se entere.
UDP_BIN_URL=https://raw.githubusercontent.com/http-custom/udp-custom/fcf839259e623af001cfa85fe1e1e343c58df264/bin/udp-custom-linux-amd64
UDP_BIN_URL2=https://raw.githubusercontent.com/Rerechan02/UDP/d0ebcc4b65a4ac3dffc3739df402a36d7297ef08/bin/udp-custom-linux-amd64   # el mismo archivo, por si el oficial no responde
UDP_BIN_SHA256=2a1b5584c7947feb5a02e847e09795751024f63ce7137a353c2b9c2a4282d636

# Psiphon (psiphond oficial de Psiphon-Labs, x86_64): commit fijo y SHA256 verificado.
PSIPHON_URL=https://raw.githubusercontent.com/Psiphon-Labs/psiphon-tunnel-core-binaries/0f968b4dd6981b75aad9c72b51e39edfefec52ff/psiphond/psiphond
PSIPHON_SHA256=073769485c5b5817e042f7f0e9a51a1b09cd1050ccb61d667f62038874d7db43

# HCR Tunnel: servidor oficial de HTTP Custom (hcr-server 0.1.29 - Patch 1, x86_64). ePro lo publica solo en su Telegram
# (t.me/ePro_Dev_Team), asi que se baja de copias en GitHub (commit fijo) y solo se instala si su SHA256 es el del archivo
# oficial. Si alguna vez desaparecen todas, sube el archivo "hcr-server" junto a tu vps-panel.sh: tambien se busca ahi.
HCR_BIN_SHA256=d752aba7081672cc54ec97e4e21d5fe21ec33a2f4872c753e2638aec5beee124
HCR_URL=${HCR_URL:-}

SSH_PORT=$( { sshd -T 2>/dev/null || cat /etc/ssh/sshd_config; } 2>/dev/null | awk 'tolower($1)=="port"{print $2; exit}')
SSH_PORT=${SSH_PORT:-22}

# V2Ray: se descarga el ultimo release oficial sin usar la API de GitHub (que limita a 60
# consultas por hora por IP y hace fallar la instalacion) y se verifica con su .dgst (SHA256).
V2_RELEASE=https://github.com/v2fly/v2ray-core/releases/latest/download
BADVPN_REPO=https://github.com/ambrop72/badvpn.git
DNSTT_REPO=https://www.bamsoftware.com/git/dnstt.git
DNSTT_COMMIT=0c5c52a57d899c05428c116898941761a2ed83c2
GO_VERSION=1.23.12                  # Go oficial (para compilar dnstt y wireguard-go), verificado con SHA256
declare -A GO_SHA256=([amd64]=d3847fef834e9db11bf64e3fb34db9c04db14e068eeb064f49af747010454f90
                      [arm64]=52ce172f96e21da53b1ae9079808560d49b02ac86cecfa457217597f9bc28ab3)
WGGO_REPO=https://git.zx2c4.com/wireguard-go   # WireGuard en espacio de usuario (kernels sin WireGuard)
WGGO_TAG=0.0.20250522

OVPN_DIR=/etc/openvpn/server        # OpenVPN propio del panel (usuario/contrasena = cuentas SSH)
OVPN_NET=10.8.0.0/20                # 4091 direcciones (antes /24: el tope real eran 250 clientes)
OVPN_UDP_NET=10.8.16.0/20           # red de OpenVPN UDP (distinta de la de TCP: los dos pueden estar activos a la vez)
OVPN_MASK=255.255.240.0
WG_CONF=/etc/wireguard/wg0.conf
WG_NET=10.66.66                     # red de WireGuard: servidor .1, clientes .2 a .254
PSI_DIR=$BASE/psiphon
HCR_BIN=/usr/local/bin/hcr-server
HCR_CONF=$BASE/hcr.conf             # modo de transporte, trama y espera de HCR
HCR_DIR=/usr/local/etc/hcr          # certificado de HCR, en una carpeta que puede leer su usuario (vpshcr)
HCR_SSH=127.0.0.1:65022             # entrada interna de HCR a SSH (motor nativo); fuera de los puertos que reparte el kernel
VEIL_DIR=$BASE/veil                 # disfraz VEIL de OpenVPN UDP (ver el bloque "Disfraz VEIL"): clave y ventana de puertos
VEIL_UNIT=vpspanel-veil
VEIL_UNITFILE=/etc/systemd/system/$VEIL_UNIT.service
VEIL_WIN=${VEIL_WIN:-6000-6063}     # ventana de puertos UDP del rele; solo al activarlo (despues manda la guardada)
MOTOR=/usr/local/lib/vpspanel/vps-motor      # motor nativo: proxys, Dropbear, UDPGW y VEIL (ver install_motor)
MOTOR_LIB=/usr/local/lib/vpspanel/vivero.so  # duplica un sshd/dropbear ya cargado en vez de arrancar uno por cliente
MOTOR_SRC=/usr/local/share/vpspanel/vps-motor.c
UDP_ACEL=/usr/local/lib/vpspanel/udp-acelera.so      # acelerador del UDP Custom oficial (ver udp_acel)
UDP_ACEL_SRC=/usr/local/share/vpspanel/udp-acelera.c
MOTOR_OLD=/usr/local/bin/vps-motor           # el de la 3.10.0 (otra ruta: asi vps-rollback no deja servicios sin motor)
V2API=/run/v2ray/api.sock           # V2Ray admite cambios de cuentas en marcha por este socket (solo root y V2Ray)
SSL_SOCK=/run/vps-sslws/ssl.sock    # proxy interno de SSL (SSH directo o payload dentro de TLS)

# Usuario legendario (ver el bloque "Usuario legendario")
LEG_N=700                           # personas a la vez, con el mismo usuario, para las que se prepara el VPS
LEG_USER=legendario                 # nombre que se propone al crearlo
LEG_DB=$BASE/legendario.db          # sus nombres, uno por linea (clave, fecha y limite estan en users.db, como los demas)
LEG_ON=$BASE/legendario.on          # existe si el VPS esta preparado para LEG_N personas
V2VLESS=$BASE/vless.on              # existe si se encendio VLESS (viene apagado: con VMess basta)
NUNCA=9999-12-31                    # asi se guarda "no vence nunca" en users.db: lo entienden las copias y las versiones anteriores
LOCKED_F=$BASE/vencidas             # cuentas que se bloquearon al vencer (con AUTO-ELIMINAR apagado): al renovarlas se abren
V2BIN7=/usr/local/lib/vpspanel/legendario/v2ray      # copia de V2Ray con la lista contra repeticiones ampliada (v2_leg_bin)
V2DROP=/etc/systemd/system/v2ray.service.d/legendario.conf

declare -A SVC=(
  [ssh]=ssh
  [dropbear]=vps-dropbear
  [ssl]=vps-stunnel
  [badvpn]=vps-badvpn
  [ws]=vps-ws
  [squid]=squid
  [v2ray]=v2ray
  [udp]=udp-custom
  [slowdns]=vps-slowdns
  [openvpn]=openvpn-server@server
  [ovpnudp]=openvpn-server@server-udp
  [wireguard]=wg-quick@wg0
  [socks]=vps-socks
  [wsepro]=vps-wsepro
  [psiphon]=vps-psiphon
  [hcr]=vps-hcr
)
declare -A INST=(
  [dropbear]=inst_dropbear
  [ssl]=inst_ssl
  [badvpn]=inst_badvpn
  [ws]=inst_ws
  [squid]=inst_squid
  [v2ray]=inst_v2ray
  [udp]=inst_udp
  [slowdns]=inst_slowdns
  [openvpn]=inst_openvpn
  [ovpnudp]=inst_ovpnudp
  [wireguard]=inst_wireguard
  [socks]=inst_socks
  [psiphon]=inst_psiphon
  [wsepro]=inst_wsepro
  [hcr]=inst_hcr
)
PROTO_KEYS=(dropbear ssl badvpn ws squid v2ray udp slowdns openvpn wireguard socks psiphon wsepro)
PROTO_NAMES=("DROPBEAR" "SSL" "BADVPN" "WEBSOCKET" "SQUID"
             "V2RAY" "UDP CUSTOM" "SLOWDNS" "OPENVPN" "WIREGUARD"
             "SOCKS PYTHON" "PSIPHON" "WS-EPRO")
# La cuadricula del menu PREPARACION DEL SISTEMA numera los primeros MENU_N protocolos (1..13): los numeros 14 a 28
# ya son de las configuraciones rapidas (29: USUARIO LEGENDARIO). Los protocolos que se agregan despues tienen su propio numero
# fuera de la cuadricula (OPENVPN UDP = 30, HCR TUNNEL = 31) y asi ningun numero del menu cambia de lugar.
MENU_N=${#PROTO_KEYS[@]}
PROTO_KEYS+=(ovpnudp hcr)
PROTO_NAMES+=("OPENVPN UDP" "HCR TUNNEL")

# ------------------------------ Interfaz ------------------------------
# Todo el aspecto visual esta en este bloque. Replica el panel de referencia:
#   - lineas "=" y "-" rojas de 53 columnas; titulos en blanco (secciones en naranja)
#   - menus con el formato "[1] > TEXTO" y estados [ON] verde / [OFF] rojo
#   - botones con fondo de color (gris, rojo y azul)
#   - titulo del panel (nombre del VPS) en blanco entre las lineas rojas, como cada pantalla
# Colores: por defecto RGB de 24 bits (los mismos de la referencia). Si tu terminal no
# los admite (PuTTY viejo, JuiceSSH, ConnectBot, Terminal de macOS):
#     VPSPANEL_COLOR=256 vpspanel     colores aproximados de 256
#     VPSPANEL_COLOR=16  vpspanel     colores del tema de la terminal
#   o dejalo fijo:  echo 256 > /etc/vpspanel/color.conf
# El simbolo de grado de las tablas y los circulos de estado se escriben como bytes UTF-8
# (\x..): el archivo sigue siendo ASCII. No hay emojis en ningun menu.

ANCHO=53       # ancho de las lineas (igual que la referencia)
FW=12          # ancho de las etiquetas de field() (algunas pantallas lo cambian)
VL=0           # largo visible del ultimo texto medido con vlen()
CMODE=24       # modo de color: 24 (RGB), 256 o 16
MON=(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)

c256() {   # r g b -> C256 = indice de la paleta xterm de 256 colores mas cercano
  local r=$1 g=$2 b=$3 mx mn a rq gq bq
  mx=$r; (( g > mx )) && mx=$g; (( b > mx )) && mx=$b
  mn=$r; (( g < mn )) && mn=$g; (( b < mn )) && mn=$b
  if (( mx - mn < 10 )); then                       # gris: rampa de grises
    a=$(( (r + g + b) / 3 ))
    if (( a < 8 )); then C256=16
    elif (( a > 246 )); then C256=231
    else C256=$(( 232 + (a - 8) / 10 )); fi
    return
  fi
  rq=$(( r < 48 ? 0 : r < 115 ? 1 : (r - 35) / 40 ))
  gq=$(( g < 48 ? 0 : g < 115 ? 1 : (g - 35) / 40 ))
  bq=$(( b < 48 ? 0 : b < 115 ? 1 : (b - 35) / 40 ))
  C256=$(( 16 + 36 * rq + 6 * gq + bq ))
}

c_fg() {   # variable r g b ansi16  -> deja en la variable el color de texto (negrita) segun el modo
  case $CMODE in
    24)  printf -v "$1" '\e[1;38;2;%d;%d;%dm' "$2" "$3" "$4" ;;
    256) c256 "$2" "$3" "$4"; printf -v "$1" '\e[1;38;5;%dm' "$C256" ;;
    *)   printf -v "$1" '\e[%sm' "$5" ;;
  esac
}

c_bt() {   # variable  r g b  r g b  ansi16  -> texto + fondo (botones y resaltados)
  local t
  case $CMODE in
    24)  printf -v "$1" '\e[1;38;2;%d;%d;%d;48;2;%d;%d;%dm' "$2" "$3" "$4" "$5" "$6" "$7" ;;
    256) c256 "$2" "$3" "$4"; t=$C256; c256 "$5" "$6" "$7"; printf -v "$1" '\e[1;38;5;%d;48;5;%dm' "$t" "$C256" ;;
    *)   printf -v "$1" '\e[%sm' "$8" ;;
  esac
}

init_ui() {   # colores: solo si la salida es una terminal (VPSPANEL_COLOR=... los fuerza)
  local mode=${VPSPANEL_COLOR:-}
  [[ -z $mode && -s $BASE/color.conf ]] && mode=$(head -c 16 "$BASE/color.conf" | tr -dc '0-9A-Za-z')
  # los iconos y el simbolo de grado son UTF-8: si la sesion no lo es, se fuerza C.UTF-8
  [[ $(locale charmap 2>/dev/null) == UTF-8 ]] || { export LC_ALL=C.UTF-8; } 2>/dev/null
  if [[ ( -t 1 || -n ${VPSPANEL_COLOR:-} ) && -z ${NO_COLOR:-} && ${TERM:-dumb} != dumb ]]; then
    case ${mode,,} in
      16|ansi)                 CMODE=16 ;;
      256)                     CMODE=256 ;;
      24|true|truecolor|24bit) CMODE=24 ;;
      *) case ${TERM:-} in linux|vt*|ansi|cons*|screen|screen.*) CMODE=16 ;; *) CMODE=24 ;; esac ;;
    esac
    RST=$'\e[0m'
    #            R   G   B  ansi16
    c_fg RED 242  78  80 '1;31'     # lineas, flechas, etiquetas de puertos, [OFF], peligro
    c_fg GRN 0 132  99 '1;32'     # numeros [1], [ON], valores
    c_fg BLU 32 145 246 '1;94'     # etiquetas (S.O:, RAM:, CPU:...)
    c_fg DBL 8  99 159 '0;34'     # azul oscuro
    c_fg WHT 255 255 255 '1;37'     # texto de los menus
    c_fg YEL 236 168  85 '1;33'     # secciones, avisos y pregunta del menu principal
    c_fg LYE 253 196 125 '1;93'     # amarillo claro (cabeceras de tabla, opciones destacadas)
    c_fg PNK 210  84 154 '1;35'     # IP
    c_fg GRY 141 145 165 '0;37'     # gris
    MAG=$PNK
    #                texto (R G B)   fondo (R G B)   ansi16
    c_bt BTN_GRAY 226 227 232  141 145 165 '30;47'     # boton gris   (SALIR DEL VPS)
    c_bt BTN_RED 226 227 232  242  78  80 '1;37;41'   # boton rojo   (VOLVER, SALIR DEL SCRIPT)
    c_bt BTN_REDW 255 255 255  242  78  80 '1;37;41'   # boton rojo con texto blanco (menus SSH)
    c_bt BTN_BLUE 226 227 232    8  99 159 '1;37;44'   # boton azul   (REBOOT VPS)
    c_bt HL_GRY 255 255 255  141 145 165 '1;30;47'   # resaltado gris (PREPARACION DEL SISTEMA)
  else
    RST=''; RED=''; GRN=''; BLU=''; DBL=''; WHT=''; YEL=''; LYE=''; PNK=''; GRY=''; MAG=''
    BTN_GRAY=''; BTN_RED=''; BTN_REDW=''; BTN_BLUE=''; HL_GRY=''
  fi
  MK_ON=$'\xe2\x97\x89'; MK_OFF=$'\xe2\x97\x8b'   # marcas de estado: activo / inactivo
  rep EQ = "$ANCHO"; rep DASH - "$ANCHO"
}

rep()  { local s; printf -v s '%*s' "$3" ''; printf -v "$1" '%s' "${s// /$2}"; }   # variable caracter n -> lo repite n veces
vlen() {   # texto  ->  VL = largo visible (sin colores)
  local IFS=$'\e' p t
  local -a a
  [[ $1 == *$'\e'* ]] || { VL=${#1}; return 0; }
  set -f; a=($1); set +f                          # un trozo por color: 40 veces mas rapido que quitarlos con un patron
  VL=${#a[0]}
  for p in "${a[@]:1}"; do
    t=${p%%m*}
    if [[ $t == '['*([0-9\;]) ]]; then VL=$(( VL + ${#p} - ${#t} - 1 )); else VL=$(( VL + ${#p} + 1 )); fi
  done
}
cls()  { [[ -t 1 ]] && printf '\e[H\e[2J\e[3J'; return 0; }                # limpia la pantalla

# ---- Lineas y titulos ------------------------------------------------
line_eq()   { printf '%s%s%s\n' "$RED" "$EQ" "$RST"; }     # ====================
line_dash() { printf '%s%s%s\n' "$RED" "$DASH" "$RST"; }   # --------------------

center() {   # texto [color]  ->  texto centrado en la linea
  local pad=$(( (ANCHO - ${#1}) / 2 ))
  (( pad < 0 )) && pad=0
  printf '%*s%s%s%s\n' "$pad" '' "${2:-$WHT}" "$1" "$RST"
}

title()      { line_eq; center "$1" "${2:-$WHT}"; line_eq; }   # barra, titulo, barra
brand()      { title "${1^^}" "$WHT"; }                       # titulo del panel: nombre del VPS en blanco
sub_header() { cls; title "$1" "${2:-}"; }                     # pantalla nueva con titulo

section() {   # texto  ->  ============ TEXTO ============
  local n=$(( ANCHO - ${#1} - 2 )) l r
  (( n < 2 )) && n=2
  l=$(( n / 2 )); r=$(( n - l ))
  printf '%s%s%s %s %s%s%s\n' "$RED" "${EQ:0:l}" "$YEL" "$1" "$RED" "${EQ:0:r}" "$RST"
}

# ---- Menus -----------------------------------------------------------
item_m() {   # numero texto [color]  ->  " [1] > TEXTO"   (menu principal)
  printf ' %s[%s]%s %s>%s %s%s%s\n' "$GRN" "$1" "$RST" "$RED" "$RST" "${3:-$WHT}" "$2" "$RST"
}

item() {   # numero texto [color]  ->  "  [1] > TEXTO"   (submenus: numero alineado a la derecha)
  printf ' %s%4s%s %s>%s %s%s%s\n' "$GRN" "[$1]" "$RST" "$RED" "$RST" "${3:-$WHT}" "$2" "$RST"
}

onoff() {   # comando [args]  ->  ST = [ON] verde si el comando tiene exito, [OFF] rojo si no
  if "$@"; then ST="${GRN}[ON]${RST}"; else ST="${RED}[OFF]${RST}"; fi
}

ON_W=0   # ancho del texto de item_on (para alinear los estados de un mismo menu)
item_on() {   # numero texto comando [args]  ->  opcion con su estado al final
  local n=$1 t=$2; shift 2
  printf -v t '%-*s' "$ON_W" "$t"
  onoff "$@"
  item "$n" "$t $ST"
}

menu_end() {   # [texto] [estilo]  ->  pie de los submenus: "[0] > VOLVER" (boton rojo)
  line_eq
  item 0 "${1:-VOLVER}" "${2:-$BTN_RED}"
  line_eq
}

menu_end1() {   # como menu_end, para cuando la barra del titulo ya esta justo arriba (evita la linea doble)
  item 0 "${1:-VOLVER}" "${2:-$BTN_RED}"
  line_eq
}

# ---- Datos en columnas -----------------------------------------------
prow() {   # ETIQUETA puerto [ETIQUETA puerto]  ->  fila con uno o dos puertos ("ETIQUETA: puerto", columnas 1 y 21)
  if (( $# > 2 )); then cols "1:$RED$1:$RST $GRN$2$RST" "21:$RED$3:$RST $GRN$4$RST"
  else cols "1:$RED$1:$RST $GRN$2$RST"; fi
}
field() { printf ' %s%-*s%s %s%s%s\n' "$BLU" "$FW" "$1" "$RST" "${3:-$WHT}" "$2" "$RST"; }  # ETIQUETA valor [color]

cols() {   # "col:celda" ...  ->  celdas colocadas en columnas fijas (col = posicion del primer caracter)
  local out='' cur=0 spec c cell n sp
  for spec in "$@"; do
    c=${spec%%:*}; cell=${spec#*:}
    n=$(( c - cur )); (( n < 0 )) && n=0
    printf -v sp '%*s' "$n" ''
    out+=$sp$cell
    vlen "$cell"; cur=$(( cur + n + VL ))
  done
  printf '%s\n' "$out"
}

# ---- Mensajes y entrada ----------------------------------------------
msg()  { printf ' %s%-7s%s %s\n' "$1" "$2" "$RST" "$3"; }   # color etiqueta texto
info() { msg "$BLU" '[INFO]'  "$*"; }
ok()   { msg "$GRN" '[OK]'    "$*"; }
warn() { msg "$YEL" '[AVISO]' "$*"; }
err()  { msg "$RED" '[ERROR]' "$*" >&2; }

pause() {
  local t='>> Presione enter para continuar <<' _
  printf '\n%*s%s%s%s' $(( (ANCHO - ${#t}) / 2 )) '' "$YEL" "$t" "$RST"
  read -r _
}

rd() { local p=$1; shift; read -rp " ${WHT}${p}${RST}" "$@"; }   # pregunta: rd "TEXTO: " variable (nunca "p")

rd_def() {   # texto variable defecto  ->  pregunta; ENTER en el campo vacio escribe el valor por defecto
  local t=$1 v
  printf ' %s%s%s ' "$WHT" "$t" "$RST"
  read -r v || return 1
  if [[ -z $v ]]; then
    v=$3
    # sube a la linea de la pregunta y escribe el valor en el campo, a continuacion del texto
    [[ -t 1 ]] && printf '\e[1A\r\e[%dC%s\n' "$(( ${#t} + 2 ))" "$v"
  fi
  printf -v "$2" '%s' "$v"
}
rd_pass() { rd_def "$1" "$2" "$DEF_PASS"; }   # contrasena: ENTER escribe xxxx

# Entradas con 0 = volver: devuelven 3 si se escribe 0 (o se cierra la entrada). Los menus no piden
# ENTER cuando una accion devuelve 3: vuelven directo a la pantalla anterior sin cambiar nada.
# Igual que rd y rd_def, la variable destino no puede llamarse "p" (rd0) ni "t" o "v" (rd_def0).
rd0()      { rd "$@" || return 3; [[ ${!2} == 0 ]] && return 3; return 0; }
rd_def0()  { rd_def "$@" || return 3; [[ ${!2} == 0 ]] && return 3; return 0; }
rd_pass0() { rd_def0 "$1" "$2" "$DEF_PASS"; }

ask() {   # variable [estilo]  ->  pide la opcion del menu (los numeros se normalizan: 01 pasa a 1)
  local r txt='Seleccione una Opcion:' col=$WHT
  case ${2:-} in
    m) col=$YEL ;;                            # menu principal: naranja
    u) txt='SELECCIONE UNA OPCION:' ;;        # menus de cuentas: mayusculas
  esac
  printf ' %s%s%s ' "$col" "$txt" "$RST"
  read -r r || return 1
  ports_fresh
  [[ $r =~ ^[0-9]+$ ]] && r=$(( 10#$r ))
  printf -v "$1" '%s' "$r"
}

spin() {   # mensaje comando [args...]  ->  ejecuta el comando mostrando "Mensaje..." animado
  local text=$1 pid i=0 rc; shift
  local -a dots=('   ' '.  ' '.. ' '...')
  if [[ ! -t 1 ]]; then info "$text..."; "$@" >>"${SPIN_LOG:-/dev/null}" 2>&1 </dev/null; return $?; fi
  "$@" >>"${SPIN_LOG:-/dev/null}" 2>&1 </dev/null &
  pid=$!
  printf '\e[?25l'
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r %s%-7s%s %s%s' "$BLU" '[INFO]' "$RST" "$text" "${dots[i % 4]}"
    i=$(( i + 1 )); sleep 0.3
  done
  wait "$pid"; rc=$?
  printf '\r\e[K\e[?25h'
  return $rc
}

# ------------------------------ Utilidades ----------------------------
init_fs() {
  mkdir -p "$BASE" "$LOG_DIR"
  chmod 700 "$LOG_DIR" 2>/dev/null
  local f
  for f in "$USERDB" "$V2DB" "$PX_DB"; do   # sin cambiar su fecha: asi no parece que los datos cambiaron
    [[ -e $f ]] || : >> "$f"
  done
  chmod 600 "$USERDB" "$V2DB" "$PX_DB"
  # restos de escrituras cortadas (un corte nunca deja la base a medias: se escribe en .tmp-*)
  find "$BASE" -maxdepth 2 -name '.tmp-*' -mmin +10 -delete 2>/dev/null
  return 0
}

public_ip() {   # IP publica; se recuerda 1 hora para no consultarla en cada apertura del panel
  local ip='' t='' now f=$RUN_DIR/ip re='^[0-9]+(\.[0-9]+){3}$'
  printf -v now '%(%s)T' -1
  if { read -r t ip < "$f"; } 2>/dev/null && [[ $t =~ ^[0-9]+$ && $ip =~ $re ]] && (( now >= t && now - t < 3600 )); then
    echo "$ip"; return 0
  fi
  ip=$(curl -4fsS --max-time 4 https://api.ipify.org 2>/dev/null | tr -d '[:space:]')
  [[ $ip =~ $re ]] || ip=$(curl -4fsS --max-time 4 https://ipv4.icanhazip.com 2>/dev/null | tr -d '[:space:]')
  [[ $ip =~ $re ]] || return 1
  run_dir && { echo "$now $ip" > "$f"; } 2>/dev/null
  echo "$ip"
}
init_env() {
  local ip=${VPSPANEL_IP:-}
  [[ -n $ip ]] || ip=$(public_ip) || ip=$(hostname -I 2>/dev/null | awk '{print $1}')
  IP=$ip
  OS_NAME=$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d'"' -f2)
  OS_NAME=${OS_NAME:-Linux}
  OS_NAME=${OS_NAME% \(*}; OS_NAME=${OS_NAME/GNU\/Linux /}   # "Debian GNU/Linux 12 (bookworm)" -> "Debian 12"
  OS_NAME=${OS_NAME% LTS}                                  # "Ubuntu 20.04.6 LTS" -> "Ubuntu 20.04.6"
}

preflight() {
  [[ $EUID -eq 0 ]] || { echo "Ejecuta como root."; exit 1; }
  command -v systemctl >/dev/null 2>&1 || { echo "Se requiere systemd."; exit 1; }
}

vps_name() { local n=''; { IFS= read -r n < "$NAME_F"; } 2>/dev/null; printf '%s\n' "$n"; }

# Vista del panel: el nombre, los datos del servidor y la lista de servicios se pueden ocultar.
is_hidden() {   # name | server | services
  local l
  [[ -s $HIDE_F ]] || return 1
  while IFS= read -r l || [[ -n $l ]]; do [[ $l == "$1" ]] && return 0; done < "$HIDE_F"
  return 1
}
toggle_hide() { if is_hidden "$1"; then sed -i "/^$1\$/d" "$HIDE_F"; else echo "$1" >> "$HIDE_F"; fi; }
is_shown()    { ! is_hidden "$1"; }                                # lo contrario de is_hidden

# ------------------------------ Registro de errores --------------------
# Cada operacion (instalar, reparar, aplicar) escribe en $LOG_DIR/<clave>.log todo lo que
# hacen sus comandos. Si algo falla se muestra en pantalla el final de esa salida o el
# journal del servicio: el error real, no un mensaje generico.
LOG=$LOG_DIR/panel.log

log_use() {   # clave [titulo]  ->  lo que sigue se registra en $LOG_DIR/<clave>.log
  mkdir -p "$LOG_DIR" 2>/dev/null
  LOG=$LOG_DIR/$1.log
  if [[ -f $LOG ]] && (( $(stat -c %s "$LOG" 2>/dev/null || echo 0) > 524288 )); then
    mv -f "$LOG" "$LOG.1"                                      # rota a partir de 512 KB
  fi
  printf '\n===== %s  %s =====\n' "$(date '+%F %T')" "${2:-$1}" >> "$LOG"
}

logln() { printf '%s\n' "$*" >> "$LOG" 2>/dev/null; return 0; }

gray_lines() {   # [max]  ->  muestra lo que llega por la entrada, sin colores ni retornos de carro
  local n=${1:-18} l
  sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/.*\r//' | grep -v '^[[:space:]]*$' | tail -n "$n" |
    while IFS= read -r l; do printf '   %s%s%s\n' "$GRY" "${l:0:180}" "$RST"; done
}

show_tail() {   # archivo [desde_linea] [lineas]  ->  final de un registro en pantalla
  local f=$1 from=${2:-1} n=${3:-18}
  [[ -s $f ]] || return 0
  line_dash
  tail -n +"$from" "$f" | gray_lines "$n"
  printf ' %sRegistro completo: %s%s\n' "$GRY" "$f" "$RST"
  line_dash
}

run() {   # mensaje comando [args...]  ->  ejecuta con la animacion; la salida va al registro.
          # Si falla, muestra las ultimas lineas de esa salida (el error real).
  local text=$1 rc from; shift
  from=$(( $(wc -l < "$LOG" 2>/dev/null || echo 0) + 1 ))
  printf '$ %s\n' "$*" >> "$LOG"
  SPIN_LOG=$LOG spin "$text" "$@"
  rc=$?
  if (( rc != 0 )); then
    printf '[codigo de salida %d]\n' "$rc" >> "$LOG"
    if [[ ${RUN_QUIET:-0} != 1 ]]; then
      err "$text: fallo (codigo $rc). Salida del comando:"
      show_tail "$LOG" "$from"
    fi
  fi
  return $rc
}

# ------------------------------ apt -----------------------------------
# En un VPS recien creado, cloud-init y las actualizaciones automaticas ocupan apt varios
# minutos: sin esperar, todas las instalaciones fallan y la lista de paquetes queda vacia.
apt_busy() {   # 0 si apt/dpkg estan ocupados por otro proceso
  if command -v python3 >/dev/null 2>&1; then
    python3 - <<'PYEOF' 2>/dev/null
import fcntl, os, sys
for p in ("/var/lib/dpkg/lock-frontend", "/var/lib/dpkg/lock",
          "/var/lib/apt/lists/lock", "/var/cache/apt/archives/lock"):
    try:
        fd = os.open(p, os.O_RDWR)
    except OSError:
        continue
    try:
        fcntl.lockf(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        fcntl.lockf(fd, fcntl.LOCK_UN)
    except OSError:
        sys.exit(0)
    finally:
        os.close(fd)
sys.exit(1)
PYEOF
    return
  fi
  pgrep -x 'apt|apt-get|aptitude|dpkg' >/dev/null 2>&1 || pgrep -f '/usr/bin/unattended-upgrade( |$)' >/dev/null 2>&1
}

apt_who() { ps -eo pid=,args= 2>/dev/null | grep -E '[a]pt-get|[a]pt |[d]pkg|[u]nattended-upgrade |[c]loud-init' | head -3 | cut -c1-70 | paste -sd';' -; }

apt_wait_loop() { local t=0; while apt_busy; do sleep 2; t=$(( t + 2 )); (( t >= ${APT_WAIT:-1200} )) && return 1; done; return 0; }

apt_wait() {   # espera a que apt quede libre (hasta APT_WAIT segundos, 20 minutos por defecto)
  apt_busy || return 0
  warn "apt esta ocupado (actualizaciones automaticas; normal en un VPS nuevo)."
  logln "apt ocupado por: $(apt_who)"
  if ! spin "Esperando a que termine (puede tardar varios minutos)" apt_wait_loop; then
    err "apt sigue ocupado despues de $(( ${APT_WAIT:-1200} / 60 )) minutos: $(apt_who)"
    return 1
  fi
  ok "apt quedo libre"
}

# apt sin memoria. En un VPS con poca RAM y varios servicios activos (para el nucleo, los del panel pesan mas
# que apt) el sistema mata a apt-get cuando arma su cache ("Killed", codigo 137) y no se puede instalar nada.
# SOLO en ese caso se da un swap temporal de 1 GB y se reintenta; al terminar se quita. No toca /etc/fstab,
# ni el swap que ya exista, ni ningun servicio. Si apt no falla, nada de esto se ejecuta.
APT_SWAPF=/vpspanel-apt.swap
APT_SWAP_MB=1024
APT_SWAP_ON=''      # 1 mientras el swap temporal esta activo
APT_SWAP_SAID=''    # el aviso del swap se da una sola vez por sesion
APT_SWAP_KEPT=''    # idem para "el swap temporal se queda activo"
APT_OOM=''          # 1 si en esta sesion apt fue terminado por falta de memoria
APT_DEPTH=0         # llamadas anidadas a apt_update / apt_i: el swap se quita al salir de la primera

mem_line() {   # RAM total, RAM disponible y swap, en MB
  awk '/^MemTotal:/ {t = int($2 / 1024)} /^MemAvailable:/ {a = int($2 / 1024)} /^SwapTotal:/ {s = int($2 / 1024)} END {print t + 0, a + 0, s + 0}' /proc/meminfo 2>/dev/null
}

apt_swap_make() {   # crea y activa el archivo de swap (se ejecuta con run: su salida va al registro)
  local f=$APT_SWAPF                            # apt_swap_on ya limpio cualquier resto anterior
  fallocate -l "${APT_SWAP_MB}M" "$f" || dd if=/dev/zero of="$f" bs=1M count="$APT_SWAP_MB" status=none || return 1
  chmod 600 "$f"
  mkswap "$f" && swapon "$f" && return 0
  swapoff "$f" 2>/dev/null                      # fallocate puede dejar huecos que swapon no acepta: se rehace con dd
  dd if=/dev/zero of="$f" bs=1M count="$APT_SWAP_MB" status=none && chmod 600 "$f" && mkswap "$f" && swapon "$f"
}

swap_used_kb() {   # archivo -> kB que ese swap tiene guardados (vacio si no esta activo)
  awk -v f="$1" '$1 == f {print int($4); exit}' /proc/swaps 2>/dev/null
}
mem_avail_kb() { awk '/^MemAvailable:/ {print int($2); exit}' /proc/meminfo 2>/dev/null; }

apt_swap_on() {   # swap temporal para apt. 0 = activo (o ya lo estaba)
  local kb
  [[ -n $APT_SWAP_ON ]] && return 0
  [[ -n $(swap_used_kb "$APT_SWAPF") ]] && { APT_SWAP_ON=1; return 0; }   # sigue activo de antes: se reutiliza
  rm -f "$APT_SWAPF"                                              # resto inactivo de una pasada interrumpida
  kb=$(df -Pk / 2>/dev/null | awk 'NR == 2 {print $4}')
  if ! [[ ${kb:-} =~ ^[0-9]+$ ]] || (( kb < APT_SWAP_MB * 1536 )); then   # el swap mas la mitad de margen
    logln "swap temporal omitido: espacio libre en / = ${kb:-?} KB"; return 1
  fi
  if RUN_QUIET=1 run "Preparando swap temporal de $APT_SWAP_MB MB" apt_swap_make; then
    APT_SWAP_ON=1; return 0
  fi
  swapoff "$APT_SWAPF" >/dev/null 2>&1; rm -f "$APT_SWAPF"
  return 1
}

apt_swap_off() {   # quita el swap temporal SOLO si la RAM alcanza para devolverle lo que tiene guardado
  local used av
  [[ -n $APT_SWAP_ON ]] || return 0
  APT_SWAP_ON=''
  used=$(swap_used_kb "$APT_SWAPF"); av=$(mem_avail_kb)
  # swapoff trae de vuelta a la RAM todo lo guardado: sin RAM libre suficiente el sistema mata el proceso (o algo peor)
  if [[ ${used:-} =~ ^[0-9]+$ && ${av:-} =~ ^[0-9]+$ ]] && (( used > 0 && av < used + 32768 )); then
    if [[ -z $APT_SWAP_KEPT ]]; then       # el aviso se da una sola vez por sesion
      warn "El swap temporal se queda activo: quitarlo ahora gastaria la RAM que queda ($(( av / 1024 )) MB libres, $(( used / 1024 )) MB guardados en el swap)."
      info "Es lo mejor para este VPS. Se desactiva al reiniciar; para un swap permanente: PREPARACION DEL SISTEMA > 18."
      APT_SWAP_KEPT=1
    fi
    return 0
  fi
  if swapoff "$APT_SWAPF" >> "$LOG" 2>&1; then rm -f "$APT_SWAPF"
  else warn "No se pudo quitar el swap temporal ahora (memoria justa): sigue activo hasta reiniciar ($APT_SWAPF)."; fi
  return 0
}

apt_oom_note() {   # apt fue terminado (codigo 137): casi siempre es el nucleo por falta de memoria
  local tot av sw
  [[ -n $APT_OOM ]] && return 0
  APT_OOM=1
  read -r tot av sw < <(mem_line)
  warn "apt fue terminado por el sistema (codigo 137), casi siempre por falta de memoria (RAM ${tot:-?} MB, libre ahora ${av:-?} MB, swap ${sw:-0} MB)."
  logln "kernel: $(dmesg 2>/dev/null | grep -iE 'out of memory|oom-kill|killed process' | tail -n 2 | tr '\n' ';')"
  return 0
}

apt_swap_help() {   # da el swap temporal antes de reintentar
  if apt_swap_on; then
    [[ -n $APT_SWAP_SAID ]] || info "Se activa un swap temporal de $APT_SWAP_MB MB solo durante la instalacion (se quita al terminar)."
    APT_SWAP_SAID=1
  else
    warn "No se pudo crear el swap temporal (poco disco, o el proveedor no permite swap)."
  fi
  return 0
}

apt_oom_hint() { err "apt sigue siendo terminado por el sistema (137). Si es por memoria: activa MEMORIA SWAP (PREPARACION DEL SISTEMA > 18) o sube la RAM del VPS, y repite."; }

apt_enter() { APT_DEPTH=$(( APT_DEPTH + 1 )); [[ -n $APT_OOM ]] && apt_swap_on; return 0; }
apt_leave() { APT_DEPTH=$(( APT_DEPTH - 1 )); (( APT_DEPTH > 0 )) || apt_swap_off; return 0; }

apt_update() {   # actualiza la lista de paquetes (3 intentos); una vez por sesion del panel
  local rc
  apt_enter
  apt_update_run; rc=$?
  apt_leave
  return $rc
}

apt_update_run() {
  local i from bad rc
  for i in 1 2 3; do
    apt_wait || return 1
    from=$(( $(wc -l < "$LOG" 2>/dev/null || echo 0) + 1 ))
    RUN_QUIET=$(( i < 3 )) run "Actualizando lista de paquetes" \
      apt-get update -o Acquire::Retries=3 -o DPkg::Lock::Timeout=300
    rc=$?
    if (( rc == 0 )); then
      APT_FRESH=1
      # apt termina bien aunque fallen algunos repositorios: se avisa cuales (si falta un
      # paquete despues, la causa suele estar aqui)
      bad=$(tail -n +"$from" "$LOG" | grep -E '^(Err:|W: Failed to fetch|W: Some index files)' | head -4)
      if [[ -n $bad ]]; then
        warn "Algunos repositorios de apt fallaron (se continua con los demas):"
        printf '%s\n' "$bad" | gray_lines 4
      fi
      return 0
    fi
    if (( rc == 137 )); then apt_oom_note; (( i < 3 )) && apt_swap_help; fi
    (( i < 3 )) && { warn "No se pudo actualizar la lista de paquetes. Reintento $(( i + 1 ))/3..."; sleep 5; }
  done
  err "No se pudo actualizar la lista de paquetes: revisa la conexion y /etc/apt/sources.list."
  [[ -n $APT_OOM ]] && apt_oom_hint
  return 1
}

apt_i() {   # paquetes...  ->  instala esperando a apt, con reintento y el error real en pantalla
  local rc
  apt_enter
  apt_i_run "$@"; rc=$?
  apt_leave
  return $rc
}

apt_i_run() {
  local rc
  local -a o=(-y -o DPkg::Lock::Timeout=300 -o Dpkg::Options::=--force-confdef
              -o Dpkg::Options::=--force-confold --no-install-recommends)
  [[ -n ${FORCE:-} ]] && o+=(--reinstall)
  apt_wait || return 1
  [[ -n ${APT_FRESH:-} ]] || apt_update || return 1
  RUN_QUIET=1 run "Instalando $*" apt-get install "${o[@]}" "$@"; rc=$?
  (( rc == 0 )) && return 0
  if (( rc == 137 )); then apt_oom_note; apt_swap_help; fi
  warn "La instalacion de $* fallo; se repara dpkg y se reintenta..."
  RUN_QUIET=1 run "Reparando dpkg" dpkg --configure -a
  apt_update || return 1
  run "Reintentando: $*" apt-get install "${o[@]}" "$@"; rc=$?
  (( rc == 137 )) && apt_oom_hint
  return $rc
}

# ----------------------- Funciones base -------------------------------
svc_unit_v() {   # clave -> U = unidad de systemd real
  U=${SVC[$1]}
  [[ $1 == openvpn ]] || return 0
  if [[ -f $OVPN_DIR/server.conf || ! -f /etc/openvpn/server.conf ]]; then
    U=openvpn-server@server; else U=openvpn@server; fi                         # @server: instalacion antigua
}
svc_unit() { local U; svc_unit_v "$1"; echo "$U"; }

unit_file() {   # unidad -> 0 si existe su archivo (las carpetas de systemd.unit, sin lanzar systemctl)
  local d
  for d in /etc/systemd/system /lib/systemd/system /usr/lib/systemd/system /run/systemd/system /usr/local/lib/systemd/system \
           /run/systemd/generator /run/systemd/generator.late; do
    [[ -e $d/$1.service ]] && return 0
  done
  return 1
}

declare -A SVC_ON=()     # estados leidos de una vez mientras se pinta una pantalla (vacio fuera de eso)
svc_snapshot() {   # una sola llamada a systemctl para todos los servicios de la pantalla
  local k i U
  local -a u=() st=()
  SVC_ON=()
  for k in "${SHOW_KEYS[@]}"; do
    svc_unit_v "$k"; u+=("$U")
  done
  mapfile -t st < <(systemctl is-active "${u[@]}" 2>/dev/null)
  (( ${#st[@]} == ${#u[@]} )) || return 0           # respuesta inesperada: se consulta uno por uno
  for i in "${!SHOW_KEYS[@]}"; do SVC_ON[${SHOW_KEYS[i]}]=${st[i]}; done
}
is_on() {
  case ${SVC_ON[$1]:-} in
    '')               systemctl is-active --quiet "$(svc_unit "$1")" ;;
    active|reloading) return 0 ;;
    *)                return 1 ;;
  esac
}

get_host() { local d; d=$(cat "$DOMAIN_F" 2>/dev/null); echo "${d:-$IP}"; }

valid_name() { [[ $1 =~ ^[a-z_][a-z0-9_-]{2,30}$ ]]; }

port_busy() { ss -H -ltn "sport = :$1" 2>/dev/null | grep -q .; }

listening() {   # puerto [tcp|udp] -> 0 si algo escucha en ese puerto
  if [[ ${2:-tcp} == udp ]]; then ss -H -lun "sport = :$1" 2>/dev/null | grep -q .
  else ss -H -ltn "sport = :$1" 2>/dev/null | grep -q .; fi
}

port_owner() {   # puerto [tcp|udp] -> programa que lo usa
  local f=-ltnp; [[ ${2:-tcp} == udp ]] && f=-lunp
  ss -H "$f" "sport = :$1" 2>/dev/null | sed -n 's/.*users:(("\([^"]*\)".*/\1/p' | head -1
}

need_port() { # clave puerto [tcp|udp]
  local p=$2 pr=${3:-tcp} who
  is_on "$1" && return 0
  if listening "$p" "$pr"; then
    who=$(port_owner "$p" "$pr")
    err "El puerto $p/$pr ya esta en uso por: ${who:-otro programa}"
    info "Cambia el puerto de ${1^^} (CAMBIAR PUERTO) o deten ese programa."
    return 1
  fi
}

conf_val() {   # archivo palabra  ->  V = lo que sigue a esa palabra en la primera linea que empieza con ella
  local a b
  V=''
  while read -r a b _ || [[ -n $a ]]; do [[ $a == "$2" ]] && { V=$b; return 0; }; done < "$1"
  return 1
}
ovpn_file_v() { if [[ -f $OVPN_DIR/server.conf ]]; then V=$OVPN_DIR/server.conf
                elif [[ -f /etc/openvpn/server.conf ]]; then V=/etc/openvpn/server.conf; else V=''; fi; }
ovpn_conf_file() { local V; ovpn_file_v; [[ -z $V ]] || echo "$V"; }
ovpn_port_v() { ovpn_file_v; [[ -n $V ]] && conf_val "$V" port; V=${V:-$PORT_OVPN}; }
ovpn_port()  { local V; ovpn_port_v; echo "$V"; }
ovpn_proto() { local V; ovpn_file_v; [[ -n $V ]] && conf_val "$V" proto
               case ${V:-tcp} in udp*) echo udp ;; *) echo tcp ;; esac; }
wg_port_v()  { local l re='^ListenPort *= *([^=]*)'
               V=''; [[ -f $WG_CONF ]] && while IFS= read -r l || [[ -n $l ]]; do [[ $l =~ $re ]] && { V=${BASH_REMATCH[1]%% *}; break; }; done < "$WG_CONF"
               V=${V:-$PORT_WG}; }
wg_port()    { local V; wg_port_v; echo "$V"; }
ovpnudp_conf_file() { [[ -f $OVPN_DIR/server-udp.conf ]] && echo "$OVPN_DIR/server-udp.conf"; }   # OpenVPN UDP (aparte del TCP)
ovpnudp_port_v() { V=''; [[ -f $OVPN_DIR/server-udp.conf ]] && conf_val "$OVPN_DIR/server-udp.conf" port; V=${V:-$PORT_OVPNUDP}; }
ovpnudp_port() { local V; ovpnudp_port_v; echo "$V"; }

# ------------------------------ Firewall ------------------------------
# El panel abre en el firewall del sistema los puertos de todo lo instalado: ufw y firewalld
# (si estan activos) y siempre iptables/ip6tables (reglas marcadas "vpspanel" al principio de
# INPUT). Muchos VPS nuevos (Oracle Cloud, etc.) rechazan todo menos el 22 con iptables: sin
# esto los servicios quedan "activos" pero nadie puede conectarse. El servicio vps-firewall
# vuelve a aplicar las reglas en cada arranque.
fw_ports_of() {   # clave -> lineas puerto/proto que deben quedar abiertas
  local V
  case $1 in
    dropbear) echo "$PORT_DROPBEAR/tcp" ;;
    ssl)      echo "$PORT_SSL/tcp" ;;
    ws)       echo "$PORT_WS/tcp" ;;
    socks)    echo "$PORT_SOCKS/tcp" ;;
    wsepro)   echo "$PORT_WSEPRO/tcp" ;;
    squid)    echo "$PORT_SQUID/tcp" ;;
    v2ray)    echo "$PORT_V2RAY/tcp"; ! v2_vless_on || echo "$PORT_VLESS/tcp" ;;
    udp)      echo "$PORT_UDP/udp" ;;
    slowdns)  printf '53/udp\n%s/udp\n' "$PORT_SLOWDNS" ;;
    openvpn)  ovpn_port_v; echo "$V/$(ovpn_proto)" ;;
    ovpnudp)  ovpnudp_port_v; echo "$V/udp" ;;
    wireguard) wg_port_v; echo "$V/udp" ;;
    psiphon)  printf '%s/tcp\n%s/tcp\n' "$PORT_PSIPHON" "$(( PORT_PSIPHON + 1 ))" ;;
    hcr)      echo "$PORT_HCR/tcp" ;;
  esac
}

# Lista de servicios que revisa el vigilante (vps-probe watch): "unidad|prueba|puerto|dato". Solo
# actua sobre los habilitados: lo que se detiene desde el panel queda detenido.
health_sync() {
  local k t x tmp f=$BASE/health.list U V
  [[ -d $BASE ]] || return 0
  tmp=$(mktemp "$BASE/.tmp-XXXXXX") || return 0   # nombre propio: otra sesion puede estar escribiendo
  {
    if unit_file ssh; then echo "ssh|banner|$SSH_PORT|"; else echo "sshd|banner|$SSH_PORT|"; fi    # colgado, systemd lo da por activo
    for k in "${PROTO_KEYS[@]}"; do
      proto_installed "$k" || continue
      x=''
      case $k in
        dropbear)        t=banner ;;
        ssl)             t=tlshello ;;
        ws|socks|wsepro) t=hello ;;
        squid)           t=http ;;
        v2ray)           if v2_tls_active; then t=v2wss; else t=v2ws; fi; x=$V2PATH ;;
        badvpn)          t=udpgw ;;
        udp)             t=udp ;;
        slowdns)         t=dns; { read -r x < "$BASE/slowdns/ns"; } 2>/dev/null ;;
        openvpn)         t=ovpn; x=$(ovpn_proto) ;;
        ovpnudp)         t=ovpn; x=udp ;;
        wireguard)       t=wg; x=wg0 ;;
        psiphon)         t=tcp ;;
        hcr)             t=hcrping; hcr_load; x=$HCR_MODO ;;
        *)               t=failed ;;
      esac
      svc_unit_v "$k"; svc_port_v "$k"
      echo "$U|$t|$V|$x"
    done
    echo 'vps-firewall|failed|0|'
  } > "$tmp" 2>/dev/null && chmod 644 "$tmp" && mv -f "$tmp" "$f"
  [[ -e $tmp ]] && rm -f "$tmp"                    # solo si no se pudo escribir
  return 0
}

fw_sync() {   # recalcula los puertos abiertos segun lo instalado y los aplica
  local k
  health_sync
  [[ -x /usr/local/bin/vps-fw ]] || return 0
  {
    echo "$SSH_PORT/tcp"
    for k in "${PROTO_KEYS[@]}"; do proto_installed "$k" && fw_ports_of "$k"; done
  } | awk 'NF && !s[$0]++' > "$BASE/fw.ports"
  {
    proto_installed openvpn && echo "$OVPN_NET"
    proto_installed ovpnudp && echo "$OVPN_UDP_NET"
    proto_installed wireguard && echo "$WG_NET.0/24"
  } > "$BASE/fw.nat"
  udp_reserve
  ! leg_on || leg_pesos on
  /usr/local/bin/vps-fw apply >> "$LOG" 2>&1
  [[ -L /etc/systemd/system/multi-user.target.wants/vps-firewall.service ]] || systemctl enable vps-firewall >/dev/null 2>&1
  return 0
}

fw_rule() {   # puerto proto -> 0 si iptables tiene la regla del panel que lo abre
  iptables -w -S INPUT 2>/dev/null | grep -q -- "-p $2 -m $2 --dport $1 .*--comment vpspanel"
}

# Oracle, AWS, Google y otros filtran tambien por fuera del VPS (Security List, Security Group...): ahi el panel no puede abrir
# nada, pero si saber que un puerto no llega. Solo cuando la IP publica la pone el proveedor (no esta en la tarjeta de red).
port_fuera() { [[ -z ${IP:-} ]] || probe llega "$1" "$IP" "${2:-tcp}" "$SSH_PORT"; }      # puerto [tcp|udp] -> abierto, cerrado o nada
port_cerrado() {   # puerto tcp|udp  ->  lo que hay que hacer cuando el proveedor lo tiene cerrado
  warn "El puerto $1/$2 esta CERRADO en el"
  warn "firewall de tu proveedor: no entra nadie."
  warn "Abrelo en su pagina (en Oracle: Security"
  warn "List) o usa otro puerto."
}
port_entra() {   # clave puerto  ->  1 si el proveedor lo tiene cerrado, y lo dice
  local pr=tcp r
  [[ ${PORT_YA:-} != "$1 $2" ]] || return 0                 # ya se miro en esta misma accion
  case $1 in badvpn|slowdns) return 0 ;; openvpn) pr=$(ovpn_proto) ;; esac      # BadVPN es interno y SlowDNS entra por el 53
  ! is_udp_key "$1" || pr=udp
  r=$(port_fuera "$2" "$pr"); FUERA_NO=
  [[ -n $r ]] || FUERA_NO=1                                 # desde este VPS no se puede saber: verify no vuelve a esperar
  [[ $r == cerrado ]] || return 0
  port_cerrado "$2" "$pr"
  return 1
}
port_igual() {   # clave puerto  ->  0 si se puede poner; si el proveedor lo tiene cerrado, lo dice y pregunta
  local c=''
  port_entra "$1" "$2" && return 0
  rd "PONERLO DE TODAS FORMAS? (s/N): " c
  [[ $c == [sS]* ]]
}

# ------------------------------ Verificacion --------------------------
probe() { python3 /usr/local/bin/vps-probe "$@" 2>&1; }

check_proto() {   # clave -> prueba real del protocolo; imprime el detalle o el motivo del fallo
  local k=$1 p pr=tcp out rc
  p=$(svc_port "$k")
  case $k in udp|slowdns|wireguard|ovpnudp) pr=udp ;; openvpn) pr=$(ovpn_proto) ;; esac
  if ! listening "$p" "$pr"; then echo "nada escucha en el puerto $p/$pr"; return 1; fi
  case $k in
    dropbear)  out=$(probe banner "$p") ;;
    ws|wsepro) out=$(probe ws "$p") ;;
    socks)     out=$(probe ws "$p") && out=$(probe socks5 "$p" "127.0.0.1:$SSH_PORT") ;;
    ssl)       out=$(probe tls "$p") ;;
    squid)     out=$(probe connect "$p" "127.0.0.1:$SSH_PORT") ;;
    v2ray)     if v2_tls_active; then out=$(probe v2wss "$p" "$V2PATH"); else out=$(probe v2ws "$p" "$V2PATH"); fi ;;
    badvpn)    out=$(probe udpgw "$p") ;;
    slowdns)   out=$(probe dns "$p" "$(cat "$BASE/slowdns/ns" 2>/dev/null)") ;;
    openvpn|ovpnudp) out=$(probe ovpn "$p" "$pr") ;;
    wireguard) out=$(wg show wg0 listen-port 2>&1) && out="interfaz wg0 activa" ;;
    hcr)       hcr_load; out=$(probe hcr "$p" "$HCR_MODO") ;;
    psiphon)   out=$(probe tcp "$p") && out=$(probe http $(( p + 1 ))) && out="OSSH $p y MEEK $(( p + 1 )) responden" ;;
    *)         out="escuchando" ;;
  esac
  rc=$?
  if (( rc == 0 )) && [[ $k == slowdns ]] && ! iptables -w -t nat -S PREROUTING 2>/dev/null | grep -q -- "--dport 53 .*--to-ports $p"; then
    out="falta la redireccion del puerto 53/udp al $p"; rc=1
  fi
  if (( rc == 0 )); then echo "puerto $p/$pr, $out"; else echo "$out"; fi
  return $rc
}

svc_report() {   # clave -> estado real del servicio, quien ocupa su puerto y su journal
  local k=$1 u pp o n
  local -a units=("$(svc_unit "$k")")
  [[ $k == ssl && -f /etc/systemd/system/vps-sslws.service ]] && units+=(vps-sslws)
  [[ $k == hcr && -f /etc/systemd/system/vps-hcrssh.service ]] && units+=(vps-hcrssh)
  line_dash
  for u in "${units[@]}"; do
    n=14; [[ $u == vps-sslws || $u == vps-hcrssh ]] && n=4
    printf ' %sSERVICIO:%s %s%s%s (%s, reinicios: %s)\n' "$BLU" "$RST" "$WHT" "$u" "$RST" \
      "$(systemctl show -p ActiveState,SubState --value "$u" 2>/dev/null | paste -sd/ -)" \
      "$(systemctl show -p NRestarts --value "$u" 2>/dev/null)"
    printf ' %sULTIMOS MENSAJES (journalctl -u %s):%s\n' "$BLU" "$u" "$RST"
    if journalctl -u "$u" -n 1 --no-pager -o cat 2>/dev/null | grep -q .; then
      journalctl -u "$u" -n "$n" --no-pager -o cat 2>/dev/null | gray_lines "$n"
    else
      printf '   %s(sin mensajes)%s\n' "$GRY" "$RST"
    fi
    { echo "--- systemctl status $u"; systemctl status "$u" --no-pager -l -n 40 2>&1; } >> "$LOG"
  done
  while IFS= read -r pp; do
    [[ -n $pp ]] || continue
    o=$(port_owner "${pp%/*}" "${pp#*/}")
    [[ -n $o ]] && printf ' %sPUERTO %s:%s en uso por %s\n' "$BLU" "$pp" "$RST" "$o"
  done < <(fw_ports_of "$k")
  printf ' %sRegistro completo: %s%s\n' "$GRY" "$LOG" "$RST"
  line_dash
}

verify() { # clave nombre  ->  espera a que quede activo, escuchando y respondiendo de verdad
  local k=$1 nm=${2:-$1} unit st why='' i max=${VERIFY_WAIT:-20} r0 r1 skip=$SVC_SKIP
  local -a espera=(0.2 0.3 0.5)       # responde en cuanto esta listo; la espera total sigue siendo la misma
  SVC_SKIP=''
  health_sync
  if [[ -n ${NOSTART:-} ]]; then info "$nm: configuracion actualizada (servicio detenido)"; return 0; fi
  unit=$(svc_unit "$k")
  r0=$(systemctl show -p NRestarts --value "$unit" 2>/dev/null)
  for (( i = 0; i < max + 2; i++ )); do
    sleep "${espera[i]:-1}"
    st=$(systemctl show -p ActiveState --value "$unit" 2>/dev/null)
    case $st in
      active)
        if why=$(check_proto "$k"); then
          ok "$nm activo y respondiendo ($why)"
          logln "verificado: $nm -> $why"
          [[ ! -t 1 || -n ${FUERA_NO:-} ]] || port_entra "$k" "$(svc_port "$k")"
          return 0
        fi ;;
      failed) why="el servicio fallo al iniciar"; break ;;
      *) why="el servicio no termina de iniciar (estado: ${st:-desconocido})" ;;
    esac
  done
  if [[ -n $skip && $skip == "$unit" ]]; then   # no se reinicio y no responde: ahora si
    logln "$nm no responde ($why): se reinicia"
    FORCE_RESTART=1 svc_restart "$unit"
    verify "$k" "$nm"
    return
  fi
  r1=$(systemctl show -p NRestarts --value "$unit" 2>/dev/null)
  if [[ ${r0:-0} =~ ^[0-9]+$ && ${r1:-0} =~ ^[0-9]+$ ]] && (( ${r1:-0} > ${r0:-0} )); then
    why="el servicio se cierra solo al iniciar (systemd lo reinicio $(( r1 - r0 )) veces)"
  fi
  logln "FALLO: $nm -> $why"
  err "$nm no funciona: $why"
  svc_report "$k"
  return 1
}

# ------------------------------ systemd -------------------------------
# Un servicio solo se reinicia si cambio algo de lo que carga al arrancar (unidad, configuracion,
# llaves o programa), si no esta funcionando o al REPARAR: volver a aplicar la configuracion
# (puertos, restaurar, optimizar) no corta a los usuarios sin motivo.
svc_deps() {   # unidad -> archivos que carga al arrancar
  case $1 in
    vps-dropbear)          printf '%s\n' "$(banner_path)" /etc/dropbear/dropbear_*_host_key "$MOTOR" "$MOTOR_LIB" ;;
    vps-ws|vps-socks|vps-wsepro) printf '%s\n' /usr/local/bin/vps-proxy.py "$MOTOR" "$MOTOR_LIB" ;;
    vps-stunnel)           printf '%s\n' "$BASE/stunnel.conf" "$CERT" /etc/systemd/system/vps-sslws.service /usr/local/bin/vps-proxy.py "$MOTOR" "$MOTOR_LIB" ;;
    vps-badvpn)            printf '%s\n' /usr/local/bin/badvpn-udpgw "$MOTOR" ;;
    vps-slowdns)           printf '%s\n' /usr/local/bin/dnstt-server "$BASE/slowdns/server.key" ;;
    udp-custom)            printf '%s\n' /etc/udp-custom/config.json /etc/udp-custom/udp-custom "$UDP_ACEL" ;;
    vps-psiphon)           printf '%s\n' "$PSI_DIR/psiphond.config" /usr/local/bin/psiphond ;;
    vps-hcr)               printf '%s\n' "$HCR_BIN" "$HCR_DIR/fullchain.pem" "$HCR_DIR/privkey.pem" ;;
    vps-hcrssh)            printf '%s\n' "$MOTOR" "$MOTOR_LIB" ;;
    squid)                 printf '%s\n' /etc/squid/squid.conf /etc/squid/conf.d/*.conf ;;
    v2ray)                 printf '%s\n' "$V2CFG" /usr/local/bin/v2ray "$V2BIN7" "$V2TLS_DIR/fullchain.pem" "$V2TLS_DIR/privkey.pem" ;;
    openvpn-server@server) printf '%s\n' "$OVPN_DIR"/{server.conf,ca.crt,server.crt,server.key} /etc/pam.d/openvpn-vpspanel ;;
    openvpn-server@server-udp) printf '%s\n' "$OVPN_DIR"/{server-udp.conf,ca.crt,server.crt,server.key} /etc/pam.d/openvpn-vpspanel ;;
    wg-quick@wg0)          echo "$WG_CONF" ;;
    vpspanel-veil)         printf '%s\n' "$VEIL_DIR/veil.conf" /usr/local/bin/vps-veil.py /usr/local/bin/vps-veil-fw "$MOTOR" ;;
  esac
}
svc_units() { if [[ $1 == vps-stunnel && -f /etc/systemd/system/vps-sslws.service ]]; then echo "vps-stunnel vps-sslws"; else echo "$1"; fi; }
svc_running() { local u; for u in $(svc_units "$1"); do systemctl is-active --quiet "$u" 2>/dev/null || return 1; done; }
svc_stamp() {   # unidad -> huella de lo que carga y de su ejecucion actual (InvocationID)
  local u=$1 f
  local -a deps=()
  mapfile -t deps < <(svc_deps "$u")
  {
    for f in "/etc/systemd/system/$u.service" "/etc/systemd/system/$u.service.d/"*.conf "${deps[@]}"; do
      [[ -f $f ]] && { echo "$f"; sha256sum < "$f"; }
    done
    for f in $(svc_units "$u"); do systemctl show -p InvocationID --value "$f" 2>/dev/null; done
  } | sha256sum | cut -d' ' -f1
}

SVC_SKIP=''          # unidad que no se reinicio por estar igual (verify la reinicia si no responde)
run_dir() { [[ -d $RUN_DIR ]] || mkdir -m 700 "$RUN_DIR" 2>/dev/null || [[ -d $RUN_DIR ]]; }
svc_restart() {   # unidad -> la habilita y la reinicia si hace falta (no hace nada con NOSTART)
  local f=$RUN_DIR/stamp.$1
  SVC_SKIP=''
  [[ -n ${NOSTART:-} ]] && return 0
  systemctl reset-failed "$1" >/dev/null 2>&1
  [[ -L /etc/systemd/system/multi-user.target.wants/$1.service ]] || systemctl enable "$1" >> "$LOG" 2>&1
  if [[ -z ${FORCE:-}${FORCE_RESTART:-} && -s $f ]] && svc_running "$1" && [[ $(< "$f") == "$(svc_stamp "$1")" ]]; then
    logln "$1: sin cambios, no se reinicia"
    SVC_SKIP=$1
    return 0
  fi
  systemctl restart "$1" >> "$LOG" 2>&1
  run_dir && svc_stamp "$1" > "$f" 2>/dev/null
  return 0
}

go_env() {   # porcentaje de la RAM  ->  memoria de los programas en Go (V2Ray, SlowDNS, Psiphon)
  # GOMEMLIMIT: cerca de ese tope liberan memoria antes de que el sistema tenga que matar procesos. GOGC=200 con RAM de
  # sobra: el recolector pasa la mitad de veces (medido en V2Ray: 7 a 18 % menos CPU por MB).
  local r; r=$(ram_mb)
  [[ $r =~ ^[0-9]+$ ]] && (( r >= 256 )) || return 0
  if (( r >= 1500 )); then echo "Environment=GOGC=200 GOMEMLIMIT=$(( r * $1 / 100 ))MiB"
  else echo "Environment=GOMEMLIMIT=$(( r * $1 / 100 ))MiB"; fi
}

mkunit() { # nombre descripcion exec [directivas extra de [Service]] [directivas extra de [Unit]]
  local name=$1 desc=$2 exec=$3 extra=${4:-} uextra=${5:-} f txt
  f=/etc/systemd/system/$name.service
  txt=$(
    echo "[Unit]"
    echo "Description=$desc"
    echo "After=network-online.target"
    echo "Wants=network-online.target"
    echo "StartLimitIntervalSec=0"
    [[ -n $uextra ]] && echo "$uextra"
    echo
    echo "[Service]"
    echo "Type=simple"
    [[ -n $extra ]] && echo "$extra"
    echo "ExecStart=$exec"
    echo "Restart=always"
    echo "RestartSec=2"
    echo "LimitNOFILE=$(unit_nofile)"
    echo "TasksMax=infinity"
    echo "OOMScoreAdjust=-250"
    echo
    echo "[Install]"
    echo "WantedBy=multi-user.target"
  )
  if [[ ! -f $f || $(< "$f") != "$txt" ]]; then printf '%s\n' "$txt" > "$f"; systemctl daemon-reload; fi
  svc_restart "$name"
}

# ---- Una sola sesion del panel a la vez cambia la instalacion ------------------------
# Con el auto-inicio cada conexion SSH abre el panel: dos sesiones podian aplicar a la vez la
# optimizacion o los ajustes de una version nueva y reiniciar los mismos servicios (3.6.1: la
# segunda espera). No se pide nada por pantalla mientras se tiene el candado.
panel_lock() {   # se puede anidar; cada panel_lock lleva su panel_unlock
  PANEL_DEPTH=$(( ${PANEL_DEPTH:-0} + 1 ))
  (( PANEL_DEPTH == 1 )) || return 0
  run_dir && { exec {PANEL_FD}> "$RUN_DIR/panel.lock"; } 2>/dev/null || return 0   # sin candado: se sigue
  flock -n "$PANEL_FD" && return 0
  info "Otra sesion del panel esta aplicando cambios: esperando a que termine..."
  flock -w "${PANEL_WAIT:-300}" "$PANEL_FD" || warn "La otra sesion tarda demasiado: se continua."
  return 0
}

panel_unlock() {
  (( ${PANEL_DEPTH:-0} > 0 )) || return 0
  PANEL_DEPTH=$(( PANEL_DEPTH - 1 ))
  (( PANEL_DEPTH == 0 )) && [[ -n ${PANEL_FD:-} ]] || return 0
  flock -u "$PANEL_FD"               # libera aunque algun programa lanzado haya heredado el candado
  exec {PANEL_FD}>&-
  PANEL_FD=''
}

# ---- Bases de cuentas (users.db, v2ray.db, users.exp): escritura segura --------------
# Siempre con el candado de vps-cleanup (el panel y el cron nunca escriben a la vez) y en un
# archivo temporal que reemplaza al original de una sola vez: un corte (SSH caido, reinicio,
# disco lleno) nunca deja la base vacia ni a medias.
db_locked() {   # comando [args]  ->  lo ejecuta con el candado de las bases (en un subshell)
  ( flock -w 30 8 || { err "Cuentas ocupadas por otra operacion. Reintenta."; exit 1; }
    "$@" ) 8>"$DB_LOCK"
}

_db_filter() {   # archivo comando [args]  ->  el archivo pasa a ser la salida del comando (que lo lee)
  local f=$1 t; shift
  [[ -e $f ]] || install -m 600 /dev/null "$f" || return 1
  t=$(mktemp "${f%/*}/.tmp-XXXXXX") || return 1
  if "$@" < "$f" > "$t"; then
    chmod 600 "$t"
    sync "$t" 2>/dev/null
    mv -f "$t" "$f" && return 0
  fi
  rm -f "$t"
  return 1
}
db_filter() { db_locked _db_filter "$@"; }

_db_append() {   # si el archivo no termina en salto de linea (editado a mano o por otro programa) la cuenta nueva se pegaba a la ultima
  [[ -s $1 && -n $(tail -c 1 "$1") ]] && echo >> "$1"
  printf '%s\n' "$2" >> "$1"
}
db_add() { db_locked _db_append "$1" "$2"; }   # archivo linea

db_set() { # usuario campo valor  (users.db)
  db_filter "$USERDB" env U="$1" F="$2" V="$3" awk -F'|' -v OFS='|' '$1==ENVIRON["U"]{$(ENVIRON["F"]+0)=ENVIRON["V"]}1'
}

px_out() {   # usuario [segundos]  ->  filtro de users.exp: quita al usuario y, con segundos, lo vuelve a poner
  awk -F'|' -v u="$1" '$1 != u'
  [[ -n ${2:-} ]] && printf '%s|%s\n' "$1" "$2"
  return 0
}
px_set() { db_filter "$PX_DB" px_out "$1" "$2"; }                                   # usuario segundos
px_del() { grep -q "^$1|" "$PX_DB" 2>/dev/null || return 0; db_filter "$PX_DB" px_out "$1"; }   # usuario

# Cuentas que el panel puede borrar o modificar: UID normal (1000-59999). Nunca root, nobody ni
# cuentas del sistema, aunque aparezcan en users.db (por ejemplo en una copia ajena).
panel_uid() { local i; i=$(id -u "$1" 2>/dev/null) || return 1; (( i >= 1000 && i < 60000 )); }
panel_acct() {   # usuario -> 0 si existe y es del estilo del panel (UID normal y sin shell)
  panel_uid "$1" || return 1
  [[ $(getent passwd "$1" | cut -d: -f7) =~ ^(/bin/false|/usr/bin/false|/usr/sbin/nologin|/sbin/nologin|/bin/nologin)$ ]]
}

set_pass() {   # usuario clave  ->  SHA-512: yescrypt usa 16 MB de RAM por cada inicio de sesion
  local h; h=$(openssl passwd -6 -stdin <<< "$2" 2>/dev/null)
  [[ $h == '$6$'* ]] && printf '%s:%s\n' "$1" "$h" | chpasswd -e 2>/dev/null && return 0
  printf '%s:%s\n' "$1" "$2" | chpasswd
}

acct_make() {   # usuario clave fecha [hash]  ->  crea la cuenta del sistema (o ajusta la existente)
  local u=$1 p=$2 e=$3 h=${4:-}
  [[ $e == "$NUNCA" ]] && e=''                                    # sin vencimiento
  if id "$u" >/dev/null 2>&1; then
    panel_acct "$u" || return 2                                   # existe y no es del panel: no se toca
    usermod -e "$e" "$u" >/dev/null 2>&1
  else
    useradd -M -s /bin/false -e "$e" "$u" 2>/dev/null || return 1
  fi
  # con el hash guardado la contrasena queda identica (aunque se haya cambiado fuera del panel)
  if [[ -n $h ]] && printf '%s:%s\n' "$u" "$h" | chpasswd -e 2>/dev/null; then return 0; fi
  set_pass "$u" "$p" 2>/dev/null
}

# ------------------------------ Herramientas internas -----------------
# Instala un archivo solo si cambia (asi su fecha marca la ultima version real del motor) y de una vez:
# un servicio que arranque en ese momento nunca lee un archivo a medio escribir.
tool_put() {   # origen destino
  if cmp -s "$1" "$2" 2>/dev/null; then chmod 755 "$2"; return 0; fi
  if install -m 755 "$1" "$2.new" && mv -f "$2.new" "$2"; then return 0; fi
  rm -f "$2.new"; logln "no se pudo instalar $2 (disco lleno?): se conserva el anterior"
  return 1
}

uvloop_ok() { "$(command -v python3 || echo /usr/bin/python3)" -c 'import uvloop' >/dev/null 2>&1; }

uvloop_install() {   # opcional: con python3-uvloop los proxies usan mucha menos CPU; sin el funcionan igual
  local -a o=(apt-get install -y -o DPkg::Lock::Timeout=60 --no-install-recommends python3-uvloop)
  uvloop_ok && return 0
  command -v apt-get >/dev/null 2>&1 || return 1
  if apt_busy; then logln "uvloop: apt esta ocupado; se instalara en otra ocasion"; return 1; fi
  RUN_QUIET=1 run "Instalando uvloop (proxy mas rapido)" "${o[@]}" ||
    { [[ -z ${APT_FRESH:-} ]] && apt_update >/dev/null 2>&1 && RUN_QUIET=1 run "Instalando uvloop" "${o[@]}"; }
  uvloop_ok
}

# ---- Motor nativo --------------------------------------------------------------------
# Un solo programa en C para WebSocket, SOCKS, WS-ePro, SSL, Dropbear, BadVPN-UDPGW y VEIL. Cada servicio conserva su
# programa de siempre como respaldo: si el motor falla en uno, solo ese vuelve al anterior (motor.off.CLAVE).
motor_ok() {    # la comprobacion interna corre una vez por arranque del VPS y por version del motor
  [[ ! -f $BASE/motor.off && -x $MOTOR ]] || return 1
  [[ $RUN_DIR/motor.ok -nt $MOTOR ]] && return 0
  "$MOTOR" prueba >/dev/null 2>&1 || return 1
  run_dir && : > "$RUN_DIR/motor.ok"
  return 0
}
motor_use() { [[ ! -f $BASE/motor.off.$1 ]] && motor_ok; }      # clave del servicio
motor_tls() { motor_use ssl && [[ $("$MOTOR" version 2>/dev/null) == *' tls'* ]]; }

motor_build() (   # carpeta con vps-motor.c  ->  compila, comprueba e instala (sin libssl-dev: motor sin TLS)
  cd "$1" || exit 1
  o=(-std=gnu11 -O2 -fstack-protector-strong -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=2 -Wl,-z,relro,-z,now)
  gcc "${o[@]}" -fPIE -pie -DCON_TLS -o vps-motor vps-motor.c -lssl -lcrypto ||
    { echo "se compila sin TLS"; gcc "${o[@]}" -fPIE -pie -o vps-motor vps-motor.c; } || exit 1
  ./vps-motor prueba || exit 1
  gcc "${o[@]}" -shared -fPIC -DVIVERO -o vivero.so vps-motor.c -ldl || { echo "sin vivero: un proceso por cliente"; rm -f vivero.so; }
  mkdir -p "${MOTOR%/*}" && install -m 755 vps-motor "$MOTOR.new" && mv -f "$MOTOR.new" "$MOTOR" || exit 1
  if [[ -f vivero.so ]]; then install -m 644 vivero.so "$MOTOR_LIB.new" && mv -f "$MOTOR_LIB.new" "$MOTOR_LIB"; else rm -f "$MOTOR_LIB"; fi
  install -m 644 vps-motor.c "$MOTOR_SRC"
)

install_motor() {   # 0: queda un motor nativo que funciona; 1: los servicios siguen con sus programas de siempre
  local d rc=1
  [[ -n ${FORCE:-} ]] && rm -f "$BASE"/motor.off.*       # REPARAR: se vuelve a probar. motor.off lo pone el administrador
  [[ -f $BASE/motor.off ]] && return 1
  mkdir -p "${MOTOR_SRC%/*}" && d=$(mktemp -d "${MOTOR_SRC%/*}/.b-XXXXXX") || return 1
  motor_src > "$d/vps-motor.c"
  if cmp -s "$d/vps-motor.c" "$MOTOR_SRC" && motor_ok; then rc=0
  else
    if ! command -v gcc >/dev/null 2>&1 || [[ ! -f /usr/include/openssl/ssl.h || ! -f /usr/include/stdio.h ]]; then
      if apt_busy; then logln "motor: apt esta ocupado; se compilara en otra ocasion"
      else RUN_QUIET=1 apt_i gcc libc6-dev libssl-dev || logln "motor: sin compilador"; fi
    fi
    if command -v gcc >/dev/null 2>&1 && RUN_QUIET=1 run "Compilando el motor de los proxies" motor_build "$d"; then
      rc=0; rm -f "$BASE"/motor.off.*              # version nueva del motor: se vuelve a probar donde fallo la anterior
    fi
  fi
  rm -rf "$d"
  (( rc == 0 )) && { id -u vpsmotor || useradd --system --no-create-home --shell /usr/sbin/nologin vpsmotor; } >/dev/null 2>&1
  return $rc
}

dropbear_inetd() {   # programa -> orden de Dropbear para una sola conexion. Sin -E: desde 2022.83 rechaza "-i -E" y no arrancaba
  printf '%s,-i,-R,-W,%s,-K,30' "$1" "$(dropbear_win)"
  banner_on && printf ',-b,%s' "$BANNER"
  return 0
}
motor_exec() {   # escucha destino respuesta(101|200) [opciones]  ->  orden del motor nativo
  local l=$1 t=$2 st=$3 a='' r db sd; shift 3
  sd=$(command -v sshd || echo /usr/sbin/sshd); db=$(command -v dropbear)
  [[ -s $MOTOR_LIB ]] && a="--vivero $MOTOR_LIB "
  a+="--entrega $SSH_PORT:$sd,-i"
  if [[ -n $db ]] && proto_installed dropbear; then
    a+=" --entrega $PORT_DROPBEAR:$(dropbear_inetd "$db")"
    if [[ $t == "$SSH_PORT" ]]; then     # con poca RAM libre las sesiones nuevas van a Dropbear (gasta mucha menos)
      r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
      if leg_on; then r=$(( r * 45 / 100 )); (( r > 1500 )) && r=1500      # con cientos de personas el cambio llega antes
      else r=$(( r * 15 / 100 )); (( r > 400 )) && r=400; fi
      a+=" --alterno $PORT_DROPBEAR --ram-min $r"
    else a+=" --alterno $SSH_PORT"; fi
  fi
  printf '%s proxy -n %s -l %s -t %s -a %s -s %s --self %s %s%s' "$MOTOR" "$MOTOR_UNIT" "$l" "$t" "$(proxy_allow)" "$st" \
    "$(proxy_self)" "$a" "${*:+ $*}"
}
# Reiniciar el servicio no corta a quien ya esta conectado; detenerlo desde el panel, si (svc_cut)
proxy_opts() { motor_use "$1" && echo KillMode=process; return 0; }   # clave
svc_cut() {   # unidad (ya detenida)  ->  cierra las sesiones que siguen abiertas en su grupo de procesos
  local f
  case $1 in vps-ws|vps-socks|vps-wsepro|vps-stunnel|vps-badvpn) ;; *) return 0 ;; esac
  for f in $(grep -lE "/$1\.service\$" /proc/[0-9]*/cgroup 2>/dev/null); do kill -9 "${f//[!0-9]/}" 2>/dev/null; done
  return 0
}

motor_verify() {   # clave nombre funcion  ->  verifica; si el motor nativo falla en este VPS, ese servicio vuelve al programa de siempre
  verify "$1" "$2" && return 0
  motor_use "$1" || return 1
  case $1 in
    ws|socks|wsepro) warn "El motor nativo no funciona en este VPS: se usa el motor Python." ;;
    *)               warn "El motor nativo no funciona en este VPS: se usa el programa original." ;;
  esac
  touch "$BASE/motor.off.$1"
  "$3"
}

motor_src() { cat <<'CEOF'
/* vps-motor: motor nativo de VPS PANEL (C y epoll; un proceso por nucleo, sin hilos).
 *
 *   vps-motor proxy    WebSocket, SOCKS Python, WS-ePro, SSL y Dropbear. Habla exactamente lo mismo que vps-proxy.py,
 *                      que queda instalado como respaldo. Con --tls atiende TLS el mismo (sin pasar por stunnel).
 *                      Con --entrega, tras el saludo pasa la conexion a un "sshd -i" y se quita de en medio: SSH
 *                      habla directamente con el cliente y ni un byte mas pasa por el proxy.
 *   vps-motor udpgw    BadVPN-UDPGW: el UDP de los clientes SSH, con el mismo protocolo que badvpn-udpgw
 *   vps-motor veil     rele VEIL de OpenVPN UDP: el mismo formato y el mismo veil.conf que vps-veil.py
 *   vps-motor prueba   comprobaciones internas (el panel no lo instala si fallan)
 *
 * Compilado con -DVIVERO -shared es la biblioteca del vivero (ver "Vivero"), no un programa.
 *
 * Por que: el reenvio no guarda nada mientras no hace falta. Un tunel quieto ocupa unos cientos de
 * bytes; los datos pasan por un unico bufer del proceso y solo se guarda lo que no cupo en el socket de salida.
 * Quien habla con Internet son procesos sin privilegios; el principal (root) solo lanza las ordenes fijas de --entrega.
 *
 * Reinicios sin cortes: al detener el proceso principal los de trabajo dejan de aceptar, cierran los puertos y
 * siguen atendiendo a quien ya estaba conectado hasta que se vaya (la unidad de systemd usa KillMode=process).
 */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <grp.h>
#include <limits.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <netinet/udp.h>
#include <poll.h>
#include <pwd.h>
#include <sched.h>
#include <signal.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/epoll.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/random.h>
#include <sys/resource.h>
#include <sys/signalfd.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#ifdef VIVERO
/* ------------------------------ Vivero ------------------------------
 * Arrancar un sshd por cliente es lo mas caro de una conexion: cargar 20 bibliotecas, la configuracion y las llaves, y
 * tener otra copia de todo eso en la RAM. El motor mantiene UN "sshd -i" (y un "dropbear -i") ya arrancado y parado justo
 * antes de tomar la conexion; por cada cliente se duplica y la copia sigue como si acabara de arrancar, compartiendo con
 * las demas la memoria que no cambia. Esta biblioteca, que solo cargan esos dos procesos (LD_PRELOAD), es quien los para.
 *   - sshd: en su primer dup(0), que es donde toma la conexion. OpenSSL y arc4random se resiembran solos al cambiar de
 *     proceso (es lo que hace el sshd de siempre en cada conexion) y aqui ademas se pide de forma explicita. Desde la 9.8
 *     "sshd -i" pasa el relevo a otro programa (sshd-session), que es quien llega a ese punto: hereda la biblioteca.
 *   - Dropbear: en su primer getrandom() (el 2019.78 y anteriores abren /dev/urandom), que es donde se siembra: cada copia
 *     lo hace por su cuenta y todavia no genero nada.
 * Si una version no pasa por ahi no avisa de que esta lista y el motor sigue arrancando un proceso por cliente. */
#include <dlfcn.h>
static int parado = 1, es_sshd, es_dropbear;   /* parado: 1 mientras no sea una sesion */

static void sin_rastro(void) {          /* lo que lance una sesion no lleva esta biblioteca */
  unsetenv("LD_PRELOAD");
  unsetenv("VPS_VIVERO");
}
__attribute__((constructor)) static void vivero_preparar(void) {
  const char *e = getenv("VPS_VIVERO");
  es_sshd = e && !strcmp(e, "sshd");
  es_dropbear = e && !strcmp(e, "dropbear");
  if (!es_sshd) sin_rastro();
}

static int recibir_fd(int canal) {      /* -1: el motor cerro el canal (retira este vivero) */
  for (;;) {
    char c;
    int fd = -1;
    union { char b[CMSG_SPACE(sizeof(int))]; struct cmsghdr alinear; } u;
    struct iovec io = {&c, 1};
    struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1, .msg_control = u.b, .msg_controllen = sizeof u.b};
    ssize_t r = recvmsg(canal, &m, MSG_CMSG_CLOEXEC);
    if (r < 0 && errno == EINTR) continue;
    if (r != 1) return -1;
    struct cmsghdr *k = CMSG_FIRSTHDR(&m);
    if (k && k->cmsg_level == SOL_SOCKET && k->cmsg_type == SCM_RIGHTS && k->cmsg_len == CMSG_LEN(sizeof(int)))
      memcpy(&fd, CMSG_DATA(k), sizeof fd);
    if (fd >= 0) return fd;
  }
}

static void criar(void) {               /* solo vuelve de aqui la copia que atiende a un cliente */
  struct sigaction nada = {.sa_handler = SIG_IGN}, antes;
  parado = 0;
  int canal = fcntl(0, F_DUPFD_CLOEXEC, 100);
  if (canal < 0 || write(canal, "L", 1) != 1) _exit(0);
  sigaction(SIGCHLD, &nada, &antes);    /* las sesiones que terminan se recogen solas */
  for (int fd; (fd = recibir_fd(canal)) >= 0; close(fd)) {
    pid_t p = fork();
    if (p) continue;                    /* sin memoria (-1) se pierde esta conexion, no el vivero */
    close(canal);
    sin_rastro();
    sigaction(SIGCHLD, &antes, NULL);
    setsid();
    int a = open("/proc/self/oom_score_adj", O_WRONLY | O_CLOEXEC);
    if (a >= 0) { if (write(a, "0", 1) < 0) errno = 0; close(a); }     /* sin memoria se corta una sesion, no un servicio */
    mkdir("/run/sshd", 0755);           /* sshd la exige y desaparece mientras se reinicia su servicio */
    if (dup2(fd, 0) < 0 || dup2(fd, 1) < 0) _exit(126);
    if (fd > 1) close(fd);
    int (*sembrar)(void) = (int (*)(void))(uintptr_t)dlsym(RTLD_DEFAULT, "RAND_poll");
    if (es_sshd && sembrar) sembrar();
    return;
  }
  _exit(0);
}

int dup(int fd) {
  if (parado && es_sshd && !fd) criar();
  return (int)syscall(SYS_dup, fd);
}
ssize_t getrandom(void *b, size_t n, unsigned int f) {
  if (parado && es_dropbear) criar();
  return syscall(SYS_getrandom, b, n, f);
}
int open(const char *ruta, int f, ...) {
  mode_t m = 0;
  if (f & O_CREAT || (f & O_TMPFILE) == O_TMPFILE) {
    va_list a;
    va_start(a, f);
    m = (mode_t)va_arg(a, int);
    va_end(a);
  }
  if (es_dropbear && !strcmp(ruta, "/dev/urandom") && parado) criar();
  /* Ademas del azar del kernel, Dropbear (hasta la 2022.83; despues lo quitaron) mezcla /proc/timer_list: una linea por
   * cada proceso que espera algo. Con 1500 sesiones abiertas eran 40 ms de CPU en cada conexion nueva, y subiendo. */
  if (es_dropbear && !strcmp(ruta, "/proc/timer_list")) { errno = ENOENT; return -1; }
  return (int)syscall(SYS_openat, AT_FDCWD, ruta, f, m);
}
#else

#ifdef CON_TLS
#define OPENSSL_SUPPRESS_DEPRECATED
#include <openssl/err.h>
#include <openssl/sha.h>
#include <openssl/ssl.h>
#endif

#define VERSION_MOTOR "2.0"
#ifndef UDP_GRO
#define UDP_GRO 104
#endif
#ifndef UDP_SEGMENT
#define UDP_SEGMENT 103
#endif
#ifndef IP_BIND_ADDRESS_NO_PORT
#define IP_BIND_ADDRESS_NO_PORT 24
#endif
#ifndef TCP_NOTSENT_LOWAT
#define TCP_NOTSENT_LOWAT 25
#endif

#define de(ptr, tipo, campo) ((tipo *)((char *)(ptr) - offsetof(tipo, campo)))
#define N(v) (sizeof(v) / sizeof((v)[0]))

/* ------------------------------ Base ------------------------------ */
static const char *yo = "vps-motor";
static uint64_t ahora;                  /* reloj en ms; se lee una vez por vuelta */
static char bufer[1 << 18];             /* unico bufer de datos del proceso */

static void anotar(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void anotar(const char *fmt, ...) {
  char b[1024];
  int n = snprintf(b, sizeof b, "%s: ", yo);
  va_list a;
  va_start(a, fmt);
  int m = vsnprintf(b + n, sizeof b - (size_t)n - 1, fmt, a);
  va_end(a);
  if (m < 0) return;
  n += m;
  if (n > (int)sizeof b - 2) n = sizeof b - 2;
  b[n++] = '\n';
  if (write(2, b, (size_t)n) < 0) return;
}

static void mirar_reloj(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  ahora = (uint64_t)t.tv_sec * 1000 + (uint64_t)t.tv_nsec / 1000000;
}

static void opcion(int fd, int nivel, int cual, int valor) { setsockopt(fd, nivel, cual, &valor, sizeof valor); }

/* ---- Plazos: cada clase dura siempre lo mismo, asi basta una cola por clase (poner y quitar no cuestan nada) ---- */
struct plazo { struct plazo *ant, *sig; uint64_t vence; void (*al)(struct plazo *); };
struct cola { struct plazo c; uint32_t ms; };
static struct cola *colas[16];
static unsigned n_colas;

static void cola_nueva(struct cola *q, uint32_t ms) {
  q->c.ant = q->c.sig = &q->c;
  q->ms = ms;
  if (n_colas < N(colas)) colas[n_colas++] = q;
}
static void plazo_quitar(struct plazo *p) {
  if (!p->sig) return;
  p->ant->sig = p->sig;
  p->sig->ant = p->ant;
  p->sig = p->ant = NULL;
}
static void plazo_poner(struct plazo *p, struct cola *q, void (*al)(struct plazo *)) {
  plazo_quitar(p);
  p->vence = ahora + q->ms;
  p->al = al;
  p->ant = q->c.ant;
  p->sig = &q->c;
  q->c.ant->sig = p;
  q->c.ant = p;
}
static int plazos_vencer(void) {        /* atiende lo vencido; devuelve los ms hasta el proximo (-1: ninguno) */
  uint64_t prox = UINT64_MAX;
  for (unsigned i = 0; i < n_colas; i++) {
    struct cola *q = colas[i];
    while (q->c.sig != &q->c && q->c.sig->vence <= ahora) {
      struct plazo *p = q->c.sig;
      plazo_quitar(p);
      p->al(p);
    }
    if (q->c.sig != &q->c && q->c.sig->vence < prox) prox = q->c.sig->vence;
  }
  if (prox == UINT64_MAX) return -1;
  return prox <= ahora ? 0 : prox - ahora > 60000 ? 60000 : (int)(prox - ahora);
}

/* ---- Fuentes de eventos ---- */
struct fuente { void (*al)(struct fuente *, uint32_t); int fd; uint32_t ev; uint8_t puesta; };
static int ep = -1;
static void **basura;                   /* memoria que se libera al terminar la vuelta (puede haber eventos suyos en ella) */
static size_t n_basura, cap_basura;

static int vigilar(struct fuente *f, uint32_t ev) {
  if (f->puesta && f->ev == ev) return 0;
  struct epoll_event e = {.events = ev, .data.ptr = f};
  if (epoll_ctl(ep, f->puesta ? EPOLL_CTL_MOD : EPOLL_CTL_ADD, f->fd, &e)) return -1;
  f->puesta = 1;
  f->ev = ev;
  return 0;
}
static void fuente_cerrar(struct fuente *f) {
  if (f->fd >= 0) close(f->fd);
  f->fd = -1;
  f->puesta = 0;
}
static void tirar(void *p) {
  if (n_basura == cap_basura) {
    size_t c = cap_basura ? cap_basura * 2 : 256;
    void **b = realloc(basura, c * sizeof *b);
    if (!b) return;                     /* sin memoria: se pierde ese trozo, pero nunca se usa despues de liberado */
    basura = b;
    cap_basura = c;
  }
  basura[n_basura++] = p;
}
static void vaciar_basura(void) {
  while (n_basura) free(basura[--n_basura]);
}

/* ------------------------------ Procesos ------------------------------ */
struct grupo { struct fuente f[4]; int n; };      /* sockets de escucha de un proceso de trabajo */
static struct grupo *grupos;
static int n_grupos;
static uid_t uid_trabajo;
static gid_t gid_trabajo;
static const char *usuario = "vpsmotor";
static void (*trabajo_empezar)(struct grupo *);   /* prepara el proceso de trabajo (cada modo la suya) */
static void (*trabajo_vuelta)(void);              /* al final de cada vuelta (puede no haber) */
static int (*trabajo_quedan)(void);               /* conexiones vivas (para terminar cuando no quede ninguna) */
static int (*recargar)(void);                     /* SIGHUP: vuelve a leer los certificados */
static int (*principal_vuelta)(void);             /* tarea periodica del proceso principal; ms hasta la proxima */
static struct grupo *mi_grupo;
static int retirado;                              /* 1: ya no acepta; atiende lo que queda y termina */
static int espera_ya;                             /* 1: hay trabajo pendiente, epoll no debe esperar */
static int canal[2] = {-1, -1};                   /* pedidos al proceso principal: [0] los lee el, [1] escriben los de trabajo */

static void retirarse(void) {
  if (retirado) return;
  retirado = 1;
  for (int i = 0; i < mi_grupo->n; i++) {
    struct fuente *f = &mi_grupo->f[i];
    if (f->fd >= 0 && f->al) f->al(f, EPOLLIN);   /* lo que ya esperaba en la cola se atiende antes de cerrar el puerto */
    fuente_cerrar(f);
  }
}

static void bucle(void) {
  static struct epoll_event e[512];
  sigset_t s;
  sigemptyset(&s);
  sigaddset(&s, SIGTERM);
  sigaddset(&s, SIGINT);
  sigaddset(&s, SIGUSR1);
  sigprocmask(SIG_BLOCK, &s, NULL);
  int sf = signalfd(-1, &s, SFD_NONBLOCK | SFD_CLOEXEC);
  struct epoll_event se = {.events = EPOLLIN, .data.ptr = NULL};
  if (sf < 0 || epoll_ctl(ep, EPOLL_CTL_ADD, sf, &se)) _exit(3);
  mirar_reloj();
  uint64_t fin = 0;
  for (;;) {
    int ms = plazos_vencer();
    vaciar_basura();
    if (retirado) {
      if (!fin) fin = ahora + 24ull * 3600 * 1000;          /* como mucho un dia */
      if (!trabajo_quedan() || ahora > fin) return;
      if (ms < 0 || ms > 5000) ms = 5000;
    }
    int n = epoll_wait(ep, e, N(e), espera_ya ? 0 : ms);
    mirar_reloj();
    if (n < 0 && errno != EINTR) { anotar("epoll: %s", strerror(errno)); return; }
    espera_ya = 0;
    for (int i = 0; i < n; i++) {
      struct fuente *f = e[i].data.ptr;
      if (!f) {
        struct signalfd_siginfo si;
        while (read(sf, &si, sizeof si) == (ssize_t)sizeof si) {
          if (si.ssi_signo != SIGUSR1) return;
          retirarse();
        }
      } else if (f->fd >= 0) f->al(f, e[i].events);
    }
    if (trabajo_vuelta) trabajo_vuelta();
  }
}

static void sin_privilegios(void) {
  if (geteuid() != 0 || !uid_trabajo) return;
  if (setgroups(0, NULL) || setresgid(gid_trabajo, gid_trabajo, gid_trabajo) ||
      setresuid(uid_trabajo, uid_trabajo, uid_trabajo)) {
    anotar("no se pudo cambiar al usuario %s: %s", usuario, strerror(errno));
    _exit(3);
  }
}

static void viveros_soltar(void);
static pid_t lanzar(int i) {
  pid_t padre = getpid(), p = fork();
  if (p) return p;
  signal(SIGCHLD, SIG_DFL);
  signal(SIGHUP, SIG_IGN);
  sin_privilegios();
  prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
  /* si el proceso principal termina (o lo matan), este se retira: atiende lo que tiene y deja el puerto libre */
  prctl(PR_SET_PDEATHSIG, SIGUSR1);
  sigset_t s;
  sigfillset(&s);
  sigprocmask(SIG_BLOCK, &s, NULL);
  if (getppid() != padre) _exit(0);
  if (canal[0] >= 0) close(canal[0]);
  viveros_soltar();
  for (int g = 0; g < n_grupos; g++)
    if (g != i)
      for (int k = 0; k < grupos[g].n; k++)
        if (grupos[g].f[k].fd >= 0) {
          int suyo = 0;                 /* un socket unix lo comparten todos los procesos */
          for (int m = 0; m < grupos[i].n; m++) suyo |= grupos[i].f[m].fd == grupos[g].f[k].fd;
          if (!suyo) close(grupos[g].f[k].fd);
        }
  ep = epoll_create1(EPOLL_CLOEXEC);
  if (ep < 0) _exit(3);
  mirar_reloj();
  mi_grupo = &grupos[i];
  trabajo_empezar(mi_grupo);
  bucle();
  _exit(0);
}

/* ---- Entrega: el proceso principal lanza "sshd -i" / "dropbear -i" sobre el socket que le pasa uno de trabajo ---- */
#define VIVERO_USOS 200                 /* sesiones de un mismo vivero: despues se cambia por otro (memoria en otro sitio) */
#define VIVERO_EDAD 600000              /* ms; idem por tiempo, y lo que dura sin clientes nuevos */
struct entrega {
  int puerto, sirve;
  char *arg[24];
  int canal, nuevo;                     /* hacia el vivero en uso y hacia el que se esta preparando (-1: no hay) */
  pid_t pid_nuevo;
  uint32_t usos, fallos;
  uint64_t nacio, usado, mirado, huella;
};
static struct entrega entregas[4];
static int n_entregas;
static const char *vivero;              /* biblioteca del vivero (--vivero); sin ella se arranca un proceso por cliente */

static void senales_normales(void) {
  sigset_t s;
  sigemptyset(&s);
  signal(SIGPIPE, SIG_DFL);
  signal(SIGCHLD, SIG_DFL);
  signal(SIGHUP, SIG_DFL);
  sigprocmask(SIG_SETMASK, &s, NULL);
}
static pid_t ejecutar(struct entrega *e, int fd) {
  pid_t p = fork();
  if (p) return p;
  senales_normales();
  setsid();
  int a = open("/proc/self/oom_score_adj", O_WRONLY | O_CLOEXEC);
  if (a >= 0 && write(a, "0", 1) < 0) close(a);   /* sin memoria se corta una sesion, no un servicio */
  mkdir("/run/sshd", 0755);                       /* sshd la exige y desaparece mientras se reinicia su servicio */
  fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK);
  if (dup2(fd, 0) < 0 || dup2(fd, 1) < 0) _exit(126);
  execv(e->arg[0], e->arg);
  _exit(127);
}

static int mandar_fd(int canal, char c, int fd) { /* 0 si el otro lado ya lo tiene */
  union { char b[CMSG_SPACE(sizeof(int))]; struct cmsghdr alinear; } u;
  struct iovec io = {&c, 1};
  struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1, .msg_control = u.b, .msg_controllen = sizeof u.b};
  memset(&u, 0, sizeof u);
  struct cmsghdr *k = CMSG_FIRSTHDR(&m);
  k->cmsg_level = SOL_SOCKET;
  k->cmsg_type = SCM_RIGHTS;
  k->cmsg_len = CMSG_LEN(sizeof(int));
  memcpy(CMSG_DATA(k), &fd, sizeof fd);
  return sendmsg(canal, &m, MSG_NOSIGNAL | MSG_DONTWAIT) == 1 ? 0 : -1;
}

/* Huella de lo que el vivero ya cargo: programa, configuracion, llaves, banner y bibliotecas (ld.so.cache cambia con cada
 * actualizacion de una biblioteca). Si cambia algo, las conexiones nuevas dejan de usarlo en el acto. */
static uint64_t huella_archivo(uint64_t h, const char *ruta) {
  struct stat s;
  uint64_t v[5] = {0};
  if (!stat(ruta, &s)) {
    v[0] = (uint64_t)s.st_ino;
    v[1] = (uint64_t)s.st_size;
    v[2] = (uint64_t)s.st_mtim.tv_sec;
    v[3] = (uint64_t)s.st_mtim.tv_nsec;
    v[4] = (uint64_t)s.st_dev;
  }
  for (unsigned i = 0; i < 5; i++) h = (h ^ v[i]) * 0x100000001b3ull;
  return h;
}
static uint64_t huella_de(struct entrega *e) {
  static const char *const V[] = {"/etc/ssh/sshd_config", "/etc/ssh/sshd_config.d", "/etc/ssh/sshd_config.d/*.conf",
                                  "/etc/ssh/ssh_host_*_key", "/etc/dropbear/dropbear_*_host_key", "/etc/ld.so.cache"};
  uint64_t h = huella_archivo(0xcbf29ce484222325ull, vivero);
  for (char **a = e->arg; *a; a++)
    if (**a == '/') h = huella_archivo(h, *a);
  for (unsigned i = 0; i < N(V); i++) {
    glob_t g;
    if (glob(V[i], 0, NULL, &g)) continue;
    for (size_t k = 0; k < g.gl_pathc; k++) h = huella_archivo(h, g.gl_pathv[k]);
    globfree(&g);
  }
  return h;
}

static void vivero_lanzar(struct entrega *e) {
  int s[2];
  const char *b = strrchr(e->arg[0], '/');
  if (e->fallos > 2 || socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, s)) return;
  uint64_t h = huella_de(e);            /* antes de que lea nada: si algo cambia mientras arranca, se nota despues */
  pid_t p = fork();
  if (!p) {
    senales_normales();
    setsid();
    mkdir("/run/sshd", 0755);
    int nulo = open("/dev/null", O_RDWR | O_CLOEXEC);
    if (dup2(s[1], 0) < 0 || nulo < 0 || dup2(nulo, 1) < 0) _exit(126);
    setenv("LD_PRELOAD", vivero, 1);
    setenv("VPS_VIVERO", b ? b + 1 : e->arg[0], 1);
    execv(e->arg[0], e->arg);
    _exit(127);
  }
  close(s[1]);
  if (p < 0) { close(s[0]); return; }
  e->nuevo = s[0];
  e->pid_nuevo = p;
  if (e->canal < 0) e->huella = h;
  else if (h != e->huella) { close(e->canal); e->canal = -1; e->huella = h; }
}
static void vivero_responde(struct entrega *e) {  /* el que se preparaba: listo ("L"), terminado, o un programa que no paro */
  char c = 0;
  if (recv(e->nuevo, &c, 1, MSG_DONTWAIT) == 1 && c == 'L') {
    if (e->canal >= 0) close(e->canal); /* el anterior termina solo; sus sesiones siguen */
    e->canal = e->nuevo;
    e->nacio = e->usado = ahora;
    e->usos = e->fallos = 0;
  } else {
    close(e->nuevo);
    if (++e->fallos == 3) anotar("%s: sin vivero en este sistema, se arranca un proceso por conexion", e->arg[0]);
  }
  e->nuevo = -1;
}
static void viveros_soltar(void) {      /* en un proceso de trabajo: si se quedara con el canal, el vivero nunca veria su cierre */
  for (int i = 0; i < n_entregas; i++) {
    if (entregas[i].canal >= 0) close(entregas[i].canal);
    if (entregas[i].nuevo >= 0) close(entregas[i].nuevo);
  }
}
static int viveros_cuidar(void) {       /* retira los que llevan rato sin clientes; ms hasta la proxima revision */
  int queda = -1;
  for (int i = 0; i < n_entregas; i++) {
    struct entrega *e = &entregas[i];
    if (e->canal < 0) continue;
    if (ahora - e->usado > VIVERO_EDAD) { close(e->canal); e->canal = -1; }
    else queda = 60000;
  }
  return queda;
}
static void entregar(struct entrega *e, int fd) {
  if (e->canal >= 0 && ahora - e->mirado > 1000) {
    e->mirado = ahora;
    if (huella_de(e) != e->huella) { close(e->canal); e->canal = -1; }
  }
  if (e->canal >= 0) {
    int f = fcntl(fd, F_GETFL);
    fcntl(fd, F_SETFL, f & ~O_NONBLOCK);
    if (mandar_fd(e->canal, 's', fd)) { close(e->canal); e->canal = -1; }
  }
  if (e->canal < 0 && ejecutar(e, fd) < 0) anotar("fork: %s", strerror(errno));
  e->usos++;
  e->usado = ahora;
  if (vivero && e->nuevo < 0 && (e->canal < 0 || e->usos >= VIVERO_USOS || ahora - e->nacio > VIVERO_EDAD)) vivero_lanzar(e);
}
static int pedir(int cual, int fd) { return mandar_fd(canal[1], (char)cual, fd); }    /* desde un proceso de trabajo */
static void atender_pedidos(void) {
  for (int i = 0; i < 64; i++) {
    char c = 0;
    int fd = -1;
    union { char b[CMSG_SPACE(sizeof(int))]; struct cmsghdr alinear; } u;
    struct iovec io = {&c, 1};
    struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1, .msg_control = u.b, .msg_controllen = sizeof u.b};
    if (recvmsg(canal[0], &m, MSG_DONTWAIT | MSG_CMSG_CLOEXEC) != 1) return;
    struct cmsghdr *k = CMSG_FIRSTHDR(&m);
    if (k && k->cmsg_level == SOL_SOCKET && k->cmsg_type == SCM_RIGHTS && k->cmsg_len == CMSG_LEN(sizeof(int)))
      memcpy(&fd, CMSG_DATA(k), sizeof fd);
    if (fd < 0) continue;
    if (c >= 0 && c < n_entregas) entregar(&entregas[(int)c], fd);
    close(fd);
  }
}
static int entrega_probar(struct entrega *e) {    /* la orden tiene que contestar con un banner SSH */
  int s[2], ok = 0, est;
  char b[8];
  if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, s)) return 0;
  pid_t p = ejecutar(e, s[1]);
  close(s[1]);
  struct pollfd q = {s[0], POLLIN, 0};
  if (p > 0 && poll(&q, 1, 5000) == 1) ok = recv(s[0], b, 4, MSG_WAITALL) == 4 && !memcmp(b, "SSH-", 4);
  close(s[0]);
  if (p > 0) {
    kill(p, SIGKILL);
    waitpid(p, &est, 0);
  }
  return ok;
}

/* Proceso principal: mantiene vivos a los de trabajo. Si caen sin parar, sale y systemd lo reinicia todo. */
static int dirigir(void) {
  sigset_t s;
  sigemptyset(&s);
  sigaddset(&s, SIGCHLD);
  sigaddset(&s, SIGTERM);
  sigaddset(&s, SIGINT);
  sigaddset(&s, SIGHUP);
  sigprocmask(SIG_BLOCK, &s, NULL);
  struct pollfd q[2 + N(entregas)] = {{signalfd(-1, &s, SFD_NONBLOCK | SFD_CLOEXEC), POLLIN, 0}, {-1, POLLIN, 0}};
  if (n_entregas) {
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0, canal)) return 1;
    q[1].fd = canal[0];
  }
  static pid_t hijos[64];
  if (q[0].fd < 0) return 1;
  for (int i = 0; i < n_grupos; i++)
    if ((hijos[i] = lanzar(i)) < 0) { anotar("fork: %s", strerror(errno)); return 1; }
  uint64_t caidas[6] = {0};
  unsigned nc = 0;
  mirar_reloj();
  for (;;) {
    int ms = viveros_cuidar(), otro = principal_vuelta ? principal_vuelta() : -1;
    if (otro >= 0 && (ms < 0 || otro < ms)) ms = otro;
    for (int i = 0; i < n_entregas; i++) q[2 + i] = (struct pollfd){entregas[i].nuevo, POLLIN, 0};
    poll(q, 2 + (nfds_t)n_entregas, ms);
    mirar_reloj();
    for (int i = 0; i < n_entregas; i++)
      if (entregas[i].nuevo >= 0 && q[2 + i].fd == entregas[i].nuevo && q[2 + i].revents) vivero_responde(&entregas[i]);
    if (q[1].fd >= 0) atender_pedidos();
    struct signalfd_siginfo si;
    while (read(q[0].fd, &si, sizeof si) == (ssize_t)sizeof si) {
      if (si.ssi_signo == SIGTERM || si.ssi_signo == SIGINT) return 0;    /* los de trabajo se retiran solos */
      if (si.ssi_signo != SIGHUP || !recargar || recargar()) continue;
      for (int i = 0; i < n_grupos; i++) {
        pid_t viejo = hijos[i], nuevo = lanzar(i);
        if (nuevo < 0) continue;
        hijos[i] = nuevo;
        kill(viejo, SIGUSR1);
      }
      anotar("certificados recargados sin cortar a nadie");
    }
    int est;
    pid_t p;
    while ((p = waitpid(-1, &est, WNOHANG)) > 0)
      for (int i = 0; i < n_grupos; i++) {
        if (hijos[i] != p) continue;
        caidas[nc % 6] = ahora;
        nc++;
        if (nc >= 6 && ahora - caidas[nc % 6] < 60000) {
          anotar("los procesos de trabajo fallan sin parar: se detiene");
          return 1;
        }
        anotar("el proceso de trabajo %d termino (estado %d): se inicia otro", i, est);
        usleep(200000);
        hijos[i] = lanzar(i);
      }
  }
}

static void preparar_proceso(void) {
  struct rlimit r;
  if (!getrlimit(RLIMIT_NOFILE, &r) && r.rlim_cur < r.rlim_max) {
    r.rlim_cur = r.rlim_max;
    setrlimit(RLIMIT_NOFILE, &r);
  }
  signal(SIGPIPE, SIG_IGN);
  struct passwd *p = getpwnam(usuario);
  if (!p) p = getpwnam("nobody");
  if (p) { uid_trabajo = p->pw_uid; gid_trabajo = p->pw_gid; }
  setvbuf(stderr, NULL, _IONBF, 0);
}

static int nucleos(void) {
  cpu_set_t c;
  int n = sched_getaffinity(0, sizeof c, &c) ? (int)sysconf(_SC_NPROCESSORS_ONLN) : CPU_COUNT(&c);
  return n < 1 ? 1 : n > 32 ? 32 : n;
}

/* Socket TCP de escucha. Las opciones del socket que escucha las heredan las conexiones que acepta. */
static int escuchar(const char *host, int puerto, int fam, int compartido, int cola) {
  struct sockaddr_storage d = {0};
  socklen_t l;
  if (fam == AF_INET) {
    struct sockaddr_in *a = (void *)&d;
    a->sin_family = AF_INET;
    a->sin_port = htons((uint16_t)puerto);
    if (inet_pton(AF_INET, host, &a->sin_addr) != 1) { errno = EINVAL; return -1; }
    l = sizeof *a;
  } else {
    struct sockaddr_in6 *a = (void *)&d;
    a->sin6_family = AF_INET6;
    a->sin6_port = htons((uint16_t)puerto);
    if (inet_pton(AF_INET6, host, &a->sin6_addr) != 1) { errno = EINVAL; return -1; }
    l = sizeof *a;
  }
  int fd = socket(fam, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
  if (fd < 0) return -1;
  opcion(fd, SOL_SOCKET, SO_REUSEADDR, 1);
  if (compartido) opcion(fd, SOL_SOCKET, SO_REUSEPORT, 1);
  if (fam == AF_INET6) opcion(fd, IPPROTO_IPV6, IPV6_V6ONLY, 1);
  opcion(fd, IPPROTO_TCP, TCP_NODELAY, 1);
  if (bind(fd, (void *)&d, l) || listen(fd, cola)) {
    int e = errno;
    close(fd);
    errno = e;
    return -1;
  }
  return fd;
}

/* Un proceso de trabajo que quedo de la ejecucion anterior suelta el puerto al instante. Si uno de este mismo servicio
 * (mismo grupo de systemd y mismo programa) lo retiene pasados 2 s, esta colgado: se termina, o el servicio no volveria. */
static int leer(const char *ruta, char *b, size_t n) {
  int fd = open(ruta, O_RDONLY | O_CLOEXEC);
  ssize_t r = fd < 0 ? -1 : read(fd, b, n - 1);
  if (fd >= 0) close(fd);
  b[r > 0 ? r : 0] = 0;
  return r > 0;
}
static void echar_colgados(int puerto) {
  char mio[1024], suyo[1024], nombre[64], otro[64], ruta[64], l[512], enlace[64];
  unsigned long oyen[256];
  size_t n = 0;
  glob_t g, h;
  for (int v6 = 0; v6 < 2; v6++) {
    FILE *f = fopen(v6 ? "/proc/net/tcp6" : "/proc/net/tcp", "re");
    while (f && n < N(oyen) && fgets(l, sizeof l, f)) {
      unsigned p, st;
      unsigned long ino;
      if (sscanf(l, " %*d: %*[0-9A-Fa-f]:%x %*s %x %*s %*s %*s %*s %*s %lu", &p, &st, &ino) == 3 && st == 10 && (int)p == puerto) oyen[n++] = ino;
    }
    if (f) fclose(f);
  }
  if (!n || !leer("/proc/self/cgroup", mio, sizeof mio) || !leer("/proc/self/comm", nombre, sizeof nombre)) return;
  if (!strstr(mio, ".service") || glob("/proc/[0-9]*", GLOB_NOSORT, NULL, &g)) return;
  for (size_t i = 0; i < g.gl_pathc; i++) {
    pid_t p = atoi(g.gl_pathv[i] + 6);
    if (p == getpid()) continue;
    snprintf(ruta, sizeof ruta, "/proc/%d/cgroup", (int)p);
    if (!leer(ruta, suyo, sizeof suyo) || strcmp(mio, suyo)) continue;
    snprintf(ruta, sizeof ruta, "/proc/%d/comm", (int)p);
    if (!leer(ruta, otro, sizeof otro) || strcmp(nombre, otro)) continue;
    snprintf(ruta, sizeof ruta, "/proc/%d/fd/*", (int)p);
    if (glob(ruta, GLOB_NOSORT, NULL, &h)) continue;
    int es = 0;
    for (size_t k = 0; k < h.gl_pathc && !es; k++) {
      ssize_t r = readlink(h.gl_pathv[k], enlace, sizeof enlace - 1);
      unsigned long ino;
      enlace[r > 0 ? r : 0] = 0;
      if (sscanf(enlace, "socket:[%lu]", &ino) != 1) continue;
      for (size_t j = 0; j < n; j++) es |= oyen[j] == ino;
    }
    globfree(&h);
    if (!es) continue;
    anotar("el proceso %d no respondia y retenia el puerto %d: se termina", (int)p, puerto);
    kill(p, SIGKILL);
  }
  globfree(&g);
}

/* Abre el mismo puerto para todos los procesos. Primero comprueba que no lo tenga otro programa (con SO_REUSEPORT no
 * daria error); si lo tiene la version anterior de este mismo servicio, espera a que lo suelte (es cosa de ms). */
static int abrir_puerto(const char *host, int puerto, int fam, int cola) {
  int fd = -1;
  for (int i = 0; i < 60 && fd < 0; i++) {
    fd = escuchar(host, puerto, fam, 0, cola);
    if (fd < 0) {
      if (errno != EADDRINUSE) return -1;
      if (i == 40) echar_colgados(puerto);
      usleep(50000);
    }
  }
  if (fd < 0) return -1;
  if (n_grupos == 1) {
    grupos[0].f[grupos[0].n++].fd = fd;
    return 0;
  }
  close(fd);
  for (int g = 0; g < n_grupos; g++) {
    fd = escuchar(host, puerto, fam, 1, cola);
    if (fd < 0) return -1;
    grupos[g].f[grupos[g].n++].fd = fd;
  }
  return 0;
}

static void crear_grupos(int n) {
  n_grupos = n;
  grupos = calloc((size_t)n, sizeof *grupos);
  if (!grupos) { anotar("sin memoria"); exit(1); }
}

/* ------------------------------ Resumenes (SHA-1, base64, CRC-32) ------------------------------ */
static void sha1(const void *dato, size_t n, uint8_t out[20]) {
  uint32_t h[5] = {0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0};
  const uint8_t *p = dato;
  uint8_t b[64];
  size_t resto = n;
  int estado = 0;                       /* 0: datos; 1: falta el relleno; 2: terminado */
  while (estado < 2) {
    size_t k = resto < 64 ? resto : 64;
    memcpy(b, p, k);
    p += k;
    resto -= k;
    if (k < 64) {
      memset(b + k, 0, 64 - k);
      if (!estado) b[k] = 0x80;
      if (k < 56 || estado) {
        uint64_t bits = (uint64_t)n * 8;
        for (int i = 0; i < 8; i++) b[63 - i] = (uint8_t)(bits >> (8 * i));
        estado = 2;
      } else estado = 1;
    }
    uint32_t w[80], a = h[0], c = h[1], d = h[2], e = h[3], f = h[4];
    for (int i = 0; i < 16; i++)
      w[i] = (uint32_t)b[i * 4] << 24 | (uint32_t)b[i * 4 + 1] << 16 | (uint32_t)b[i * 4 + 2] << 8 | b[i * 4 + 3];
    for (int i = 16; i < 80; i++) {
      uint32_t x = w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16];
      w[i] = x << 1 | x >> 31;
    }
    for (int i = 0; i < 80; i++) {
      uint32_t g, k2;
      if (i < 20) { g = (c & d) | (~c & e); k2 = 0x5A827999; }
      else if (i < 40) { g = c ^ d ^ e; k2 = 0x6ED9EBA1; }
      else if (i < 60) { g = (c & d) | (c & e) | (d & e); k2 = 0x8F1BBCDC; }
      else { g = c ^ d ^ e; k2 = 0xCA62C1D6; }
      uint32_t x = (a << 5 | a >> 27) + g + f + k2 + w[i];
      f = e;
      e = d;
      d = c << 30 | c >> 2;
      c = a;
      a = x;
    }
    h[0] += a;
    h[1] += c;
    h[2] += d;
    h[3] += e;
    h[4] += f;
  }
  for (int i = 0; i < 20; i++) out[i] = (uint8_t)(h[i / 4] >> (24 - 8 * (i % 4)));
}

static void base64(const uint8_t *d, size_t n, char *o) {
  static const char T[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  for (size_t i = 0; i < n; i += 3) {
    uint32_t v = (uint32_t)d[i] << 16 | (i + 1 < n ? (uint32_t)d[i + 1] << 8 : 0) | (i + 2 < n ? d[i + 2] : 0);
    *o++ = T[v >> 18];
    *o++ = T[v >> 12 & 63];
    *o++ = i + 1 < n ? T[v >> 6 & 63] : '=';
    *o++ = i + 2 < n ? T[v & 63] : '=';
  }
  *o = 0;
}

static uint32_t crc32_de(const char *s, size_t n) {
  uint32_t c = 0xFFFFFFFF;
  while (n--) {
    c ^= (uint8_t)*s++;
    for (int i = 0; i < 8; i++) c = c & 1 ? c >> 1 ^ 0xEDB88320 : c >> 1;
  }
  return ~c;
}

/* ------------------------------ Proxy: lectura del saludo ------------------------------ */
#define MAX_RONDAS 8                    /* payloads seguidos que se aceptan en una conexion */
#define MAX_CABECERA 32768              /* un payload normal no llega a 2 KB */
#define ES_BLANCO(c) ((c) == ' ' || ((c) >= 9 && (c) <= 13))

static int p_defecto = 22, p_alterno;
static uint8_t permitido[65536];
static int respuesta = 101, con_socks, repartir = 1, reparto_ok, acuse_ya;
static int directo;                     /* puerto de Dropbear: la conexion se entrega nada mas aceptarla, sin leer nada */
static long ram_piso_mb;                /* con menos RAM libre que esto las sesiones nuevas esperan: se cuida a las que ya estan */
static long ram_min_mb;                 /* con menos RAM libre que esto, las sesiones nuevas van a p_alterno (Dropbear) */
static char *propios[80];
static int n_propios;

static int es_propio(const char *h, size_t n) {
  while (n && ES_BLANCO(h[0])) { h++; n--; }
  while (n && ES_BLANCO(h[n - 1])) n--;
  while (n && (h[0] == '[' || h[0] == ']')) { h++; n--; }
  while (n && (h[n - 1] == '[' || h[n - 1] == ']')) n--;
  for (int i = 0; i < n_propios; i++)
    if (strlen(propios[i]) == n && !strncasecmp(propios[i], h, n)) return 1;
  return 0;
}
static void propio(const char *h) {
  size_t n = strlen(h);
  while (n && ES_BLANCO(h[0])) { h++; n--; }
  while (n && ES_BLANCO(h[n - 1])) n--;
  if (n && n_propios < (int)N(propios)) propios[n_propios++] = strndup(h, n);
}

/* "host:puerto", "[ipv6]:puerto" -> puerto (0 si no hay o no es valido) y el host en *h / *hn */
static int partir_destino(const char *v, size_t n, const char **h, size_t *hn) {
  while (n && ES_BLANCO(v[0])) { v++; n--; }
  while (n && ES_BLANCO(v[n - 1])) n--;
  const char *p = NULL;
  size_t pn = 0;
  *h = v;
  *hn = n;
  if (n && v[0] == '[') {
    const char *c = memchr(v, ']', n);
    *h = v + 1;
    *hn = c ? (size_t)(c - v - 1) : n - 1;
    if (c && c + 1 < v + n && c[1] == ':') { p = c + 2; pn = (size_t)(v + n - p); }
  } else {
    const char *c = memrchr(v, ':', n);
    if (c && !memchr(v, ':', (size_t)(c - v))) {
      *hn = (size_t)(c - v);
      p = c + 1;
      pn = (size_t)(v + n - p);
    }
  }
  long x = 0;
  while (pn && ES_BLANCO(*p)) { p++; pn--; }
  if (!pn || pn > 9) return 0;
  for (size_t i = 0; i < pn; i++) {
    if (p[i] < '0' || p[i] > '9') return 0;
    x = x * 10 + (p[i] - '0');
  }
  return x > 0 && x < 65536 ? (int)x : 0;
}

static int destino_local(const char *v, size_t n) {      /* puerto local permitido o 0 */
  const char *h;
  size_t hn;
  int p = partir_destino(v, n, &h, &hn);
  return p && (p == p_defecto || permitido[p]) && es_propio(h, hn) ? p : 0;
}

/* Payload: toda primera linea de texto sin caracteres de control (GET, CF-RAY, BMOVE, "HTTP/2.0  200"...). Lo binario
 * (TLS, SOCKS5...) y el banner SSH no lo son: van directos al SSH. */
static int es_payload(const char *b, size_t n) {
  static const char *const METODOS[] = {"GET ", "POST ", "PUT ", "HEAD ", "CONNECT ", "OPTIONS ", "PATCH ", "DELETE ",
                                        "TRACE ", "PROPFIND ", "MOVE ", "COPY ", "LOCK ", "UNLOCK ", "MKCOL ", "ACL "};
  while (n && (*b == '\r' || *b == '\n')) { b++; n--; }
  if (n > 2048) n = 2048;
  if (!n || !memcmp(b, "SSH-", n < 4 ? n : 4)) return 0;
  for (size_t i = 0; i < N(METODOS); i++) {
    size_t l = strlen(METODOS[i]);
    if (n >= l && !memcmp(b, METODOS[i], l)) return 1;
  }
  const char *nl = memchr(b, '\n', n);
  size_t k = nl ? (size_t)(nl - b) : n, i = 0;
  while (k && b[k - 1] == '\r') k--;
  while (i < k && (b[i] == ' ' || b[i] == '\t')) i++;
  if (i == k || (uint8_t)b[i] < 0x21 || (uint8_t)b[i] > 0x7e) return 0;
  for (i++; i < k; i++) {
    uint8_t c = (uint8_t)b[i];
    if ((c < 0x20 && c != '\t' && c != '\r') || c == 0x7f) return 0;
  }
  return 1;
}

/* Fin de la cabecera: linea vacia (CRLF o solo LF) o un banner SSH pegado al final. Devuelve 1 y [ini, fin). */
static int fin_cabecera(const char *b, size_t n, size_t desde, size_t *ini, size_t *fin) {
  for (const char *p = b + desde; (p = memchr(p, '\n', (size_t)(b + n - p))); p++) {
    size_t i = (size_t)(p - b), k = i + 1;
    if (k < n && b[k] == '\r') k++;
    if (k < n && b[k] == '\n') {
      *ini = i > desde && b[i - 1] == '\r' ? i - 1 : i;
      *fin = k + 1;
      return 1;
    }
    if (n - i > 4 && !memcmp(p + 1, "SSH-", 4)) {
      *ini = i;
      *fin = i + 1;
      return 1;
    }
  }
  return 0;
}

/* Lee la cabecera ya completa: arma la respuesta, elige destino y, si viene de una CDN, la IP real del cliente. */
static size_t responder(const char *b, size_t n, int *puerto, uint32_t *clave, char out[256]) {
  int conecta = 0, sube = 0, visto = 0;
  const char *ws = NULL, *ip = NULL;
  size_t wsn = 0, ipn = 0;
  for (size_t i = 0, num = 0; i <= n; num++) {
    const char *l = b + i, *e = memchr(l, '\n', n - i);
    size_t m = e ? (size_t)(e - l) : n - i;
    i += m + 1;
    if (e && m && l[m - 1] == '\r') m--;
    if (!num) {                         /* "CONNECT host:puerto ..." */
      size_t k = 0, a, c;
      while (k < m && ES_BLANCO(l[k])) k++;
      for (a = k; k < m && !ES_BLANCO(l[k]);) k++;
      if (k - a == 7 && !strncasecmp(l + a, "CONNECT", 7)) {
        conecta = 1;
        while (k < m && ES_BLANCO(l[k])) k++;
        for (c = k; k < m && !ES_BLANCO(l[k]);) k++;
        int p = destino_local(l + c, k - c);
        if (p) { *puerto = p; visto = 1; }
      }
      continue;
    }
    const char *dp = memchr(l, ':', m);
    if (!dp) continue;
    size_t kn = (size_t)(dp - l);
    const char *v = dp + 1;
    size_t vn = m - kn - 1;
    if (!visto && kn == 11 && !strncasecmp(l, "x-real-host", 11)) {     /* solo cuenta la primera */
      int p = destino_local(v, vn);
      if (p) *puerto = p;
      visto = 1;
    }
    while (kn && ES_BLANCO(l[0])) { l++; kn--; }
    while (kn && ES_BLANCO(l[kn - 1])) kn--;
    while (vn && ES_BLANCO(v[0])) { v++; vn--; }
    while (vn && ES_BLANCO(v[vn - 1])) vn--;
    if (kn == 7 && !strncasecmp(l, "upgrade", 7)) sube = 1;
    else if (kn == 17 && !strncasecmp(l, "sec-websocket-key", 17)) { ws = v; wsn = vn; }
    else if (kn == 16 && !strncasecmp(l, "cf-connecting-ip", 16)) { ip = v; ipn = vn; }
    else if (!ip && kn == 15 && !strncasecmp(l, "x-forwarded-for", 15)) {
      const char *c = memchr(v, ',', vn);
      ip = v;
      ipn = c ? (size_t)(c - v) : vn;
    }
  }
  /* Detras de una CDN (Cloudflare) todos los clientes llegan desde pocas IP: se usa la del cliente para repartir */
  if (ip && ipn && ipn < 64) *clave = crc32_de(ip, ipn);
  if (conecta || (!sube && respuesta != 101)) {
    static const char R[] = "HTTP/1.1 200 Connection established\r\n\r\n";
    memcpy(out, R, sizeof R - 1);
    return sizeof R - 1;
  }
  int k = snprintf(out, 256, "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n");
  if (ws && wsn && wsn <= 512) {
    char t[600], acc[32];
    uint8_t r[20];
    memcpy(t, ws, wsn);
    memcpy(t + wsn, "258EAFA5-E914-47DA-95CA-C5AB0DC85B11", 36);
    sha1(t, wsn + 36, r);
    base64(r, 20, acc);
    k += snprintf(out + k, 256 - (size_t)k, "Sec-WebSocket-Accept: %s\r\n", acc);
  }
  k += snprintf(out + k, 256 - (size_t)k, "\r\n");
  return (size_t)k;
}

/* ------------------------------ Proxy: conexiones ------------------------------ */
enum { E_TLS, E_PRIMERO, E_LINEA, E_CABECERA, E_MAS, E_S_METODOS, E_S_PIDE, E_PAUSA, E_CONECTA, E_TUNEL, E_CIERRA, E_FIN };
struct salida { char *b; uint32_t n, o; };        /* lo que no cupo en un socket */
struct tunel {
  struct fuente cli, des;                         /* cliente y destino local (SSH, Dropbear u OpenVPN) */
  struct plazo paso, total;
  struct salida a_cli, a_des;
  char *h;                                        /* datos del cliente aun sin entregar (o por si hay que repetir) */
  uint32_t hn, hcap, visto, clave;                /* visto: hasta donde ya se busco el fin de la cabecera */
  uint16_t puerto;
  uint8_t estado, rondas, intento;
  uint16_t turnos;
  uint8_t fin_cli : 1, sin_origen : 1, con_origen : 1, hablo : 1, otro : 1;
#ifdef CON_TLS
  SSL *ssl;
#endif
};
static struct cola q_primero, q_seguir, q_paso, q_saludo, q_turno, q_pausa1, q_pausa2, q_pausa3, q_conecta, q_prueba, q_cierre, q_aceptar;
static struct plazo p_aceptar;
static long n_tuneles;
static struct { uint64_t ventana; uint32_t n; } *cupo;       /* compartido entre procesos: SSH nuevos por cuarto de segundo */
static uint32_t cupo_max;
#ifdef CON_TLS
/* OpenSSL no toca los sockets: lee de tls_ent (lo que trajo un unico recv) y escribe en tls_sal (que sale con un unico
 * send). Son del proceso, no de cada conexion: solo tienen algo mientras se atiende un evento. */
static SSL_CTX *tls;
static BIO *tls_bio;
static char tls_ent[1 << 16], tls_sal[sizeof bufer + (1 << 16)];
static size_t tls_en, tls_eo, tls_sn;
#define ES_TLS(t) ((t)->ssl != NULL)
#else
#define ES_TLS(t) 0
#endif

static void seguir_saludo(struct tunel *t, int agotado);
static void dar_destino(struct tunel *t);

static void salida_libre(struct salida *s) {
  free(s->b);
  s->b = NULL;
  s->n = s->o = 0;
}
static int salida_guardar(struct salida *s, const char *b, size_t n) {      /* anade n bytes; -1 sin memoria */
  if (!n) return 0;
  uint32_t vivo = s->n - s->o;
  char *x = malloc(vivo + n);
  if (!x) return -1;
  if (vivo) memcpy(x, s->b + s->o, vivo);
  memcpy(x + vivo, b, n);
  free(s->b);
  s->b = x;
  s->o = 0;
  s->n = vivo + (uint32_t)n;
  return 0;
}

/* bytes que cupieron (0: ninguno), -1 error */
static ssize_t mandar(int fd, const char *b, size_t n) {
  ssize_t r = send(fd, b, n, MSG_NOSIGNAL);
  return r >= 0 ? r : errno == EAGAIN || errno == EINTR ? 0 : -1;
}

#ifdef CON_TLS
static int bio_leer(BIO *b, char *p, int n) {
  size_t k = tls_en - tls_eo;
  BIO_clear_retry_flags(b);
  if (!k) { BIO_set_retry_read(b); return -1; }
  if (k > (size_t)n) k = (size_t)n;
  memcpy(p, tls_ent + tls_eo, k);
  tls_eo += k;
  return (int)k;
}
static int bio_escribir(BIO *b, const char *p, int n) {
  BIO_clear_retry_flags(b);
  if (n < 0 || (size_t)n > sizeof tls_sal - tls_sn) return -1;
  memcpy(tls_sal + tls_sn, p, (size_t)n);
  tls_sn += (size_t)n;
  return n;
}
static long bio_control(BIO *b, int orden, long n, void *p) {
  (void)b; (void)n; (void)p;
  return orden == BIO_CTRL_FLUSH;
}
static int tls_vaciar(struct tunel *t) {          /* manda lo que OpenSSL dejo escrito; -1: el cliente ya no esta */
  size_t n = tls_sn;
  tls_sn = 0;
  ssize_t w = !n || t->a_cli.n ? 0 : mandar(t->cli.fd, tls_sal, n);
  return w < 0 || salida_guardar(&t->a_cli, tls_sal + w, n - (size_t)w) ? -1 : 0;
}
static int tls_recibir(struct tunel *t) {         /* 1 hay datos en tls_ent, 0 el cliente cerro, -1 esperar, -2 error */
  ssize_t r = recv(t->cli.fd, tls_ent, sizeof tls_ent, 0);
  tls_eo = 0;
  tls_en = r > 0 ? (size_t)r : 0;
  return r > 0 ? 1 : !r ? 0 : errno == EAGAIN || errno == EINTR ? -1 : -2;
}
/* Descifra todo lo que haya en tls_ent (siempre cabe en bufer). >0 bytes, 0 fin, -1 esperar, -2 error */
static ssize_t tls_descifrar(struct tunel *t, char *b, size_t n) {
  size_t k = 0;
  for (;;) {
    ERR_clear_error();
    int r = SSL_read(t->ssl, b + k, (int)(n - k));
    if (r > 0) { k += (size_t)r; if (k < n) continue; }
    int e = r > 0 ? SSL_ERROR_WANT_READ : SSL_get_error(t->ssl, r);
    if (tls_vaciar(t)) return -2;                 /* respuestas propias de TLS (cambio de claves, avisos) */
    if (k) return (ssize_t)k;                     /* un cierre detras de los datos: ver tls_cerrado */
    return e == SSL_ERROR_WANT_READ ? -1 : e == SSL_ERROR_ZERO_RETURN ? 0 : -2;
  }
}
static int tls_cerrado(struct tunel *t) { return ES_TLS(t) && (SSL_get_shutdown(t->ssl) & SSL_RECEIVED_SHUTDOWN); }
#else
#define tls_cerrado(t) 0
#endif

static void cerrar_cli(struct tunel *t) {
#ifdef CON_TLS
  if (t->ssl) {
    if (t->cli.fd >= 0 && !t->a_cli.n && SSL_is_init_finished(t->ssl)) {
      ERR_clear_error();
      SSL_shutdown(t->ssl);
      if (tls_sn && mandar(t->cli.fd, tls_sal, tls_sn) < 0) errno = 0;
      tls_sn = 0;
    }
    SSL_free(t->ssl);
    t->ssl = NULL;
  }
#endif
  fuente_cerrar(&t->cli);
}
static void cerrar(struct tunel *t) {
  if (t->estado == E_FIN) return;
  t->estado = E_FIN;
  plazo_quitar(&t->paso);
  plazo_quitar(&t->total);
  cerrar_cli(t);
  fuente_cerrar(&t->des);
  salida_libre(&t->a_cli);
  salida_libre(&t->a_des);
  free(t->h);
  t->h = NULL;
  n_tuneles--;
  tirar(t);
}
static void vence_cerrar(struct plazo *p) { cerrar(de(p, struct tunel, total)); }

/* >0 leidos, 0 fin, -1 hay que esperar, -2 error */
static ssize_t cli_leer(struct tunel *t, char *b, size_t n) {
#ifdef CON_TLS
  if (t->ssl) {
    int r = tls_recibir(t);
    return r > 0 ? tls_descifrar(t, b, n) : r;
  }
#endif
  ssize_t r = recv(t->cli.fd, b, n, 0);
  if (r >= 0) return r;
  return errno == EAGAIN || errno == EINTR ? -1 : -2;
}

/* Que eventos interesan segun el estado: no se lee de un lado mientras el otro no de abasto */
static void ajustar(struct tunel *t) {
  uint32_t c = 0, d = 0;
  switch (t->estado) {
    case E_FIN: return;
#ifdef CON_TLS
    case E_TLS: c = t->a_cli.n ? EPOLLIN | EPOLLOUT : EPOLLIN; break;
#endif
    case E_CIERRA:
      if (t->a_cli.n) c = EPOLLOUT;
      if (t->a_des.n) d = EPOLLOUT;
      break;
    case E_TUNEL:
      if (!t->a_des.n && !t->fin_cli) c = EPOLLIN;
      if (t->a_cli.n) c |= EPOLLOUT; else d = EPOLLIN;
      if (t->a_des.n) d |= EPOLLOUT;
      break;
    default:                                      /* saludo, pausa o conectando */
      if (!t->fin_cli && t->hn < MAX_CABECERA) c = EPOLLIN;
      /* sin TLS el saludo solo se mira, no se saca del socket: hace falta que avise una vez por cada dato nuevo */
      if (!ES_TLS(t)) c |= EPOLLRDHUP | EPOLLET;
      if (t->a_cli.n) c |= EPOLLOUT;
      if (t->estado == E_CONECTA) d = EPOLLOUT;
  }
  if (t->cli.fd >= 0 && vigilar(&t->cli, c)) { cerrar(t); return; }
  if (t->des.fd >= 0 && vigilar(&t->des, d)) cerrar(t);
}

/* Cierre ordenado: se entrega lo que ya estaba guardado y despues se cierra cada lado */
static void terminar(struct tunel *t, int cli_roto, int des_roto) {
  if (t->estado == E_FIN) return;
  if (t->estado != E_CIERRA) {
    t->estado = E_CIERRA;
    plazo_quitar(&t->paso);
    plazo_poner(&t->total, &q_cierre, vence_cerrar);
  }
  if (cli_roto) salida_libre(&t->a_cli);
  if (des_roto) salida_libre(&t->a_des);
  if (!t->a_des.n) fuente_cerrar(&t->des);
  if (!t->a_cli.n) cerrar_cli(t);
  if (!t->a_cli.n && !t->a_des.n) cerrar(t);
  else ajustar(t);
}

static int a_cliente(struct tunel *t, const char *b, size_t n) {      /* 0 bien; -1 el cliente ya no esta */
#ifdef CON_TLS
  if (t->ssl) {
    while (n) {
      ERR_clear_error();
      int r = SSL_write(t->ssl, b, n > 16384 ? 16384 : (int)n);
      if (r <= 0) { tls_sn = 0; return -1; }
      b += r;
      n -= (size_t)r;
    }
    return tls_vaciar(t);                         /* lo que quede guardado en a_cli ya va cifrado */
  }
#endif
  ssize_t w = t->a_cli.n ? 0 : mandar(t->cli.fd, b, n);
  if (w < 0 || salida_guardar(&t->a_cli, b + w, n - (size_t)w)) return -1;
  return 0;
}
static int a_destino(struct tunel *t, const char *b, size_t n) {
  ssize_t w = t->a_des.n ? 0 : mandar(t->des.fd, b, n);
  return w < 0 ? -1 : salida_guardar(&t->a_des, b + w, n - (size_t)w);
}
static int soltar(struct salida *s, int fd) {     /* reintenta lo guardado; -1 error */
  while (s->n) {
    ssize_t w = mandar(fd, s->b + s->o, s->n - s->o);
    if (w < 0) return -1;
    if (!w) return 0;
    s->o += (uint32_t)w;
    if (s->o == s->n) salida_libre(s);
  }
  return 0;
}

static int guardar(struct tunel *t, const char *b, size_t n) {        /* anade datos del cliente a t->h */
  if (t->hn + n > t->hcap) {
    uint32_t c = t->hcap ? t->hcap : 512;
    while (c < t->hn + n) c *= 2;
    char *x = realloc(t->h, c);
    if (!x) return -1;
    t->h = x;
    t->hcap = c;
  }
  memcpy(t->h + t->hn, b, n);
  t->hn += (uint32_t)n;
  return 0;
}
static void olvidar(struct tunel *t) {            /* el destino ya hablo: no habra que repetir nada */
  t->hablo = 1;
  free(t->h);
  t->h = NULL;
  t->hn = t->hcap = 0;
}

/* ---- Del cliente al destino y al reves ---- */
static void pasa_cli(struct tunel *t) {
  ssize_t r = cli_leer(t, bufer, sizeof bufer);
  if (r == -1) return;
  if (r <= 0) {
    t->fin_cli = 1;
    terminar(t, r < 0, 0);
    return;
  }
  if (!t->hablo) {                                /* copia por si el destino cierra sin saludar y hay que repetir */
    if (t->hn + (size_t)r > MAX_CABECERA) olvidar(t);
    else if (guardar(t, bufer, (size_t)r)) { cerrar(t); return; }
  }
  if (a_destino(t, bufer, (size_t)r)) terminar(t, 0, 1);
  else if (tls_cerrado(t)) { t->fin_cli = 1; terminar(t, 0, 0); }
}

static void reintentar(struct tunel *t);
static int rechazo(const char *b, ssize_t n) {    /* sshd avisa asi cuando no puede atender una conexion mas */
  static const char *const M[] = {"Exceeded MaxStartups", "Not allowed at this time"};
  for (size_t i = 0; i < N(M); i++)
    if (n >= (ssize_t)strlen(M[i]) && !memcmp(b, M[i], strlen(M[i]))) return 1;
  return 0;
}
static void pasa_des(struct tunel *t) {
  ssize_t r = recv(t->des.fd, bufer, sizeof bufer, 0);
  if (r < 0 && (errno == EAGAIN || errno == EINTR)) return;
  if (!t->hablo) {
    /* SSH o Dropbear cerraron sin dar su banner (demasiados inicios de sesion a la vez, o se estan reiniciando):
     * el cliente no se entera, se repite en un momento */
    if ((r <= 0 || rechazo(bufer, r)) && !t->fin_cli) { reintentar(t); return; }
    olvidar(t);
  }
  if (r <= 0) { terminar(t, 0, 1); return; }
  if (acuse_ya && r < 16384) opcion(t->des.fd, IPPROTO_TCP, TCP_QUICKACK, 1);     /* sshd espera el acuse para seguir */
  if (a_cliente(t, bufer, (size_t)r)) terminar(t, 1, 0);
}

static void ev_des(struct fuente *f, uint32_t ev);

static void conectado(struct tunel *t) {
  plazo_quitar(&t->paso);
  if (t->con_origen) reparto_ok = 1;
  else if (t->sin_origen && repartir && !reparto_ok) {
    repartir = 0;                                 /* desde 127.x.y.z no se puede; desde 127.0.0.1 si */
    anotar("no se puede salir desde 127.x.y.z: se usa 127.0.0.1");
  }
  t->estado = E_TUNEL;
  if (t->hn && a_destino(t, t->h, t->hn)) { reintentar(t); return; }
  if (t->fin_cli) { terminar(t, 0, 0); return; }  /* el cliente ya cerro: se entrega y se cierra */
  ajustar(t);
}

static void vence_pausa(struct plazo *p) { dar_destino(de(p, struct tunel, paso)); }
static void pausa(struct tunel *t, struct cola *q) {
  t->estado = E_PAUSA;
  plazo_poner(&t->paso, q, vence_pausa);
  ajustar(t);
}
static void reintentar(struct tunel *t) {
  static struct cola *const PAUSA[] = {&q_pausa1, &q_pausa1, &q_pausa2, &q_pausa2, &q_pausa3};
  fuente_cerrar(&t->des);
  salida_libre(&t->a_des);
  plazo_quitar(&t->paso);
  if (t->intento >= N(PAUSA) || t->fin_cli) { terminar(t, 0, 1); return; }
  t->otro ^= 1;                                   /* si hay un destino alterno, se turnan */
  if (!t->intento++ && p_alterno) dar_destino(t);
  else pausa(t, PAUSA[t->intento - 1]);
}
static void fallo_conexion(struct tunel *t, int err) {
  fuente_cerrar(&t->des);
  if (t->con_origen && err != ECONNREFUSED && !reparto_ok && !t->sin_origen) {
    t->sin_origen = 1;                            /* quiza no se pueda salir desde 127.x.y.z: se prueba sin eso */
    dar_destino(t);
  } else reintentar(t);
}
static void vence_conexion(struct plazo *p) { fallo_conexion(de(p, struct tunel, paso), ETIMEDOUT); }

static long ram_libre_mb(void) {                  /* MemAvailable; se mira como mucho una vez por segundo */
  static int fd = -1;
  static uint64_t cuando;
  static long mb = LONG_MAX;
  if (fd < 0) fd = open("/proc/meminfo", O_RDONLY | O_CLOEXEC);
  if (fd < 0 || (cuando && ahora - cuando < 1000)) return mb;
  char b[512];
  ssize_t n = pread(fd, b, sizeof b - 1, 0);
  cuando = ahora;
  if (n <= 0) return mb;
  b[n] = 0;
  char *p = strstr(b, "MemAvailable:");
  if (p) mb = strtol(p + 13, NULL, 10) / 1024;
  return mb;
}

static int cpu_libre(void) {                      /* /proc/loadavg dice cuantos procesos quieren CPU en este momento */
  static int fd = -1, sitio;
  static uint64_t cuando;
  if (fd < 0) fd = open("/proc/loadavg", O_RDONLY | O_CLOEXEC);
  if (fd < 0) return 0;
  if (cuando != ahora) {
    char b[128], *p = b;
    ssize_t n = pread(fd, b, sizeof b - 1, 0);
    cuando = ahora;
    b[n > 0 ? n : 0] = 0;
    for (int i = 0; i < 3 && p; i++) if ((p = strchr(p, ' '))) p++;
    sitio = p ? 2 * nucleos() + 1 - atoi(p) : 0;  /* este proceso cuenta como uno */
  }
  return sitio-- > 0;
}

/* Una avalancha de reconexiones (reinicio del VPS, corte de red) se atiende por orden y a un ritmo que los nucleos
 * aguantan: esperar aqui no cuesta nada; cientos de SSH negociando a la vez agotan la RAM y tardan mas todos. Con los
 * nucleos libres no espera nadie; ocupados, siempre pasan al menos cupo_max por cuarto de segundo. */
static int hay_turno(struct tunel *t) {
  if (!t->turnos && q_turno.c.sig != &q_turno.c) return 0;        /* hay cola: detras del ultimo */
  if (cpu_libre()) return 1;
  uint64_t v = ahora / 250;
  if (__atomic_load_n(&cupo->ventana, __ATOMIC_RELAXED) != v) {
    __atomic_store_n(&cupo->ventana, v, __ATOMIC_RELAXED);
    __atomic_store_n(&cupo->n, 0, __ATOMIC_RELAXED);
  }
  return __atomic_fetch_add(&cupo->n, 1, __ATOMIC_RELAXED) < cupo_max;
}

/* Terminado el saludo: 1) se entrega la conexion a un SSH nuevo (--entrega), o 2) se conecta con el puerto local */
static void dar_destino(struct tunel *t) {
  plazo_quitar(&t->paso);
  plazo_quitar(&t->total);
  int puerto = t->puerto;
  if (p_alterno && puerto == p_defecto) {
    int ligero = ram_min_mb && ram_libre_mb() < ram_min_mb;
    if (ligero ^ t->otro) puerto = p_alterno;
  }
  for (int i = 0; i < n_entregas && t->intento < 2 && !t->a_cli.n && !t->fin_cli; i++) {
    if (entregas[i].puerto != puerto || !entregas[i].sirve) continue;
    if (t->turnos < 600 && (ram_libre_mb() < ram_piso_mb || !hay_turno(t))) { t->turnos++; pausa(t, &q_turno); return; }
    if (ram_libre_mb() < ram_piso_mb / 2) { cerrar(t); return; }        /* 12 s sin RAM: antes esto que perder a los demas */
    if (!ES_TLS(t) && !t->hn) {                   /* SSH se queda con el socket del cliente: aqui se acabo el trabajo */
      if (t->cli.puesta) epoll_ctl(ep, EPOLL_CTL_DEL, t->cli.fd, NULL);     /* cerrarlo no basta: lo seguira teniendo SSH */
      t->cli.puesta = 0;
      if (pedir(i, t->cli.fd)) break;
      cerrar(t);
      return;
    }
    int s[2];                                     /* TLS: el proxy sigue en medio, pero sin pasar por la red local */
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0, s)) break;
    opcion(s[0], SOL_SOCKET, SO_SNDBUF, 131072);
    opcion(s[1], SOL_SOCKET, SO_SNDBUF, 131072);
    int mal = pedir(i, s[1]);
    close(s[1]);
    if (mal) { close(s[0]); break; }
    t->des = (struct fuente){.al = ev_des, .fd = s[0]};
    t->con_origen = 0;
    conectado(t);
    return;
  }
  if (directo) {                                  /* no hay otro servicio detras de este puerto */
    if (t->intento++ < 5) pausa(t, &q_pausa1); else cerrar(t);
    return;
  }
  int fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
  if (fd < 0) { cerrar(t); return; }
  t->des = (struct fuente){.al = ev_des, .fd = fd};
  opcion(fd, IPPROTO_TCP, TCP_NODELAY, 1);
  opcion(fd, SOL_SOCKET, SO_RCVBUF, 131072);      /* cola corta entre SSH y el proxy: menos RAM y menos retraso */
  t->con_origen = repartir && !t->sin_origen;
  if (t->con_origen) {                            /* cada cliente sale de su propia 127.x.y.z (limites por IP de Dropbear) */
    uint32_t h = t->clave;
    struct sockaddr_in o = {.sin_family = AF_INET};
    o.sin_addr.s_addr = htonl(127u << 24 | (1 + h % 254) << 16 | (h >> 8 & 255) << 8 | (1 + (h >> 16) % 254));
    opcion(fd, IPPROTO_IP, IP_BIND_ADDRESS_NO_PORT, 1);
    if (bind(fd, (void *)&o, sizeof o)) { fallo_conexion(t, errno); return; }
  }
  struct sockaddr_in d = {.sin_family = AF_INET, .sin_port = htons((uint16_t)puerto)};
  d.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  if (!connect(fd, (void *)&d, sizeof d)) { conectado(t); return; }
  if (errno != EINPROGRESS) { fallo_conexion(t, errno); return; }
  t->estado = E_CONECTA;
  plazo_poner(&t->paso, t->con_origen && !reparto_ok ? &q_prueba : &q_conecta, vence_conexion);
  ajustar(t);
}

/* ---- Saludo: el mismo guion que vps-proxy.py. Sin TLS los datos se miran sin sacarlos del socket (MSG_PEEK) y solo se
 * retira la cabecera: lo que venga detras (el banner del cliente) lo lee SSH cuando reciba la conexion ---- */
struct vista { char *b; size_t n; };
static int mirar(struct tunel *t, struct vista *v) {      /* 0 bien, -1 el cliente ya no esta */
  if (ES_TLS(t)) { v->b = t->h; v->n = t->hn; return 0; }
  ssize_t r = recv(t->cli.fd, bufer, MAX_CABECERA + 1, MSG_PEEK);
  if (r < 0 && errno != EAGAIN && errno != EINTR) return -1;
  if (!r) t->fin_cli = 1;
  v->b = bufer;
  v->n = r > 0 ? (size_t)r : 0;
  return 0;
}
static void gastar(struct tunel *t, struct vista *v, size_t n) {
  if (!n) return;
  t->visto = 0;
  if (!ES_TLS(t)) {
    for (size_t k = 0; k < n;) {
      ssize_t r = recv(t->cli.fd, v->b, n - k, MSG_TRUNC);      /* TCP: descarta sin copiar */
      if (r <= 0) break;
      k += (size_t)r;
    }
    ssize_t r = recv(t->cli.fd, bufer, MAX_CABECERA + 1, MSG_PEEK);
    v->n = r > 0 ? (size_t)r : 0;
    return;
  }
  t->hn -= (uint32_t)n;
  if (t->hn) memmove(t->h, t->h + n, t->hn);
  v->n = t->hn;
}
static void sin_blancos(struct tunel *t, struct vista *v) {   /* saltos y espacios sueltos antes de un payload o del banner */
  size_t k = 0;
  while (k < v->n && (v->b[k] == '\r' || v->b[k] == '\n' || v->b[k] == ' ' || v->b[k] == '\t')) k++;
  gastar(t, v, k);
}
static void vence_paso(struct plazo *p) { seguir_saludo(de(p, struct tunel, paso), 1); }
static void esperar(struct tunel *t, struct cola *q) { plazo_poner(&t->paso, q, vence_paso); ajustar(t); }

static void seguir_saludo(struct tunel *t, int agotado) {
  struct vista v;
  if (mirar(t, &v)) { cerrar(t); return; }
  for (;;) switch (t->estado) {
    case E_PRIMERO:
      if (!v.n) {
        if (t->fin_cli) { cerrar(t); return; }
        if (!agotado) { ajustar(t); return; }
        dar_destino(t);                           /* SSH directo: el servidor habla primero */
        return;
      }
      agotado = 0;
      t->estado = con_socks && v.b[0] == 5 ? E_S_METODOS : E_LINEA;
      continue;
    case E_LINEA:
      sin_blancos(t, &v);
      if (!v.n && !t->rondas && !t->fin_cli) {    /* hasta ahora solo blancos: el payload viene detras */
        t->estado = E_MAS;
        esperar(t, &q_seguir);
        return;
      }
      if (!es_payload(v.b, v.n)) {
        /* un banner SSH (o su comienzo) sigue; lo binario no es SSH: no se gasta un proceso de SSH en rechazarlo */
        if (v.n && memcmp(v.b, "SSH-", v.n < 4 ? v.n : 4)) { terminar(t, 0, 1); return; }
        dar_destino(t);
        return;
      }
      if (t->rondas >= MAX_RONDAS) { terminar(t, 0, 1); return; }
      t->estado = E_CABECERA;
      agotado = 0;
      continue;
    case E_CABECERA: {
      size_t ini, fin;
      if (!fin_cabecera(v.b, v.n, t->visto > 8 && t->visto <= v.n ? t->visto - 8 : 0, &ini, &fin)) {
        t->visto = (uint32_t)v.n;
        if (!agotado) {
          if (t->fin_cli || v.n > MAX_CABECERA) { cerrar(t); return; }
          esperar(t, &q_seguir);
          return;
        }
        ini = fin = v.n;                          /* ya no llega nada: lo recibido es el payload completo */
      }
      char r[256];
      int puerto = t->puerto;
      size_t n = responder(v.b, ini, &puerto, &t->clave, r);
      t->puerto = (uint16_t)puerto;
      gastar(t, &v, fin);
      if (a_cliente(t, r, n)) { cerrar(t); return; }
      t->rondas++;
      agotado = 0;
      sin_blancos(t, &v);
      if (v.n) { t->estado = E_LINEA; continue; }
      t->estado = E_MAS;                          /* espera el siguiente payload o el banner SSH */
      if (t->fin_cli) { terminar(t, 0, 1); return; }
      esperar(t, &q_seguir);
      return;
    }
    case E_MAS:
      if (!v.n) {
        if (t->fin_cli) { terminar(t, 0, 1); return; }
        if (!agotado) { ajustar(t); return; }
        dar_destino(t);
        return;
      }
      agotado = 0;
      sin_blancos(t, &v);
      if (!v.n) { dar_destino(t); return; }
      t->estado = E_LINEA;
      continue;
    case E_S_METODOS: {
      if (v.n < 2 || v.n < 2u + (uint8_t)v.b[1]) goto falta;
      int libre = memchr(v.b + 2, 0, (uint8_t)v.b[1]) != NULL;
      gastar(t, &v, 2u + (uint8_t)v.b[1]);
      if (a_cliente(t, libre ? "\5\0" : "\5\xff", 2)) { cerrar(t); return; }
      if (!libre) { terminar(t, 0, 1); return; }
      t->estado = E_S_PIDE;
      agotado = 0;
      continue;
    }
    case E_S_PIDE: {
      char host[256];
      size_t n;
      if (v.n < 4) goto falta;
      uint8_t orden = (uint8_t)v.b[1], tipo = (uint8_t)v.b[3], cod = 0;
      if (tipo == 1) {
        n = 10;
        if (v.n < n) goto falta;
        inet_ntop(AF_INET, v.b + 4, host, sizeof host);
      } else if (tipo == 4) {
        n = 22;
        if (v.n < n) goto falta;
        inet_ntop(AF_INET6, v.b + 4, host, sizeof host);
      } else if (tipo == 3) {
        if (v.n < 5) goto falta;
        size_t k = (uint8_t)v.b[4];
        n = 7 + k;
        if (v.n < n) goto falta;
        memcpy(host, v.b + 5, k);
        host[k] = 0;
        if (strlen(host) != k) host[0] = 0;
      } else { cod = 8; n = v.n; host[0] = 0; }
      if (!cod) {
        int p = (uint8_t)v.b[n - 2] << 8 | (uint8_t)v.b[n - 1];
        if (orden != 1) cod = 7;
        else if (!p || !(p == p_defecto || permitido[p]) || !es_propio(host, strlen(host))) cod = 2;
        else t->puerto = (uint16_t)p;
      }
      gastar(t, &v, n);
      char r[10] = {5, (char)cod, 0, 1, 0, 0, 0, 0, 0, 0};
      if (a_cliente(t, r, 10)) { cerrar(t); return; }
      if (cod) { terminar(t, 0, 1); return; }
      dar_destino(t);
      return;
    }
    falta:
      if (t->fin_cli || agotado) { cerrar(t); return; }
      esperar(t, &q_paso);
      return;
    default:
      return;
  }
}

static void recibir_saludo(struct tunel *t, int ya) {      /* datos del cliente antes de tener destino; ya: TLS los tiene en tls_ent */
#ifdef CON_TLS
  if (ES_TLS(t)) {
    ssize_t r = ya ? tls_descifrar(t, bufer, sizeof bufer) : cli_leer(t, bufer, sizeof bufer);
    if (r == -1) { ajustar(t); return; }
    if (r == -2) { cerrar(t); return; }
    if (r && guardar(t, bufer, (size_t)r)) { cerrar(t); return; }
    if (!r || tls_cerrado(t)) t->fin_cli = 1;
  }
#else
  (void)ya;
#endif
  if (t->estado == E_PAUSA || t->estado == E_CONECTA) ajustar(t);     /* ya hay destino: se entrega al conectar */
  else seguir_saludo(t, 0);
}

#ifdef CON_TLS
static void saludo_tls(struct tunel *t) {
  int r = tls_recibir(t);
  if (r == -1) return;
  if (r <= 0) { cerrar(t); return; }
  ERR_clear_error();
  r = SSL_accept(t->ssl);
  int e = r == 1 ? SSL_ERROR_NONE : SSL_get_error(t->ssl, r);
  if (tls_vaciar(t) || (e != SSL_ERROR_NONE && e != SSL_ERROR_WANT_READ)) { cerrar(t); return; }
  if (r != 1) { ajustar(t); return; }
  t->estado = E_PRIMERO;
  plazo_poner(&t->paso, &q_primero, vence_paso);
  if (tls_eo < tls_en) recibir_saludo(t, 1);      /* los datos llegaron junto al final del saludo TLS */
  else ajustar(t);
}
#endif

static void ev_cli(struct fuente *f, uint32_t ev) {
  struct tunel *t = de(f, struct tunel, cli);
  int leer = (ev & (EPOLLIN | EPOLLRDHUP | EPOLLERR | EPOLLHUP)) != 0;
  if (t->a_cli.n && (ev & EPOLLOUT) && soltar(&t->a_cli, t->cli.fd)) { terminar(t, 1, 0); return; }
#ifdef CON_TLS
  if (t->estado == E_TLS) {
    if (leer) saludo_tls(t); else ajustar(t);
    return;
  }
#endif
  if (t->estado == E_CIERRA) {
    if (t->a_cli.n && (ev & (EPOLLERR | EPOLLHUP))) salida_libre(&t->a_cli);
    terminar(t, 0, 0);
    return;
  }
  if (t->estado != E_TUNEL) {
    if (ev & (EPOLLERR | EPOLLHUP)) { cerrar(t); return; }
    if ((ev & EPOLLRDHUP) && (t->estado == E_PAUSA || t->estado == E_CONECTA)) { cerrar(t); return; }
    if (leer && !t->fin_cli) recibir_saludo(t, 0); else ajustar(t);
    return;
  }
  if (t->a_des.n || t->fin_cli) {                 /* no se lee: el destino no da abasto */
    if (ev & (EPOLLERR | EPOLLHUP)) { terminar(t, 1, 0); return; }
  } else if (leer) pasa_cli(t);
  ajustar(t);
}

static void ev_des(struct fuente *f, uint32_t ev) {
  struct tunel *t = de(f, struct tunel, des);
  if (t->estado == E_CONECTA) {
    int e = 0;
    socklen_t l = sizeof e;
    getsockopt(f->fd, SOL_SOCKET, SO_ERROR, &e, &l);
    if (e) fallo_conexion(t, e);
    else if (ev & EPOLLOUT) conectado(t);
    return;
  }
  if (t->a_des.n && (ev & EPOLLOUT) && soltar(&t->a_des, t->des.fd)) {
    if (t->hablo || t->estado != E_TUNEL) terminar(t, 0, 1); else reintentar(t);
    return;
  }
  if (t->estado == E_CIERRA) {
    if (t->a_des.n && (ev & (EPOLLERR | EPOLLHUP))) salida_libre(&t->a_des);
    terminar(t, 0, 0);
    return;
  }
  if (t->estado != E_TUNEL) return;
  if (ev & (EPOLLIN | EPOLLERR | EPOLLHUP)) {
    if (!t->a_cli.n) pasa_des(t);
    else if (ev & (EPOLLERR | EPOLLHUP)) { terminar(t, 0, 1); return; }
  }
  if (t->estado == E_TUNEL) ajustar(t);
}

static void vence_total(struct plazo *p) {
  struct tunel *t = de(p, struct tunel, total);
  if (t->estado < E_PAUSA) cerrar(t);             /* un cliente que gotea bytes no ocupa sitio para siempre */
}

static void vence_aceptar(struct plazo *p) {
  (void)p;
  if (retirado) return;
  for (int i = 0; i < mi_grupo->n; i++)
    if (mi_grupo->f[i].fd >= 0) vigilar(&mi_grupo->f[i], EPOLLIN);
}

static void ev_acepta(struct fuente *f, uint32_t ev) {
  (void)ev;
  for (int i = 0; i < 256; i++) {
    struct sockaddr_storage d;
    socklen_t l = sizeof d;
    int fd = accept4(f->fd, (void *)&d, &l, SOCK_NONBLOCK | SOCK_CLOEXEC);
    struct tunel *t = NULL;
    if (fd < 0) {
      if (errno == EAGAIN) return;
      if (errno == EINTR || errno == ECONNABORTED || errno == EPROTO) continue;
    } else if (!(t = calloc(1, sizeof *t))) close(fd);
    if (!t) {                                     /* sin descriptores o sin memoria: se respira un momento */
      if (retirado) return;
      for (int k = 0; k < mi_grupo->n; k++) vigilar(&mi_grupo->f[k], 0);
      plazo_poner(&p_aceptar, &q_aceptar, vence_aceptar);
      return;
    }
    n_tuneles++;
    t->cli = (struct fuente){.al = ev_cli, .fd = fd};
    t->des.fd = -1;
    t->puerto = (uint16_t)p_defecto;
    char ip[INET6_ADDRSTRLEN] = "";
    if (d.ss_family == AF_INET) inet_ntop(AF_INET, &((struct sockaddr_in *)&d)->sin_addr, ip, sizeof ip);
    else if (d.ss_family == AF_INET6) inet_ntop(AF_INET6, &((struct sockaddr_in6 *)&d)->sin6_addr, ip, sizeof ip);
    else {                                        /* socket unix (detras de stunnel): no se sabe la IP */
      static uint32_t serie;
      snprintf(ip, sizeof ip, "%d-%u", (int)getpid(), serie++);
    }
    t->clave = crc32_de(ip, strlen(ip));
    if (directo) { dar_destino(t); continue; }
    plazo_poner(&t->total, &q_saludo, vence_total);
#ifdef CON_TLS
    if (tls) {
      t->estado = E_TLS;
      t->ssl = SSL_new(tls);
      if (!t->ssl) { cerrar(t); continue; }
      BIO_up_ref(tls_bio);
      SSL_set_bio(t->ssl, tls_bio, tls_bio);
      SSL_set_accept_state(t->ssl);
      ajustar(t);
      continue;
    }
#endif
    t->estado = E_PRIMERO;
    plazo_poner(&t->paso, &q_primero, vence_paso);
    ajustar(t);
  }
}

static int proxy_quedan(void) { return n_tuneles > 0; }

static void proxy_empezar(struct grupo *g) {
  cola_nueva(&q_primero, 3000);         /* cliente SSH que espera el banner del servidor */
  cola_nueva(&q_seguir, 1000);          /* despues de responder un payload, espera mas datos */
  cola_nueva(&q_paso, 10000);           /* cada paso de SOCKS5 */
  cola_nueva(&q_saludo, 60000);         /* tiempo total del saludo */
  cola_nueva(&q_turno, 20);             /* espera de turno para abrir una sesion (hasta 12 s) */
  cola_nueva(&q_pausa1, 300);           /* reintentos hacia SSH o Dropbear */
  cola_nueva(&q_pausa2, 1000);
  cola_nueva(&q_pausa3, 2000);
  cola_nueva(&q_conecta, 8000);
  cola_nueva(&q_prueba, 3000);          /* primera salida desde 127.x.y.z */
  cola_nueva(&q_cierre, 120000);        /* cliente que dejo de recibir */
  cola_nueva(&q_aceptar, 200);
  for (int i = 0; i < g->n; i++) {
    g->f[i].al = ev_acepta;
    vigilar(&g->f[i], EPOLLIN);
  }
}

#ifdef CON_TLS
static char *certificados;
static int tls_preparar(void) {
  BIO_METHOD *m = BIO_meth_new(BIO_get_new_index() | BIO_TYPE_SOURCE_SINK, "vps-motor");
  if (!m || !BIO_meth_set_read(m, bio_leer) || !BIO_meth_set_write(m, bio_escribir) || !BIO_meth_set_ctrl(m, bio_control)) return -1;
  tls_bio = BIO_new(m);
  if (!tls_bio) return -1;
  BIO_set_init(tls_bio, 1);
  return 0;
}
/* Un PEM con certificado y clave, o varios separados por comas (RSA y ECDSA a la vez: cada cliente usa el que entienda) */
static SSL_CTX *tls_contexto(void) {
  SSL_CTX *x = SSL_CTX_new(TLS_server_method());
  if (!x) return NULL;
  SSL_CTX_set_mode(x, SSL_MODE_RELEASE_BUFFERS);
  SSL_CTX_set_options(x, SSL_OP_NO_COMPRESSION | SSL_OP_NO_RENEGOTIATION | SSL_OP_CIPHER_SERVER_PREFERENCE |
                             SSL_OP_PRIORITIZE_CHACHA);
  SSL_CTX_set_dh_auto(x, 1);
  SSL_CTX_set_session_id_context(x, (const unsigned char *)"vpspanel", 8);
  SSL_CTX_set_session_cache_mode(x, SSL_SESS_CACHE_SERVER);
  SSL_CTX_sess_set_cache_size(x, 2048);
  SSL_CTX_set_timeout(x, 3600);
  SSL_CTX_set_num_tickets(x, 1);
  int aes = 1;
#if defined(__x86_64__) || defined(__i386__)
  aes = __builtin_cpu_supports("aes") != 0;
#endif
  /* los mismos cifrados que ofrece OpenSSL por defecto, con los mas rapidos para este procesador primero */
  if (aes) {
    SSL_CTX_set_ciphersuites(x, "TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256");
    SSL_CTX_set_cipher_list(x, "ECDHE+AES128+AESGCM:ECDHE+AESGCM:ECDHE+CHACHA20:ALL:!COMPLEMENTOFDEFAULT:!eNULL");
  } else {
    SSL_CTX_set_ciphersuites(x, "TLS_CHACHA20_POLY1305_SHA256:TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384");
    SSL_CTX_set_cipher_list(x, "ECDHE+CHACHA20:ECDHE+AES128+AESGCM:ECDHE+AESGCM:ALL:!COMPLEMENTOFDEFAULT:!eNULL");
  }
  char *l = strdup(certificados), *sv = NULL;
  int ok = 0;
  for (char *f = strtok_r(l, ",", &sv); f; f = strtok_r(NULL, ",", &sv)) {
    if (SSL_CTX_use_certificate_chain_file(x, f) == 1 && SSL_CTX_use_PrivateKey_file(x, f, SSL_FILETYPE_PEM) == 1 &&
        SSL_CTX_check_private_key(x) == 1) { ok++; continue; }
    char e[200];
    ERR_error_string_n(ERR_get_error(), e, sizeof e);
    ERR_clear_error();
    anotar("certificado %s: %s", f, e);
    if (!ok) break;                               /* el primero es obligatorio; los demas, no */
  }
  free(l);
  if (ok) return x;
  SSL_CTX_free(x);
  return NULL;
}
static int tls_recargar(void) {
  SSL_CTX *x = tls_contexto();
  if (!x) { anotar("no se cambian los certificados"); return -1; }
  unsigned char k[256];
  long n = SSL_CTX_get_tlsext_ticket_keys(tls, NULL, 0);      /* mismas claves de sesion: se sigue reanudando */
  if (n > 0 && n <= (long)sizeof k && SSL_CTX_get_tlsext_ticket_keys(tls, k, n) == 1) SSL_CTX_set_tlsext_ticket_keys(x, k, n);
  SSL_CTX_free(tls);
  tls = x;
  return 0;
}
#endif

static void lista_puertos(const char *s) {
  while (*s) {
    char *e;
    long v = strtol(s, &e, 10);
    if (e != s && v > 0 && v < 65536) permitido[v] = 1;
    s = *e ? e + 1 : e;
    if (e == s) break;
  }
}

static int modo_proxy(int argc, char **argv) {
  const char *l = NULL;
  int w = 0;
  static const char *const YO[] = {"127.0.0.1", "localhost", "::1", "0.0.0.0", "::", "ip6-localhost"};
  for (size_t i = 0; i < N(YO); i++) propio(YO[i]);
  for (int i = 2; i < argc; i++) {
    const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
    if (!strcmp(a, "--socks")) { con_socks = 1; continue; }
    if (!strcmp(a, "--no-spread")) { repartir = 0; continue; }
    if (!strcmp(a, "--quickack")) { acuse_ya = 1; continue; }
    if (!strcmp(a, "--directo")) { directo = 1; continue; }
    if (!v) { anotar("falta el valor de %s", a); return 2; }
    i++;
    if (!strcmp(a, "-l")) l = v;
    else if (!strcmp(a, "-n")) yo = v;
    else if (!strcmp(a, "-t")) p_defecto = atoi(v);
    else if (!strcmp(a, "-a")) lista_puertos(v);
    else if (!strcmp(a, "-s")) respuesta = atoi(v);
    else if (!strcmp(a, "-w")) w = atoi(v);
    else if (!strcmp(a, "--alterno")) p_alterno = atoi(v);
    else if (!strcmp(a, "--ram-min")) ram_min_mb = atol(v);
    else if (!strcmp(a, "--vivero")) { if (!access(v, R_OK)) vivero = v; }
    else if (!strcmp(a, "--entrega") && n_entregas < (int)N(entregas)) {        /* PUERTO:orden,argumento,argumento... */
      struct entrega *e = &entregas[n_entregas];
      char *c = strdup(v), *sv = NULL, *x = c ? strtok_r(c, ":", &sv) : NULL;
      size_t k = 0;
      e->puerto = x ? atoi(x) : 0;
      e->canal = e->nuevo = -1;
      while ((x = strtok_r(NULL, ",", &sv)) && k < N(e->arg) - 1) e->arg[k++] = x;
      if (e->puerto && k && !access(e->arg[0], X_OK)) n_entregas++;
      else anotar("--entrega no valida: %s", v);
    }
    else if (!strcmp(a, "--self")) {
      char *c = strdup(v), *sv = NULL;
      for (char *x = strtok_r(c, ",", &sv); x; x = strtok_r(NULL, ",", &sv)) propio(x);
      free(c);
    }
#ifdef CON_TLS
    else if (!strcmp(a, "--tls")) certificados = strdup(v);
#endif
    else { anotar("opcion desconocida: %s", a); return 2; }
  }
  char nombre[256] = "";
  if (!gethostname(nombre, sizeof nombre - 1)) propio(nombre);
  if (!l || p_defecto < 1 || p_defecto > 65535 || (respuesta != 101 && respuesta != 200)) {
    anotar("uso: vps-motor proxy -l ESCUCHA -t PUERTO [-a PUERTOS] [-s 101|200] [--self IPS] [--socks] [--tls PEM]");
    return 2;
  }
  if (p_alterno == p_defecto) p_alterno = 0;
  preparar_proceso();
#ifdef CON_TLS
  if (certificados) {
    if (tls_preparar() || !(tls = tls_contexto())) return 1;
    recargar = tls_recargar;
  }
#endif
  crear_grupos(w > 0 ? (w > 64 ? 64 : w) : nucleos());
  if (!strncmp(l, "unix:", 5)) {
    struct sockaddr_un d = {.sun_family = AF_UNIX};
    if (strlen(l + 5) >= sizeof d.sun_path) { anotar("ruta demasiado larga"); return 2; }
    strcpy(d.sun_path, l + 5);
    unlink(d.sun_path);
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0 || bind(fd, (void *)&d, sizeof d) || chmod(d.sun_path, 0660) || listen(fd, 4096)) {
      anotar("no se pudo escuchar en %s: %s", l, strerror(errno));
      return 1;
    }
    for (int g = 0; g < n_grupos; g++) grupos[g].f[grupos[g].n++].fd = fd;
  } else {
    const char *h, *dp = strrchr(l, ':');
    size_t hn;
    int p = dp ? partir_destino(l, strlen(l), &h, &hn) : atoi(l);
    if (p < 1 || p > 65535) { anotar("puerto no valido: %s", l); return 2; }
    if (dp) {
      char host[64];
      snprintf(host, sizeof host, "%.*s", (int)hn, h);
      if (abrir_puerto(host, p, strchr(host, ':') ? AF_INET6 : AF_INET, 4096)) {
        anotar("no se pudo escuchar en %s: %s", l, strerror(errno));
        return 1;
      }
    } else {
      if (abrir_puerto("0.0.0.0", p, AF_INET, 4096)) {
        anotar("no se pudo escuchar en el puerto %d: %s", p, strerror(errno));
        return 1;
      }
      if (abrir_puerto("::", p, AF_INET6, 4096)) anotar("sin IPv6 en el puerto %d (%s): solo IPv4", p, strerror(errno));
    }
    /* mantiene el NAT movil y suelta a los clientes que desaparecieron; lo heredan las conexiones aceptadas */
    for (int g = 0; g < n_grupos; g++)
      for (int i = 0; i < grupos[g].n; i++) {
        int fd = grupos[g].f[i].fd;
        opcion(fd, SOL_SOCKET, SO_KEEPALIVE, 1);
        opcion(fd, IPPROTO_TCP, TCP_KEEPIDLE, 60);
        opcion(fd, IPPROTO_TCP, TCP_KEEPINTVL, 30);
        opcion(fd, IPPROTO_TCP, TCP_KEEPCNT, 8);
        opcion(fd, IPPROTO_TCP, TCP_NOTSENT_LOWAT, 131072);
      }
  }
  if (n_entregas) {
    cupo = mmap(NULL, sizeof *cupo, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    if (cupo == MAP_FAILED) return 1;
    cupo_max = 12u * (uint32_t)nucleos();
    long total = (long)((unsigned long long)sysconf(_SC_PHYS_PAGES) * (unsigned long long)sysconf(_SC_PAGESIZE) >> 20);
    ram_piso_mb = total / 32 > 96 ? 96 : total / 32;
    for (int i = 0; i < n_entregas; i++)
      if (!(entregas[i].sirve = entrega_probar(&entregas[i])))
        anotar("%s %s no responde: se conecta al puerto %d", entregas[i].arg[0], entregas[i].arg[1], entregas[i].puerto);
  }
  if (directo && (!n_entregas || entregas[0].puerto != p_defecto || !entregas[0].sirve)) {
    anotar("--directo necesita una --entrega que funcione para el puerto %d", p_defecto);
    return 1;
  }
  anotar("escuchando en %s -> puerto %d (procesos: %d%s%s)", l, p_defecto, n_grupos,
#ifdef CON_TLS
         tls ? ", TLS" :
#endif
         "", n_entregas && entregas[0].sirve ? ", entrega directa a SSH" : "");
  trabajo_empezar = proxy_empezar;
  trabajo_quedan = proxy_quedan;
  return dirigir();
}

/* ------------------------------ UDPGW ------------------------------
 * El UDP de los clientes de un tunel SSH, con el protocolo de badvpn-udpgw: [largo LE16][marcas][numero LE16][ip][puerto][datos].
 * Frente a badvpn-udpgw:
 *   - Una conversacion UDP ocupa unos cientos de bytes, no varios buferes del tamano maximo, y caduca cuando nadie la usa.
 *   - Lo que llega junto sale junto: varios datagramas en una sola escritura (menos trabajo aqui y tambien en sshd, que
 *     cifra un paquete en vez de diez). Los datagramas que el kernel ya junto (UDP_GRO) se leen de una vez.
 *   - Un cliente lento no acumula 1 MB de respuestas viejas por delante de un juego o una llamada: la cola es corta, las
 *     conversaciones se turnan y la que llevaba un rato callada pasa primero. */
#define GW_KEEPALIVE 1
#define GW_NUEVA 2
#define GW_DNS 4
#define GW_IPV6 8
#define GW_LISTAS 16                    /* tabla pequena dentro del usuario; crece si abre muchas */

struct usuario;
struct flujo {                          /* una conversacion: un socket UDP */
  struct fuente f;
  struct plazo vida;
  struct usuario *u;
  struct flujo *hsig, *rant, *rsig, *uant, *usig;       /* tabla por numero, anillo de listos, orden de uso */
  uint64_t uso, servido;
  union { struct sockaddr s; struct sockaddr_in v4; struct sockaddr_in6 v6; } d;
  socklen_t dl;
  uint16_t num;
  uint8_t listo, corto, ncab;
  uint8_t cab[23];                      /* cabecera ya armada para las respuestas (el largo se pone al final) */
};
struct usuario {                        /* una conexion TCP desde sshd */
  struct fuente f;
  struct plazo vida;
  struct salida sal;                    /* respuesta a medio mandar */
  char *resto;                          /* paquete a medio recibir */
  uint32_t nresto, n, mascara;
  struct flujo **tabla, *listos, *viejo, *nuevo, *base[GW_LISTAS];
  struct usuario *psig;
  uint8_t pend, muerto;
};
static struct cola q_usuario, q_flujo, q_corto;
static struct usuario *pendientes;
static uint32_t max_flujos = 256;
static int bufer_flujo;                 /* 0: el del sistema (lo ajusta la optimizacion de red) */
static long n_usuarios, n_flujos, tope_flujos = LONG_MAX;     /* de este proceso */
static struct { struct flujo *f; int n; struct mmsghdr m[64]; struct iovec v[64]; } tanda;

static void gw_pendiente(struct usuario *u) {
  if (u->pend || u->muerto) return;
  u->pend = 1;
  u->psig = pendientes;
  pendientes = u;
}
static void listo_quitar(struct flujo *f) {
  if (!f->listo) return;
  f->listo = 0;
  if (f->rsig == f) f->u->listos = NULL;
  else {
    f->rant->rsig = f->rsig;
    f->rsig->rant = f->rant;
    if (f->u->listos == f) f->u->listos = f->rsig;
  }
}
static void listo_poner(struct flujo *f) {
  struct usuario *u = f->u;
  if (f->listo) return;
  f->listo = 1;
  if (!u->listos) { u->listos = f->rant = f->rsig = f; return; }
  f->rsig = u->listos;
  f->rant = u->listos->rant;
  f->rant->rsig = f->rsig->rant = f;
  if (ahora - f->servido > 20) u->listos = f;     /* llevaba un rato callada (DNS, juego, voz): pasa delante de las descargas */
}
static void uso_quitar(struct flujo *f) {
  struct usuario *u = f->u;
  if (f->uant) f->uant->usig = f->usig; else u->viejo = f->usig;
  if (f->usig) f->usig->uant = f->uant; else u->nuevo = f->uant;
}
static void uso_poner(struct flujo *f) {          /* al final: la mas reciente */
  struct usuario *u = f->u;
  f->uant = u->nuevo;
  f->usig = NULL;
  if (u->nuevo) u->nuevo->usig = f; else u->viejo = f;
  u->nuevo = f;
}
static void usar(struct flujo *f) {
  f->uso = ahora;
  if (f->u->nuevo != f) { uso_quitar(f); uso_poner(f); }
}
static void flujo_cerrar(struct flujo *f) {
  struct usuario *u = f->u;
  struct flujo **p = &u->tabla[f->num & u->mascara];
  while (*p != f) p = &(*p)->hsig;
  *p = f->hsig;
  u->n--;
  n_flujos--;
  listo_quitar(f);
  uso_quitar(f);
  plazo_quitar(&f->vida);
  fuente_cerrar(&f->f);
  tirar(f);
}
static void flujo_vence(struct plazo *p) {        /* el plazo no se mueve con cada paquete: al vencer se mira el ultimo uso */
  struct flujo *f = de(p, struct flujo, vida);
  struct cola *q = f->corto ? &q_corto : &q_flujo;
  if (ahora - f->uso >= q->ms) flujo_cerrar(f); else plazo_poner(p, q, flujo_vence);
}
static void usuario_cerrar(struct usuario *u) {
  if (u->muerto) return;
  while (u->viejo) flujo_cerrar(u->viejo);
  if (u->tabla != u->base) free(u->tabla);
  plazo_quitar(&u->vida);
  fuente_cerrar(&u->f);
  salida_libre(&u->sal);
  free(u->resto);
  u->resto = NULL;
  u->muerto = 1;
  n_usuarios--;
  if (!u->pend) tirar(u);                         /* si esta en la lista de pendientes, lo suelta ella */
}
static void usuario_vence(struct plazo *p) { usuario_cerrar(de(p, struct usuario, vida)); }

static void tanda_mandar(void) {                  /* los datagramas seguidos de una misma conversacion, con una sola llamada */
  int k = 0;
  while (k < tanda.n) {
    int r = tanda.n - k == 1 ? (sendmsg(tanda.f->f.fd, &tanda.m[k].msg_hdr, MSG_DONTWAIT | MSG_NOSIGNAL) < 0 ? -1 : 1)
                             : sendmmsg(tanda.f->f.fd, tanda.m + k, (unsigned)(tanda.n - k), MSG_DONTWAIT | MSG_NOSIGNAL);
    if (r <= 0) {
      if (errno == EINTR) continue;
      if (errno == EAGAIN || errno == ENOBUFS) break;
      r = 1;                                      /* ese datagrama no puede salir (destino imposible, demasiado grande) */
    }
    k += r;
  }
  tanda.n = 0;
  tanda.f = NULL;
}

static int servidor_dns(struct sockaddr_in *d) {  /* el primero (IPv4) de /etc/resolv.conf; se relee como mucho cada 10 s */
  static struct sockaddr_in s;
  static uint64_t cuando;
  if (!cuando || ahora - cuando > 10000) {
    FILE *a = fopen("/etc/resolv.conf", "re");
    char l[256], ip[64];
    cuando = ahora;
    s.sin_family = 0;
    while (a && !s.sin_family && fgets(l, sizeof l, a))
      if (sscanf(l, " nameserver %63s", ip) == 1 && inet_pton(AF_INET, ip, &s.sin_addr) == 1) s.sin_family = AF_INET;
    if (a) fclose(a);
    s.sin_port = htons(53);
  }
  *d = s;
  return s.sin_family ? 0 : -1;
}

static void ev_flujo(struct fuente *f, uint32_t ev) {      /* por flanco: queda en la lista de listos hasta que se vacie */
  struct flujo *x = de(f, struct flujo, f);
  (void)ev;
  listo_poner(x);
  gw_pendiente(x->u);
}

/* Entre todos los usuarios se esta cerca de agotar los puertos de salida del VPS (o la RAM): sale una conversacion que
 * lleve callada un rato, primero las de DNS. Sin esto, al llegar al limite nadie podia abrir ninguna mas. */
static void hacer_sitio(struct usuario *u) {
  struct cola *q[] = {&q_corto, &q_flujo};
  for (int i = 0; i < 2; i++)
    for (int k = 0; k < 64 && q[i]->c.sig != &q[i]->c; k++) {
      struct flujo *f = de(q[i]->c.sig, struct flujo, vida);
      if (ahora - f->uso >= (i ? 5000 : 1000)) { flujo_cerrar(f); return; }
      plazo_poner(&f->vida, q[i], flujo_vence);           /* en uso: al final de la cola, para no volver a mirarla enseguida */
    }
  if (u->viejo) flujo_cerrar(u->viejo);                   /* todas en uso: la mas antigua de quien pide otra */
}

static struct flujo *flujo_abrir(struct usuario *u, uint16_t num, uint8_t marcas, const char *dir) {
  int v6 = marcas & GW_IPV6 ? 1 : 0;
  if (u->n >= max_flujos) flujo_cerrar(u->viejo);
  else if (n_flujos >= tope_flujos) hacer_sitio(u);
  if (u->n > 2 * u->mascara && u->mascara < 1023) {       /* mas cajones: buscar por numero sigue siendo inmediato */
    uint32_t m = (u->mascara + 1) * 4 - 1;
    struct flujo **t = calloc(m + 1, sizeof *t);
    if (t) {
      for (uint32_t i = 0; i <= u->mascara; i++)
        for (struct flujo *f = u->tabla[i], *s; f; f = s) { s = f->hsig; f->hsig = t[f->num & m]; t[f->num & m] = f; }
      if (u->tabla != u->base) free(u->tabla);
      u->tabla = t;
      u->mascara = m;
    }
  }
  struct flujo *f = calloc(1, sizeof *f);
  if (!f) return NULL;
  f->u = u;
  f->num = num;
  if (v6) {
    f->d.v6.sin6_family = AF_INET6;
    memcpy(&f->d.v6.sin6_addr, dir, 16);
    memcpy(&f->d.v6.sin6_port, dir + 16, 2);
    f->dl = sizeof f->d.v6;
  } else {
    f->d.v4.sin_family = AF_INET;
    memcpy(&f->d.v4.sin_addr, dir, 4);
    memcpy(&f->d.v4.sin_port, dir + 4, 2);
    f->dl = sizeof f->d.v4;
  }
  f->corto = (v6 ? f->d.v6.sin6_port : f->d.v4.sin_port) == htons(53);
  if ((marcas & GW_DNS) && !servidor_dns(&f->d.v4)) { f->dl = sizeof f->d.v4; f->corto = 1; }
  f->cab[2] = (uint8_t)(v6 ? GW_IPV6 : 0);
  f->cab[3] = (uint8_t)num;
  f->cab[4] = (uint8_t)(num >> 8);
  memcpy(f->cab + 5, dir, v6 ? 18 : 6);
  f->ncab = v6 ? 23 : 11;
  int fd = socket(f->d.s.sa_family, SOCK_DGRAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
  f->f = (struct fuente){.al = ev_flujo, .fd = fd};
  if (fd < 0 || vigilar(&f->f, EPOLLIN | EPOLLET)) { fuente_cerrar(&f->f); free(f); return NULL; }
  if (bufer_flujo) opcion(fd, SOL_SOCKET, SO_RCVBUF, bufer_flujo);
  opcion(fd, IPPROTO_UDP, UDP_GRO, 1);
  f->uso = ahora;
  f->hsig = u->tabla[num & u->mascara];
  u->tabla[num & u->mascara] = f;
  u->n++;
  n_flujos++;
  uso_poner(f);
  plazo_poner(&f->vida, f->corto ? &q_corto : &q_flujo, flujo_vence);
  return f;
}

static void paquete(struct usuario *u, const char *p, size_t n) {      /* del cliente a Internet */
  if (n < 3) return;
  uint8_t marcas = (uint8_t)p[0];
  uint16_t num = (uint16_t)((uint8_t)p[1] | (uint8_t)p[2] << 8);
  if (marcas & GW_KEEPALIVE) return;
  size_t dir = marcas & GW_IPV6 ? 18 : 6;
  if (n < 3 + dir) return;
  struct flujo *f = u->tabla[num & u->mascara];
  while (f && f->num != num) f = f->hsig;
  if (f && ((marcas & GW_NUEVA) || f->ncab != 5 + dir || memcmp(f->cab + 5, p + 3, dir))) {
    if (tanda.f == f) tanda_mandar();
    flujo_cerrar(f);
    f = NULL;
  }
  if (tanda.n && (tanda.f != f || tanda.n == (int)N(tanda.m))) tanda_mandar();
  if (!f && !(f = flujo_abrir(u, num, marcas, p + 3))) return;
  usar(f);
  tanda.f = f;
  tanda.v[tanda.n] = (struct iovec){(void *)(uintptr_t)(p + 3 + dir), n - 3 - dir};
  tanda.m[tanda.n].msg_hdr = (struct msghdr){.msg_name = &f->d, .msg_namelen = f->dl, .msg_iov = &tanda.v[tanda.n], .msg_iovlen = 1};
  tanda.n++;
}

static void gw_vigilar(struct usuario *u) {
  if (vigilar(&u->f, u->sal.n ? EPOLLIN | EPOLLOUT : EPOLLIN)) usuario_cerrar(u);
}
static void ev_usuario(struct fuente *f, uint32_t ev) {
  struct usuario *u = de(f, struct usuario, f);
  if (u->sal.n && (ev & EPOLLOUT)) {
    if (soltar(&u->sal, u->f.fd)) { usuario_cerrar(u); return; }
    if (!u->sal.n) { gw_vigilar(u); gw_pendiente(u); }
  }
  if (!(ev & (EPOLLIN | EPOLLERR | EPOLLHUP)) || u->muerto) return;
  size_t k = u->nresto, o = 0;
  if (k) memcpy(bufer, u->resto, k);
  ssize_t r = recv(u->f.fd, bufer + k, 65536, 0);
  if (r < 0 && (errno == EAGAIN || errno == EINTR)) return;
  if (r <= 0) { usuario_cerrar(u); return; }
  k += (size_t)r;
  plazo_poner(&u->vida, &q_usuario, usuario_vence);
  while (k - o >= 2) {
    size_t l = (uint8_t)bufer[o] | (size_t)(uint8_t)bufer[o + 1] << 8;
    if (k - o - 2 < l) break;
    paquete(u, bufer + o + 2, l);
    o += 2 + l;
  }
  if (tanda.n) tanda_mandar();
  if (k - o != u->nresto) {
    free(u->resto);
    u->resto = k > o ? malloc(k - o) : NULL;
    if (k > o && !u->resto) { usuario_cerrar(u); return; }
  }
  u->nresto = (uint32_t)(k - o);
  if (u->nresto) memcpy(u->resto, bufer + o, u->nresto);
}

/* De Internet al cliente: un turno por conversacion hasta llenar una escritura */
static void servir(struct usuario *u) {
  static struct iovec v[1024];
  static uint8_t cabs[1024][24];
  size_t usado = 0, total = 0;
  int nv = 0, nc = 0;
  if (u->sal.n) return;                           /* no cabe mas: se sigue cuando avise EPOLLOUT */
  while (u->listos && usado + 65536 + 64 <= sizeof bufer && nv < (int)N(v) - 200 && total < 131072) {
    struct flujo *f = u->listos;
    union { char b[CMSG_SPACE(sizeof(int))]; struct cmsghdr alinear; } c;
    struct iovec io = {bufer + usado + f->ncab, 65535};
    struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1, .msg_control = c.b, .msg_controllen = sizeof c.b};
    ssize_t r = recvmsg(f->f.fd, &m, MSG_DONTWAIT);
    if (r < 0) {
      if (errno == EAGAIN) listo_quitar(f);
      continue;                                   /* otro error (un ICMP): ya no esta en la cola */
    }
    u->listos = f->rsig;                          /* le toca a la siguiente */
    f->servido = ahora;
    usar(f);
    size_t trozo = (size_t)r, hecho = 0;
    for (struct cmsghdr *k = CMSG_FIRSTHDR(&m); k; k = CMSG_NXTHDR(&m, k))
      if (k->cmsg_level == IPPROTO_UDP && k->cmsg_type == UDP_GRO) {
        int g;
        memcpy(&g, CMSG_DATA(k), sizeof g);
        if (g > 0) trozo = (size_t)g;
      }
    char *cab = bufer + usado;                    /* la primera cabecera va pegada a sus datos */
    do {
      size_t l = (size_t)r - hecho < trozo ? (size_t)r - hecho : trozo, w = l + f->ncab - 2;
      memcpy(cab, f->cab, f->ncab);
      cab[0] = (char)w;
      cab[1] = (char)(w >> 8);
      if (nv && (char *)v[nv - 1].iov_base + v[nv - 1].iov_len == cab) v[nv - 1].iov_len += f->ncab;
      else v[nv++] = (struct iovec){cab, f->ncab};
      if ((char *)v[nv - 1].iov_base + v[nv - 1].iov_len == (char *)io.iov_base + hecho) v[nv - 1].iov_len += l;
      else v[nv++] = (struct iovec){(char *)io.iov_base + hecho, l};
      hecho += l;
      total += l + f->ncab;
      cab = (char *)cabs[nc++];
    } while (hecho < (size_t)r);
    usado += f->ncab + (size_t)r;
  }
  if (nv) {
    struct msghdr m = {.msg_iov = v, .msg_iovlen = (size_t)nv};
    ssize_t w = sendmsg(u->f.fd, &m, MSG_NOSIGNAL | MSG_DONTWAIT);
    if (w < 0) {
      if (errno != EAGAIN && errno != EINTR) { usuario_cerrar(u); return; }
      w = 0;
    }
    if ((size_t)w < total) {                      /* a medias: se guarda el final (un paquete no se puede cortar) */
      char *g = malloc(total - (size_t)w);
      if (!g) { usuario_cerrar(u); return; }
      size_t salta = (size_t)w, k = 0;
      for (int i = 0; i < nv; i++) {
        if (salta >= v[i].iov_len) { salta -= v[i].iov_len; continue; }
        memcpy(g + k, (char *)v[i].iov_base + salta, v[i].iov_len - salta);
        k += v[i].iov_len - salta;
        salta = 0;
      }
      u->sal = (struct salida){g, (uint32_t)k, 0};
      gw_vigilar(u);
      return;
    }
  }
  if (u->listos) { gw_pendiente(u); espera_ya = 1; }      /* queda mas: despues de atender a los demas */
}
static void udpgw_vuelta(void) {
  struct usuario *u = pendientes;
  pendientes = NULL;
  while (u) {
    struct usuario *s = u->psig;
    u->pend = 0;
    if (u->muerto) tirar(u); else servir(u);
    u = s;
  }
}

static void ev_acepta_gw(struct fuente *f, uint32_t ev) {
  (void)ev;
  for (int i = 0; i < 256; i++) {
    int fd = accept4(f->fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
    if (fd < 0) {
      if (errno == EINTR || errno == ECONNABORTED) continue;
      if (errno != EAGAIN && !retirado) { vigilar(f, 0); plazo_poner(&p_aceptar, &q_aceptar, vence_aceptar); }
      return;
    }
    struct usuario *u = calloc(1, sizeof *u);
    if (!u) { close(fd); continue; }
    u->tabla = u->base;
    u->mascara = GW_LISTAS - 1;
    u->f = (struct fuente){.al = ev_usuario, .fd = fd};
    n_usuarios++;
    plazo_poner(&u->vida, &q_usuario, usuario_vence);
    gw_vigilar(u);
  }
}
static int udpgw_quedan(void) { return n_usuarios > 0; }
static void udpgw_empezar(struct grupo *g) {
  long a = 32768, b = 60999, ram = sysconf(_SC_PHYS_PAGES) / 1024 * (sysconf(_SC_PAGESIZE) / 1024);       /* MB */
  FILE *r = fopen("/proc/sys/net/ipv4/ip_local_port_range", "re");
  if (r) { if (fscanf(r, "%ld %ld", &a, &b) != 2 || b <= a) { a = 32768; b = 60999; } fclose(r); }
  tope_flujos = (b - a + 1) * 4 / 5;                      /* mas llenos, encontrar uno libre empieza a costar */
  if (tope_flujos > ram * 40) tope_flujos = ram * 40;     /* unos 5 KB cada una: como mucho una quinta parte de la RAM */
  tope_flujos = tope_flujos / n_grupos + 1;
  int fd = socket(AF_INET, SOCK_DGRAM | SOCK_CLOEXEC, 0), v = 0;
  socklen_t l = sizeof v;
  if (fd >= 0 && !getsockopt(fd, SOL_SOCKET, SO_RCVBUF, &v, &l) && v < 524288) bufer_flujo = 262144;     /* rafagas de una descarga */
  if (fd >= 0) close(fd);
  cola_nueva(&q_usuario, 90000);        /* los clientes mandan una senal cada 10 s; un corte de cobertura no pierde las conversaciones */
  cola_nueva(&q_flujo, 240000);         /* conversacion sin trafico (el NAT del VPS tampoco la recuerda mas de 3 minutos) */
  cola_nueva(&q_corto, 15000);          /* consultas DNS */
  cola_nueva(&q_aceptar, 200);
  for (int i = 0; i < g->n; i++) {
    g->f[i].al = ev_acepta_gw;
    vigilar(&g->f[i], EPOLLIN);
  }
}

static int modo_udpgw(int argc, char **argv) {
  const char *l = "127.0.0.1:7300", *h;
  size_t hn;
  int w = 0;
  for (int i = 2; i + 1 < argc; i += 2) {
    const char *a = argv[i], *v = argv[i + 1];
    if (!strcmp(a, "-l")) l = v;
    else if (!strcmp(a, "-n")) yo = v;
    else if (!strcmp(a, "-w")) w = atoi(v);
    else if (!strcmp(a, "--flujos")) max_flujos = (uint32_t)atoi(v);
    else { anotar("opcion desconocida: %s", a); return 2; }
  }
  int p = partir_destino(l, strlen(l), &h, &hn);
  char host[64];
  snprintf(host, sizeof host, "%.*s", (int)hn, h);
  if (!p || max_flujos < 1 || max_flujos > 65536) { anotar("uso: vps-motor udpgw -l IP:PUERTO [--flujos N]"); return 2; }
  preparar_proceso();
  crear_grupos(w > 0 ? (w > 64 ? 64 : w) : nucleos());
  if (abrir_puerto(host, p, strchr(host, ':') ? AF_INET6 : AF_INET, 4096)) {
    anotar("no se pudo escuchar en %s: %s", l, strerror(errno));
    return 1;
  }
  for (int g = 0; g < n_grupos; g++)
    for (int i = 0; i < grupos[g].n; i++) {       /* cola corta hacia el cliente: lo heredan las conexiones aceptadas */
      opcion(grupos[g].f[i].fd, SOL_SOCKET, SO_SNDBUF, 131072);
      opcion(grupos[g].f[i].fd, IPPROTO_TCP, TCP_NOTSENT_LOWAT, 32768);
    }
  anotar("UDPGW en %s (procesos: %d, hasta %u conversaciones por cliente)", l, n_grupos, max_flujos);
  trabajo_empezar = udpgw_empezar;
  trabajo_vuelta = udpgw_vuelta;
  trabajo_quedan = udpgw_quedan;
  return dirigir();
}

/* ------------------------------ SHA-256 (VEIL) ------------------------------
 * Con las instrucciones SHA del procesador si las tiene; si no, de a 8 bloques con AVX2; si no, en C normal. */
static const uint32_t K256[64] __attribute__((aligned(64))) = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be,
    0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa,
    0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85,
    0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f,
    0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};
static const uint32_t H256[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
#define ROR(x, n) ((x) >> (n) | (x) << (32 - (n)))
static uint32_t be32(const void *p) { uint32_t v; memcpy(&v, p, 4); return ntohl(v); }
static void pon32(void *p, uint32_t v) { v = htonl(v); memcpy(p, &v, 4); }

static void bloques_c(uint32_t h[8], const uint8_t *p, size_t n) {
  for (; n; n--, p += 64) {
    uint32_t w[16], s[8];
    for (int i = 0; i < 16; i++) w[i] = be32(p + 4 * i);
    memcpy(s, h, 32);
    for (int i = 0; i < 64; i++) {
      if (i > 15) {
        uint32_t a = w[(i + 1) & 15], b = w[(i + 14) & 15];
        w[i & 15] += (ROR(a, 7) ^ ROR(a, 18) ^ a >> 3) + w[(i + 9) & 15] + (ROR(b, 17) ^ ROR(b, 19) ^ b >> 10);
      }
#define V(x) s[((x) - i) & 7]
      uint32_t e = V(4), a = V(0), t = V(7) + (ROR(e, 6) ^ ROR(e, 11) ^ ROR(e, 25)) + (V(6) ^ (e & (V(5) ^ V(6)))) + K256[i] + w[i & 15];
      V(3) += t;
      V(7) = t + (ROR(a, 2) ^ ROR(a, 13) ^ ROR(a, 22)) + ((a & V(1)) | (V(2) & (a | V(1))));
#undef V
    }
    for (int i = 0; i < 8; i++) h[i] += s[i];
  }
}
/* Flujo de cifrado: bloque i = SHA256(ek | nonce | i), siempre un unico bloque de SHA-256; salen k seguidos en o */
static void flujo_c(const uint32_t m[16], uint32_t i, size_t k, uint8_t *o, void (*f)(uint32_t *, const uint8_t *, size_t)) {
  uint8_t b[64];
  for (int j = 0; j < 16; j++) pon32(b + 4 * j, m[j]);
  for (; k; k--, i++, o += 32) {
    uint32_t h[8];
    pon32(b + 40, i);
    memcpy(h, H256, 32);
    f(h, b, 1);
    for (int j = 0; j < 8; j++) pon32(o + 4 * j, h[j]);
  }
}
static void (*bloques)(uint32_t h[8], const uint8_t *p, size_t n) = bloques_c;
#ifdef CON_TLS
static void bloques_ssl(uint32_t h[8], const uint8_t *p, size_t n) {      /* el ensamblador de OpenSSL: el doble de rapido que C */
  SHA256_CTX c;
  if (!n) return;
  SHA256_Init(&c);
  for (int i = 0; i < 8; i++) c.h[i] = h[i];
  SHA256_Update(&c, p, 64 * n);
  for (int i = 0; i < 8; i++) h[i] = (uint32_t)c.h[i];
}
#else
#define bloques_ssl bloques_c
#endif
static int de_a_ocho;                   /* 1: sin instrucciones SHA pero con AVX2 */

#if defined(__x86_64__)
#include <cpuid.h>
#include <immintrin.h>
__attribute__((target("sha,sse4.1,ssse3"))) static void bloques_ni(uint32_t h[8], const uint8_t *p, size_t n) {
  const __m128i orden = _mm_set_epi64x(0x0c0d0e0f08090a0bull, 0x0405060700010203ull);
  __m128i t = _mm_shuffle_epi32(_mm_loadu_si128((const __m128i *)h), 0xB1);
  __m128i b = _mm_shuffle_epi32(_mm_loadu_si128((const __m128i *)(h + 4)), 0x1B);
  __m128i a = _mm_alignr_epi8(t, b, 8);
  b = _mm_blend_epi16(b, t, 0xF0);
  for (; n; n--, p += 64) {
    __m128i a0 = a, b0 = b, w[4];
    for (int i = 0; i < 4; i++) w[i] = _mm_shuffle_epi8(_mm_loadu_si128((const __m128i *)(p + 16 * i)), orden);
    for (int i = 0; i < 16; i++) {
      if (i > 3) {
        __m128i x = _mm_add_epi32(_mm_sha256msg1_epu32(w[i & 3], w[(i + 1) & 3]), _mm_alignr_epi8(w[(i + 3) & 3], w[(i + 2) & 3], 4));
        w[i & 3] = _mm_sha256msg2_epu32(x, w[(i + 3) & 3]);
      }
      __m128i k = _mm_add_epi32(w[i & 3], _mm_load_si128((const __m128i *)(K256 + 4 * i)));
      b = _mm_sha256rnds2_epu32(b, a, k);
      a = _mm_sha256rnds2_epu32(a, b, _mm_shuffle_epi32(k, 0x0E));
    }
    a = _mm_add_epi32(a, a0);
    b = _mm_add_epi32(b, b0);
  }
  t = _mm_shuffle_epi32(a, 0x1B);
  b = _mm_shuffle_epi32(b, 0xB1);
  _mm_storeu_si128((__m128i *)h, _mm_blend_epi16(t, b, 0xF0));
  _mm_storeu_si128((__m128i *)(h + 4), _mm_alignr_epi8(b, t, 8));
}
/* Dos bloques del flujo a la vez: la unidad SHA del procesador admite una operacion nueva antes de terminar la anterior */
__attribute__((target("sha,sse4.1,ssse3"))) static void flujo_ni(const uint32_t m[16], uint32_t i0, uint8_t *o) {
  const __m128i orden = _mm_set_epi64x(0x0c0d0e0f08090a0bull, 0x0405060700010203ull);
  const __m128i a0 = _mm_set_epi32((int)H256[0], (int)H256[1], (int)H256[4], (int)H256[5]);
  const __m128i b0 = _mm_set_epi32((int)H256[2], (int)H256[3], (int)H256[6], (int)H256[7]);
  __m128i a = a0, b = b0, c = a0, d = b0, w[4], x[4];
  for (int i = 0; i < 4; i++) w[i] = x[i] = _mm_loadu_si128((const __m128i *)(m + 4 * i));
  w[2] = _mm_insert_epi32(w[2], (int)i0, 2);
  x[2] = _mm_insert_epi32(x[2], (int)i0 + 1, 2);
  for (int i = 0; i < 16; i++) {
    if (i > 3) {
      __m128i y = _mm_add_epi32(_mm_sha256msg1_epu32(w[i & 3], w[(i + 1) & 3]), _mm_alignr_epi8(w[(i + 3) & 3], w[(i + 2) & 3], 4));
      __m128i z = _mm_add_epi32(_mm_sha256msg1_epu32(x[i & 3], x[(i + 1) & 3]), _mm_alignr_epi8(x[(i + 3) & 3], x[(i + 2) & 3], 4));
      w[i & 3] = _mm_sha256msg2_epu32(y, w[(i + 3) & 3]);
      x[i & 3] = _mm_sha256msg2_epu32(z, x[(i + 3) & 3]);
    }
    __m128i k = _mm_load_si128((const __m128i *)(K256 + 4 * i)), y = _mm_add_epi32(w[i & 3], k), z = _mm_add_epi32(x[i & 3], k);
    b = _mm_sha256rnds2_epu32(b, a, y);
    d = _mm_sha256rnds2_epu32(d, c, z);
    a = _mm_sha256rnds2_epu32(a, b, _mm_shuffle_epi32(y, 0x0E));
    c = _mm_sha256rnds2_epu32(c, d, _mm_shuffle_epi32(z, 0x0E));
  }
  for (int i = 0; i < 2; i++) {
    __m128i t = _mm_shuffle_epi32(_mm_add_epi32(i ? c : a, a0), 0x1B), u = _mm_shuffle_epi32(_mm_add_epi32(i ? d : b, b0), 0xB1);
    _mm_storeu_si128((__m128i *)(o + 32 * i), _mm_shuffle_epi8(_mm_blend_epi16(t, u, 0xF0), orden));
    _mm_storeu_si128((__m128i *)(o + 32 * i + 16), _mm_shuffle_epi8(_mm_alignr_epi8(u, t, 8), orden));
  }
}
#define R8(x, n) _mm256_or_si256(_mm256_srli_epi32(x, n), _mm256_slli_epi32(x, 32 - (n)))
#define X8(a, b, c) _mm256_xor_si256(_mm256_xor_si256(a, b), c)
#define S8(a, b) _mm256_add_epi32(a, b)
__attribute__((target("avx2"))) static void flujo_avx2(const uint32_t m[16], uint32_t i0, uint8_t *o) {      /* 8 bloques a la vez */
  __m256i w[16], s[8];
  for (int i = 0; i < 16; i++) w[i] = _mm256_set1_epi32((int)m[i]);
  w[10] = S8(_mm256_set1_epi32((int)i0), _mm256_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7));
  for (int i = 0; i < 8; i++) s[i] = _mm256_set1_epi32((int)H256[i]);
  for (int i = 0; i < 64; i++) {
    if (i > 15) {
      __m256i a = w[(i + 1) & 15], b = w[(i + 14) & 15];
      w[i & 15] = S8(S8(w[i & 15], w[(i + 9) & 15]), S8(X8(R8(a, 7), R8(a, 18), _mm256_srli_epi32(a, 3)), X8(R8(b, 17), R8(b, 19), _mm256_srli_epi32(b, 10))));
    }
#define V(x) s[((x) - i) & 7]
    __m256i e = V(4), a = V(0), c = _mm256_xor_si256(V(6), _mm256_and_si256(e, _mm256_xor_si256(V(5), V(6))));
    __m256i t = S8(S8(S8(V(7), X8(R8(e, 6), R8(e, 11), R8(e, 25))), S8(c, w[i & 15])), _mm256_set1_epi32((int)K256[i]));
    __m256i j = _mm256_or_si256(_mm256_and_si256(a, V(1)), _mm256_and_si256(V(2), _mm256_or_si256(a, V(1))));
    V(3) = S8(V(3), t);
    V(7) = S8(t, S8(X8(R8(a, 2), R8(a, 13), R8(a, 22)), j));
#undef V
  }
  uint32_t r[8][8] __attribute__((aligned(32)));
  for (int i = 0; i < 8; i++) _mm256_store_si256((__m256i *)r[i], S8(s[i], _mm256_set1_epi32((int)H256[i])));
  for (int b = 0; b < 8; b++)
    for (int i = 0; i < 8; i++) pon32(o + 32 * b + 4 * i, r[i][b]);
}
static void sha_elegir(void) {
  unsigned a, b, c, d;
  __builtin_cpu_init();
  if (__get_cpuid_count(7, 0, &a, &b, &c, &d) && (b >> 29 & 1) && __builtin_cpu_supports("sse4.1")) bloques = bloques_ni;
  else { bloques = bloques_ssl; de_a_ocho = __builtin_cpu_supports("avx2") != 0; }
}
#elif defined(__aarch64__)
#include <arm_neon.h>
#include <sys/auxv.h>
#ifndef HWCAP_SHA2
#define HWCAP_SHA2 (1 << 6)
#endif
#ifdef __clang__
__attribute__((target("sha2")))
#else
__attribute__((target("+crypto")))
#endif
static void bloques_ni(uint32_t h[8], const uint8_t *p, size_t n) {
  uint32x4_t a = vld1q_u32(h), e = vld1q_u32(h + 4);
  for (; n; n--, p += 64) {
    uint32x4_t a0 = a, e0 = e, w[4];
    for (int i = 0; i < 4; i++) w[i] = vreinterpretq_u32_u8(vrev32q_u8(vld1q_u8(p + 16 * i)));
    for (int i = 0; i < 16; i++) {
      if (i > 3) w[i & 3] = vsha256su1q_u32(vsha256su0q_u32(w[i & 3], w[(i + 1) & 3]), w[(i + 2) & 3], w[(i + 3) & 3]);
      uint32x4_t k = vaddq_u32(w[i & 3], vld1q_u32(K256 + 4 * i)), x = a;
      a = vsha256hq_u32(a, e, k);
      e = vsha256h2q_u32(e, x, k);
    }
    a = vaddq_u32(a, a0);
    e = vaddq_u32(e, e0);
  }
  vst1q_u32(h, a);
  vst1q_u32(h + 4, e);
}
static void sha_elegir(void) { bloques = getauxval(AT_HWCAP) & HWCAP_SHA2 ? bloques_ni : bloques_ssl; }
#else
static void sha_elegir(void) { bloques = bloques_ssl; }
#endif

/* SHA-256 a partir de un estado que ya consumio "previos" bytes (multiplo de 64) */
static void sha256_fin(const uint32_t h0[8], size_t previos, const uint8_t *p, size_t n, uint8_t out[32]) {
  uint32_t h[8];
  uint8_t b[128] = {0};
  size_t k = n / 64, r = n % 64, l = r < 56 ? 64 : 128;
  uint64_t bits = (uint64_t)(previos + n) * 8;
  memcpy(h, h0, 32);
  bloques(h, p, k);
  memcpy(b, p + 64 * k, r);
  b[r] = 0x80;
  pon32(b + l - 8, (uint32_t)(bits >> 32));
  pon32(b + l - 4, (uint32_t)bits);
  bloques(h, b, l / 64);
  for (int i = 0; i < 8; i++) pon32(out + 4 * i, h[i]);
}

/* ------------------------------ VEIL ------------------------------
 * Formato (el de vps-veil.py y Tunelo): nonce(8) | cifrado[ sesion(4) | largo(2) | datos | relleno ] | etiqueta(4) */
#define VEIL_NONCE 8
#define VEIL_CAB (VEIL_NONCE + 6)
#define VEIL_EXTRA (VEIL_CAB + 4)
#define VEIL_LOTE 32                    /* datagramas por llamada */
#define VEIL_HUECO 4096                 /* lugar de cada uno en bufer */
static struct { uint32_t flujo[16], dentro[8], fuera[8]; } vk;     /* clave preparada: plantilla del flujo y HMAC a medio hacer */

static void veil_clave(const uint8_t *k, size_t n) {
  uint8_t b[128], ek[32], mk[32], p[64];
  if (n > 64) n = 64;
  memcpy(b, "tunelo-veil-enc", 15);
  memcpy(b + 15, k, n);
  sha256_fin(H256, 0, b, 15 + n, ek);
  memcpy(b, "tunelo-veil-mac", 15);
  sha256_fin(H256, 0, b, 15 + n, mk);
  memset(&vk, 0, sizeof vk);
  for (int i = 0; i < 8; i++) vk.flujo[i] = be32(ek + 4 * i);
  vk.flujo[11] = 0x80000000;
  vk.flujo[15] = 44 * 8;
  for (int i = 0; i < 64; i++) p[i] = (uint8_t)(0x36 ^ (i < 32 ? mk[i] : 0));
  memcpy(vk.dentro, H256, 32);
  bloques(vk.dentro, p, 1);
  for (int i = 0; i < 64; i++) p[i] ^= 0x36 ^ 0x5c;
  memcpy(vk.fuera, H256, 32);
  bloques(vk.fuera, p, 1);
}
static void veil_xor(const uint8_t *nonce, uint8_t *d, size_t n) {
  uint32_t m[16];
  uint8_t f[256];
  memcpy(m, vk.flujo, sizeof m);
  m[8] = be32(nonce);
  m[9] = be32(nonce + 4);
  for (uint32_t i = 0; n;) {
    size_t t = n < sizeof f ? n : sizeof f, k = (t + 31) / 32;
#if defined(__x86_64__)
    if (de_a_ocho && k > 2) flujo_avx2(m, i, f);
    else if (bloques == bloques_ni) for (size_t j = 0; j < k; j += 2) flujo_ni(m, i + (uint32_t)j, f + 32 * j);
    else
#endif
      flujo_c(m, i, k, f, bloques);
    size_t j = 0;
    for (; j + 8 <= t; j += 8) {
      uint64_t a, b;
      memcpy(&a, d + j, 8);
      memcpy(&b, f + j, 8);
      a ^= b;
      memcpy(d + j, &a, 8);
    }
    for (; j < t; j++) d[j] ^= f[j];
    d += t;
    n -= t;
    i += (uint32_t)k;
  }
}
static uint32_t veil_etiqueta(const uint8_t *p, size_t n) {
  uint8_t d[32];
  sha256_fin(vk.dentro, 64, p, n, d);
  sha256_fin(vk.fuera, 64, d, 32, d);
  return be32(d);
}
static uint32_t azar32(void) {          /* del kernel, de a 4 KB */
  static uint8_t b[4096];
  static size_t o = sizeof b;
  if (o + 4 > sizeof b) {
    size_t k = 0;
    while (k < sizeof b) {
      ssize_t r = getrandom(b + k, sizeof b - k, 0);
      if (r > 0) k += (size_t)r;
      else if (errno != EINTR) _exit(3);
    }
    o = 0;
  }
  uint32_t v;
  memcpy(&v, b + o, 4);
  o += 4;
  return v;
}
/* p tiene los datos en p + VEIL_CAB; escribe lo demas alrededor y devuelve el largo total */
static size_t veil_sellar(uint8_t *p, uint32_t sesion, size_t n) {
  size_t base = n + VEIL_EXTRA, r = 0;
  if (base < 128) { r = 48 + azar32() % 113; r = r > base ? r - base : 0; }
  else if (base < 1200) r = azar32() % 16;
  pon32(p, azar32());
  pon32(p + 4, azar32());
  pon32(p + VEIL_NONCE, sesion);
  p[VEIL_NONCE + 4] = (uint8_t)(n >> 8);
  p[VEIL_NONCE + 5] = (uint8_t)n;
  memset(p + VEIL_CAB + n, 0, r);
  veil_xor(p, p + VEIL_NONCE, 6 + n + r);
  pon32(p + VEIL_CAB + n + r, veil_etiqueta(p, VEIL_CAB + n + r));
  return base + r;
}
static int veil_abrir(uint8_t *p, size_t n, uint32_t *sesion, size_t *largo) {      /* 1: es veil; datos en p + VEIL_CAB */
  if (n < VEIL_EXTRA || be32(p + n - 4) != veil_etiqueta(p, n - 4)) return 0;
  veil_xor(p, p + VEIL_NONCE, n - VEIL_NONCE - 4);
  *sesion = be32(p + VEIL_NONCE);
  *largo = (size_t)p[VEIL_NONCE + 4] << 8 | p[VEIL_NONCE + 5];
  return *largo <= n - VEIL_EXTRA;
}

/* Un cliente: de VEIL (se le conoce por su numero de sesion, aunque cambie de IP o de puerto) o ajeno (UDP Custom que cayo
 * en la ventana; se le conoce por su direccion y va tal cual a FALLBACK) */
struct cliente {
  struct fuente f;                      /* socket hacia OpenVPN o UDP Custom */
  struct plazo vida;
  struct cliente *hsig;
  struct sockaddr_in dir;
  uint64_t uso;
  uint32_t id;
  int puerta;                           /* socket de la ventana por el que se le contesta */
  uint8_t ajeno;
};
struct mesa { struct cliente *t[1024]; uint32_t n, max; };
static struct mesa sesiones = {.max = 4096}, ajenos = {.max = 2048};
static struct cola q_sesion, q_ajeno, q_cuenta;
static struct plazo p_cuenta;
static struct fuente *puertas;
static int n_puertas, sin_gso;
static struct sockaddr_in a_openvpn, a_ajenos;
static struct { uint64_t entra, sale, no_veil, nuevas, aj_entra, aj_sale, aj_nuevos; } cuenta;
static struct mmsghdr lote[VEIL_LOTE];
static struct iovec lote_v[VEIL_LOTE];
static struct sockaddr_in lote_d[VEIL_LOTE];
static const char *ayuda_fw;            /* FW_HELPER: repone la regla de iptables cada 20 s (lo hace el proceso principal, que es root) */

static uint32_t clave_dir(const struct sockaddr_in *d) { return (ntohl(d->sin_addr.s_addr) * 2654435761u) ^ d->sin_port; }
static struct cliente **cajon(struct mesa *m, uint32_t k) { return &m->t[(k ^ k >> 10 ^ k >> 20) & (N(m->t) - 1)]; }
static void cliente_cerrar(struct cliente *c) {
  struct mesa *m = c->ajeno ? &ajenos : &sesiones;
  struct cliente **p = cajon(m, c->id);
  while (*p != c) p = &(*p)->hsig;
  *p = c->hsig;
  m->n--;
  plazo_quitar(&c->vida);
  fuente_cerrar(&c->f);
  tirar(c);
}
static void cliente_vence(struct plazo *p) {
  struct cliente *c = de(p, struct cliente, vida);
  struct cola *q = c->ajeno ? &q_ajeno : &q_sesion;
  if (ahora - c->uso >= q->ms) cliente_cerrar(c); else plazo_poner(p, q, cliente_vence);
}
static void ev_vuelta(struct fuente *f, uint32_t ev);

static struct cliente *cliente_de(int ajeno, uint32_t id, const struct sockaddr_in *dir) {
  struct mesa *m = ajeno ? &ajenos : &sesiones;
  struct cliente *c = *cajon(m, id);
  while (c && (c->id != id || (ajeno && (c->dir.sin_port != dir->sin_port || c->dir.sin_addr.s_addr != dir->sin_addr.s_addr)))) c = c->hsig;
  if (c) return c;
  if (m->n >= m->max) {                 /* lleno: cede el sitio el mas callado, si lleva 30 s sin hablar (la basura de Internet no bloquea) */
    struct cliente *v = NULL;
    for (size_t i = 0; i < N(m->t); i++)
      for (struct cliente *x = m->t[i]; x; x = x->hsig)
        if (!v || x->uso < v->uso) v = x;
    if (!v || ahora - v->uso < 30000) return NULL;
    cliente_cerrar(v);
  }
  if (!(c = calloc(1, sizeof *c))) return NULL;
  int fd = socket(AF_INET, SOCK_DGRAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
  struct sockaddr_in *d = ajeno ? &a_ajenos : &a_openvpn;
  c->f = (struct fuente){.al = ev_vuelta, .fd = fd};
  if (fd < 0 || connect(fd, (void *)d, sizeof *d) || vigilar(&c->f, EPOLLIN)) { fuente_cerrar(&c->f); free(c); return NULL; }
  opcion(fd, SOL_SOCKET, SO_RCVBUF, 1 << 20);
  c->id = id;
  c->ajeno = (uint8_t)ajeno;
  c->hsig = *cajon(m, id);
  *cajon(m, id) = c;
  m->n++;
  if (ajeno) cuenta.aj_nuevos++; else cuenta.nuevas++;
  plazo_poner(&c->vida, ajeno ? &q_ajeno : &q_sesion, cliente_vence);
  return c;
}

static void lote_mandar(int fd, int n) {          /* los n primeros de "lote", ya preparados */
  for (int k = 0; k < n;) {
    int r = sendmmsg(fd, lote + k, (unsigned)(n - k), MSG_DONTWAIT | MSG_NOSIGNAL);
    if (r > 0) { k += r; continue; }
    if (errno == EINTR) continue;
    if (errno == EAGAIN || errno == ENOBUFS) return;
    k++;                                          /* ese no puede salir: sigue con los demas */
  }
}

static void ev_puerta(struct fuente *f, uint32_t ev) {     /* de Internet a OpenVPN (o a UDP Custom) */
  (void)ev;
  for (int i = 0; i < VEIL_LOTE; i++) {
    lote_v[i] = (struct iovec){bufer + i * VEIL_HUECO, VEIL_HUECO};
    lote[i].msg_hdr = (struct msghdr){.msg_name = &lote_d[i], .msg_namelen = sizeof lote_d[i], .msg_iov = &lote_v[i], .msg_iovlen = 1};
  }
  int n = recvmmsg(f->fd, lote, VEIL_LOTE, MSG_DONTWAIT, NULL), k = 0;
  struct cliente *antes = NULL;
  for (int i = 0; i < n; i++) {
    uint8_t *p = (uint8_t *)bufer + i * VEIL_HUECO;
    size_t l = lote[i].msg_len, largo = 0;
    struct sockaddr_in dir = lote_d[i];
    struct cliente *c;
    uint32_t id = 0;
    if (lote[i].msg_hdr.msg_flags & MSG_TRUNC) continue;
    int es = veil_abrir(p, l, &id, &largo);
    if (es) { cuenta.entra++; c = cliente_de(0, id, &dir); p += VEIL_CAB; l = largo; }
    else {
      cuenta.no_veil++;
      if (!a_ajenos.sin_port) continue;
      cuenta.aj_entra++;
      c = cliente_de(1, clave_dir(&dir), &dir);
    }
    if (!c) continue;
    c->dir = dir;
    c->puerta = f->fd;
    c->uso = ahora;
    if (es && !l) continue;
    if (k && antes != c) { lote_mandar(antes->f.fd, k); k = 0; }
    antes = c;
    lote_v[k] = (struct iovec){p, l};             /* k <= i: esa entrada ya se leyo */
    lote[k].msg_hdr = (struct msghdr){.msg_iov = &lote_v[k], .msg_iovlen = 1};
    k++;
  }
  if (k) lote_mandar(antes->f.fd, k);
}

static void ev_vuelta(struct fuente *f, uint32_t ev) {     /* de OpenVPN (o UDP Custom) al cliente */
  struct cliente *c = de(f, struct cliente, f);
  size_t cab = c->ajeno ? 0 : VEIL_CAB;
  (void)ev;
  for (int i = 0; i < VEIL_LOTE; i++) {
    lote_v[i] = (struct iovec){bufer + i * VEIL_HUECO + cab, VEIL_HUECO - (c->ajeno ? 0 : VEIL_EXTRA + 160)};
    lote[i].msg_hdr = (struct msghdr){.msg_iov = &lote_v[i], .msg_iovlen = 1};
  }
  int n = recvmmsg(f->fd, lote, VEIL_LOTE, MSG_DONTWAIT, NULL), k = 0;
  if (n <= 0) return;                             /* ECONNREFUSED: OpenVPN se esta reiniciando */
  for (int i = 0; i < n; i++) {
    uint8_t *p = (uint8_t *)bufer + i * VEIL_HUECO;
    size_t l = lote[i].msg_len;
    if (lote[i].msg_hdr.msg_flags & MSG_TRUNC) continue;
    if (!c->ajeno) l = veil_sellar(p, c->id, l);
    lote_v[k] = (struct iovec){p, l};
    lote[k].msg_hdr = (struct msghdr){.msg_name = &c->dir, .msg_namelen = sizeof c->dir, .msg_iov = &lote_v[k], .msg_iovlen = 1};
    k++;
  }
  if (c->ajeno) cuenta.aj_sale += (uint64_t)k; else cuenta.sale += (uint64_t)k;
  /* una descarga son muchos datagramas iguales al mismo cliente: el kernel los reparte de una sola vez (UDP_SEGMENT) */
  for (int i = 0; i < k;) {
    int j = i + 1;
    size_t t = lote_v[i].iov_len, total = t;
    while (!sin_gso && t >= 500 && t <= 1472 && j < k && lote_v[j].iov_len <= t && lote_v[j - 1].iov_len == t && total + lote_v[j].iov_len < 60000) total += lote_v[j++].iov_len;
    if (j - i > 1) {
      union { char b[CMSG_SPACE(sizeof(uint16_t))]; struct cmsghdr alinear; } u;
      struct msghdr m = {.msg_name = &c->dir, .msg_namelen = sizeof c->dir, .msg_iov = &lote_v[i], .msg_iovlen = (size_t)(j - i),
                         .msg_control = u.b, .msg_controllen = sizeof u.b};
      uint16_t seg = (uint16_t)t;
      memset(&u, 0, sizeof u);
      struct cmsghdr *x = CMSG_FIRSTHDR(&m);
      x->cmsg_level = IPPROTO_UDP;
      x->cmsg_type = UDP_SEGMENT;
      x->cmsg_len = CMSG_LEN(sizeof seg);
      memcpy(CMSG_DATA(x), &seg, sizeof seg);
      if (sendmsg(c->puerta, &m, MSG_DONTWAIT | MSG_NOSIGNAL) >= 0 || errno == EAGAIN || errno == ENOBUFS) { i = j; continue; }
      if (errno == EIO || errno == EINVAL || errno == ENOPROTOOPT || errno == EOPNOTSUPP) sin_gso = 1;     /* kernel o tarjeta sin eso */
    }
    for (; i < j; i++)
      if (sendmsg(c->puerta, &lote[i].msg_hdr, MSG_DONTWAIT | MSG_NOSIGNAL) < 0 && (errno == EAGAIN || errno == ENOBUFS)) return;
  }
}

static void veil_contar(struct plazo *p) {
  if (cuenta.entra || cuenta.sale || cuenta.no_veil) {
    anotar("sesiones=%u nuevas=%llu entrada=%llu salida=%llu no_veil=%llu", sesiones.n, (unsigned long long)cuenta.nuevas,
           (unsigned long long)cuenta.entra, (unsigned long long)cuenta.sale, (unsigned long long)cuenta.no_veil);
    if (a_ajenos.sin_port)
      anotar("UDP Custom por la ventana: clientes=%u nuevos=%llu entrada=%llu salida=%llu", ajenos.n, (unsigned long long)cuenta.aj_nuevos,
             (unsigned long long)cuenta.aj_entra, (unsigned long long)cuenta.aj_sale);
  }
  plazo_poner(p, &q_cuenta, veil_contar);
}
static void veil_empezar(struct grupo *g) {
  (void)g;
  cola_nueva(&q_sesion, 180000);
  cola_nueva(&q_ajeno, 300000);
  cola_nueva(&q_cuenta, 300000);
  plazo_poner(&p_cuenta, &q_cuenta, veil_contar);
  for (int i = 0; i < n_puertas; i++) {
    puertas[i].al = ev_puerta;
    vigilar(&puertas[i], EPOLLIN);
  }
}
static int veil_quedan(void) { return 0; }
static int veil_firewall(void) {        /* en el proceso principal: UDP Custom pone sus reglas delante si se reinicia */
  static uint64_t cuando;
  if (!ayuda_fw) return -1;
  if (ahora - cuando >= 20000) {
    cuando = ahora;
    if (!fork()) {
      senales_normales();
      int nulo = open("/dev/null", O_RDWR | O_CLOEXEC);
      dup2(nulo, 1);
      dup2(nulo, 2);
      execl(ayuda_fw, ayuda_fw, "up", (char *)NULL);
      _exit(127);
    }
  }
  return (int)(cuando + 20000 - ahora);
}
static int destino_udp(const char *v, struct sockaddr_in *d) {
  const char *h;
  size_t n;
  char ip[64];
  int p = partir_destino(v, strlen(v), &h, &n);
  snprintf(ip, sizeof ip, "%.*s", (int)n, n ? h : "");
  *d = (struct sockaddr_in){.sin_family = AF_INET, .sin_port = htons((uint16_t)p)};
  if (p && inet_pton(AF_INET, !strcmp(ip, "localhost") || !*ip ? "127.0.0.1" : ip, &d->sin_addr) == 1) return 0;
  d->sin_port = 0;
  return -1;
}
static int modo_veil(int argc, char **argv) {
  static char l[512], fw[256], ventana[32] = "6000-6063", bind_ip[64] = "0.0.0.0", up[64] = "127.0.0.1:1194", fb[64], clave[200];
  const char *conf = NULL;
  int fw_si = 0, lo = 0, hi = 0;
  yo = "veil";
  for (int i = 2; i + 1 < argc; i += 2) {
    if (!strcmp(argv[i], "--conf")) conf = argv[i + 1];
    else if (!strcmp(argv[i], "-n")) yo = argv[i + 1];
  }
  FILE *a = conf ? fopen(conf, "re") : NULL;
  if (!a) { anotar("no se pudo leer %s", conf ? conf : "(falta --conf ARCHIVO)"); return 2; }
  while (fgets(l, sizeof l, a)) {
    char *k = l, *v = strchr(l, '=');
    while (ES_BLANCO(*k)) k++;
    if (!v || *k == '#') continue;
    *v++ = 0;
    while (ES_BLANCO(*v)) v++;
    v[strcspn(v, " \t\r\n")] = 0;
#define LEE(nombre, donde) else if (!strcasecmp(k, nombre)) snprintf(donde, sizeof donde, "%s", v)
    if (!strcasecmp(k, "FW_KEEP")) fw_si = !strcmp(v, "1");
    LEE("KEY", clave); LEE("PORTS", ventana); LEE("BIND", bind_ip); LEE("UPSTREAM", up); LEE("FALLBACK", fb); LEE("FW_HELPER", fw);
#undef LEE
  }
  fclose(a);
  uint8_t k[64];
  size_t nk = 0;
  for (unsigned x; nk < sizeof k && sscanf(clave + 2 * nk, "%2x", &x) == 1 && clave[2 * nk + 1]; nk++) k[nk] = (uint8_t)x;
  int np = sscanf(ventana, "%d-%d", &lo, &hi);
  if (np == 1) hi = lo;
  if (np < 1 || lo < 1 || hi < lo || hi > 65535 || hi - lo > 1023 || !nk) { anotar("clave o ventana de puertos no valida en %s", conf); return 2; }
  if (destino_udp(up, &a_openvpn)) { anotar("UPSTREAM no valido: %s", up); return 2; }
  if (*fb && (destino_udp(fb, &a_ajenos) || (ntohs(a_ajenos.sin_port) >= lo && ntohs(a_ajenos.sin_port) <= hi))) {
    anotar("FALLBACK no valido o apunta a la propia ventana (%s): se ignora", fb);
    a_ajenos.sin_port = 0;
  }
  sha_elegir();
  veil_clave(k, nk);
  memset(clave, 0, sizeof clave);
  preparar_proceso();
  puertas = calloc((size_t)(hi - lo + 1), sizeof *puertas);
  if (!puertas) return 1;
  for (int p = lo; p <= hi; p++) {
    struct sockaddr_in d = {.sin_family = AF_INET, .sin_port = htons((uint16_t)p)};
    int fd = socket(AF_INET, SOCK_DGRAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0 || inet_pton(AF_INET, bind_ip, &d.sin_addr) != 1 || bind(fd, (void *)&d, sizeof d)) {
      anotar("no se pudo abrir el puerto %d/udp (%s); se omite", p, strerror(errno));
      if (fd >= 0) close(fd);
      continue;
    }
    opcion(fd, SOL_SOCKET, SO_RCVBUF, 1 << 20);
    opcion(fd, SOL_SOCKET, SO_SNDBUF, 1 << 20);
    puertas[n_puertas++].fd = fd;
  }
  if (!n_puertas) { anotar("ningun puerto de la ventana %s esta libre", ventana); return 2; }
  if (fw_si && *fw && !access(fw, X_OK)) { ayuda_fw = fw; principal_vuelta = veil_firewall; }
  anotar("escuchando %d puertos UDP (%s) -> %s", n_puertas, ventana, up);
  if (a_ajenos.sin_port) anotar("lo que no es veil se pasa a %s (UDP Custom)", fb);
  crear_grupos(1);
  trabajo_empezar = veil_empezar;
  trabajo_quedan = veil_quedan;
  return dirigir();
}

/* ------------------------------ Comprobaciones internas ------------------------------ */
static int mal_prueba(const char *q) {
  printf("FALLO: %s\n", q);
  return 1;
}
static int modo_prueba_interna(void) {
  int mal = 0;
  uint8_t r[20];
  char b[64], out[256];
  size_t ini, fin;
  uint32_t clave = 0;
  sha1("dGhlIHNhbXBsZSBub25jZQ==258EAFA5-E914-47DA-95CA-C5AB0DC85B11", 60, r);
  base64(r, 20, b);
  if (strcmp(b, "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=")) mal |= mal_prueba("SHA-1 o base64");
  if (crc32_de("123456789", 9) != 0xCBF43926) mal |= mal_prueba("CRC-32");
  static const struct { const char *t; int si; } P[] = {
      {"GET / HTTP/1.1\r\n", 1}, {"CF-RAY / HTTP/1.1\r\n", 1}, {"HTTP/2.0  200", 1}, {"\r\n\r\nPOST /x", 1}, {"SSH-2.0-x\r\n", 0},
      {"SS", 0}, {"", 0}, {"\x16\x03\x01", 0}, {"\5\1", 0}, {"  \tx y", 1}, {"   ", 0}, {"a\x01", 0}, {"BMOVE", 1}};
  for (size_t i = 0; i < N(P); i++)
    if (es_payload(P[i].t, strlen(P[i].t)) != P[i].si) mal |= mal_prueba(P[i].t);
  static const struct { const char *t; int ini, fin; } C[] = {
      {"a\r\n\r\nb", 1, 5}, {"a\n\nb", 1, 3}, {"a\r\nb: c\nSSH-2.0", 7, 8}, {"a\r\nb", -1, 0}, {"a\n\r\nb", 1, 4}, {"a\r\n\nb", 1, 4}};
  for (size_t i = 0; i < N(C); i++) {
    int h = fin_cabecera(C[i].t, strlen(C[i].t), 0, &ini, &fin);
    if (h != (C[i].ini >= 0) || (h && ((int)ini != C[i].ini || (int)fin != C[i].fin))) mal |= mal_prueba("fin de cabecera");
  }
  propio("127.0.0.1");
  p_defecto = 22;
  permitido[110] = 1;
  int p = 22;
  static const char T[] = "CONNECT 127.0.0.1:110 HTTP/1.1\r\nHost: x";
  size_t n = responder(T, sizeof T - 1, &p, &clave, out);
  if (p != 110 || n != 39 || memcmp(out, "HTTP/1.1 200", 12)) mal |= mal_prueba("CONNECT");
  p = 22;
  static const char U[] = "GET / HTTP/1.1\r\nX-Real-Host: 127.0.0.1:110\r\nCF-Connecting-IP: 9.9.9.9";
  responder(U, sizeof U - 1, &p, &clave, out);
  if (p != 110 || clave != crc32_de("9.9.9.9", 7) || memcmp(out, "HTTP/1.1 101", 12)) mal |= mal_prueba("X-Real-Host");
  if (destino_local("8.8.8.8:22", 10) || destino_local("127.0.0.1:25", 12)) mal |= mal_prueba("destino no permitido");
  /* SHA-256 y VEIL con cada implementacion que admita este procesador, contra el vector que comprueban vps-veil.py y Tunelo */
  static const uint8_t VEC[] = "\x00\x01\x02\x03\x04\x05\x06\x07\x8f\x2e\xe3\x1d\x6d\x67\x66\x71\x27\x1b\x3d\xac\xe9\x7a\x04\x6d\xba\x7b\x5f\x92\xdd\xf7";
  uint8_t k[16], d[32], w[2048], z[2048];
  for (int i = 0; i < 16; i++) k[i] = (uint8_t)i;
  for (int vez = 0; vez < 3; vez++) {
    if (vez == 0) { bloques = bloques_c; de_a_ocho = 0; }
    else if (vez == 1) sha_elegir();
#if defined(__x86_64__)
    else { if (!__builtin_cpu_supports("avx2")) break; bloques = bloques_ssl; de_a_ocho = 1; }
#else
    else break;
#endif
    sha256_fin(H256, 0, (const uint8_t *)"abc", 3, d);
    if (memcmp(d, "\xba\x78\x16\xbf\x8f\x01\xcf\xea", 8)) mal |= mal_prueba("SHA-256");
    veil_clave(k, 16);
    uint32_t id = 0;
    size_t largo = 0;
    memcpy(w, VEC, 30);
    if (!veil_abrir(w, 30, &id, &largo) || id != 0x01020304 || largo != 9 || memcmp(w + VEIL_CAB, "hola veil", 9)) mal |= mal_prueba("VEIL: vector conocido");
    for (size_t t = 0; t <= 1500; t += t < 70 ? 1 : 71) {
      for (size_t i = 0; i < t; i++) w[VEIL_CAB + i] = z[i] = (uint8_t)(i * 7 + t);
      size_t q = veil_sellar(w, 7, t);
      if (!veil_abrir(w, q, &id, &largo) || id != 7 || largo != t || memcmp(w + VEIL_CAB, z, t)) { mal |= mal_prueba("VEIL: ida y vuelta"); break; }
      q = veil_sellar(w, 7, t);
      w[q / 2] ^= 1;
      if (veil_abrir(w, q, &id, &largo)) { mal |= mal_prueba("VEIL: acepto un datagrama alterado"); break; }
    }
  }
  printf("prueba: %s\n", mal ? "FALLO" : "OK");
  return mal;
}

int main(int argc, char **argv) {
  const char *m = argc > 1 ? argv[1] : "";
  if (!strcmp(m, "proxy")) return modo_proxy(argc, argv);
  if (!strcmp(m, "udpgw")) return modo_udpgw(argc, argv);
  if (!strcmp(m, "veil")) return modo_veil(argc, argv);
  if (!strcmp(m, "prueba")) return modo_prueba_interna();
  if (!strcmp(m, "version")) {
    printf("vps-motor " VERSION_MOTOR
#ifdef CON_TLS
           " tls"
#endif
           "\n");
    return 0;
  }
  fputs("uso: vps-motor proxy|prueba|version ...\n", stderr);
  return 2;
}
#endif /* VIVERO */
CEOF
}

proxy_python() {   # 0 si algun proxy instalado usa el motor Python
  local k
  for k in ws socks wsepro ssl; do proto_installed "$k" && ! motor_use "$k" && return 0; done
  return 1
}

install_tools() {   # motor de proxy (WebSocket/SOCKS/SSL) y pruebas de conexion
  local t
  t=$(mktemp) || return 1
  cat > "$t" <<'PYEOF' || { rm -f "$t"; return 1; }
#!/usr/bin/env python3
"""vps-proxy: proxy de VPS PANEL para apps de tunel (HTTP Custom y similares).

Acepta en el mismo puerto:
  - SSH directo (el cliente habla primero o espera el banner del servidor)
  - payload HTTP / WebSocket de cualquier forma ("GET / HTTP/1.1 ...", "CF-RAY / HTTP/1.1 ...",
    "HTTP/2.0  200 ..."), con o sin linea vacia al final, incluso varios seguidos ([split]) o
    con el banner SSH en el mismo envio
  - CONNECT host:puerto (responde 200)
  - SOCKS5 sin autenticacion (con --socks)
y reenvia todo a un puerto local (SSH o Dropbear). Solo se llega a puertos de este VPS que
esten permitidos: no es un proxy abierto.

Rendimiento: tras el saludo los datos pasan de un socket al otro sin tareas intermedias; usa
uvloop si esta instalado (python3-uvloop) y reparte las conexiones entre varios procesos en
VPS con varios nucleos. Hacia el destino local sale desde 127.x.y.z (una direccion por
cliente) para que el limite de Dropbear de 5 inicios de sesion simultaneos por IP no se
aplique a todos los usuarios juntos.

Uso: vps-proxy.py -l ESCUCHA -t DESTINO [-a PUERTOS] [-s 101|200] [--self IPS] [--socks]
                  [-w PROCESOS] [--no-spread]
  -l   puerto (todas las interfaces, IPv4 e IPv6), IP:puerto o unix:/ruta/socket
  -t   puerto local por defecto (127.0.0.1)
  -a   otros puertos locales permitidos, separados por comas (CONNECT, X-Real-Host, SOCKS5)
  -s   respuesta a payloads sin Upgrade ni CONNECT: 101 (WebSocket) o 200
  -w   procesos de trabajo (0 = automatico segun nucleos y RAM)
  --self  IPs propias del VPS separadas por comas (CONNECT a la IP publica = local)
  --no-spread  sale siempre desde 127.0.0.1
"""
import argparse
import asyncio
import base64
import gc
import hashlib
import itertools
import os
import re
import signal
import socket
import struct
import sys
import time
import zlib

try:
    import uvloop                 # opcional: bastante menos CPU por conexion
except Exception:                 # sin el paquete (o roto) se usa asyncio
    uvloop = None

BUF = 65536
FIRST_WAIT = 3.0      # cliente SSH que espera el banner del servidor
NEXT_WAIT = 1.0       # despues de responder un payload, espera mas datos
HEAD_WAIT = 10.0      # tiempo maximo de espera de cada paso de SOCKS5
HANDSHAKE_MAX = 60.0  # tiempo total maximo del saludo (un cliente que gotea bytes no ocupa sitio)
MAX_ROUNDS = 8        # payloads seguidos que se aceptan en una conexion
MAX_HEAD = 65536
EARLY_MAX = 262144    # datos del cliente que se guardan mientras no hay destino (despues se pausa)
RETRY_WAITS = (0.0, 0.3, 1.0)   # reintentos hacia el destino local (SSH o Dropbear reiniciandose)
CONNECT_TIMEOUT = 8.0
SPREAD_TIMEOUT = 3.0  # primera prueba desde 127.x.y.z; si no funciona se usa 127.0.0.1
CLOSE_TIMEOUT = 120.0 # un cliente que dejo de recibir se corta pasado este tiempo
BACKLOG = 4096        # conexiones en espera de ser aceptadas (asyncio usa 100 si no se indica)
KEEP_IDLE, KEEP_INTVL, KEEP_CNT = 60, 30, 8   # keepalive TCP: mantiene el NAT movil; 5 min = muerto
BIND_NO_PORT = getattr(socket, "IP_BIND_ADDRESS_NO_PORT", 24)
GUID = b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
METHODS = (b"GET", b"POST", b"PUT", b"HEAD", b"CONNECT", b"OPTIONS", b"PATCH", b"DELETE",
           b"TRACE", b"PROPFIND", b"MOVE", b"COPY", b"LOCK", b"UNLOCK", b"MKCOL", b"ACL")

DEFAULT = 22
ALLOWED = set()
STATUS = 101
SOCKS = False
SELF = {"127.0.0.1", "localhost", "::1", "0.0.0.0", "::", "ip6-localhost"}
SPREAD = True         # salir hacia el destino desde 127.x.y.z
SPREAD_OK = False     # ya funciono al menos una vez en este proceso
SERIAL = itertools.count()


def log(msg):
    sys.stderr.write("vps-proxy: %s\n" % msg)
    sys.stderr.flush()


def local_target(host, port):
    """(127.0.0.1, puerto) si host es este VPS y el puerto esta permitido; si no, None."""
    host = host.strip().strip("[]").lower()
    if host in SELF and (port == DEFAULT or port in ALLOWED):
        return ("127.0.0.1", port)
    return None


def split_hostport(value):
    value = value.strip()
    if value.startswith("["):                         # [IPv6]:puerto
        h, _, rest = value[1:].partition("]")
        p = rest[1:] if rest.startswith(":") else ""
    else:
        h, sep, p = value.rpartition(":")
        if not sep or ":" in h:                       # sin puerto o IPv6 sin corchetes
            h, p = value, ""
    try:
        return h, int(p) if p else None
    except ValueError:
        return h, None


# Payload: toda primera linea de texto sin caracteres de control (GET, CF-RAY, BMOVE, "HTTP/2.0  200"...).
# Lo binario (TLS, SOCKS5...) y el banner SSH no lo son: siguen directo al SSH como siempre.
TEXT_LINE = re.compile(rb"[ \t]*[\x21-\x7e][\x20-\x7e\x80-\xff\t\r]*")
# Fin de la cabecera: linea vacia (CRLF o solo LF) o un banner SSH pegado al final del payload.
HEAD_END = re.compile(rb"\r?\n\r?\n|\n(?=SSH-)")
NL = re.compile(rb"\r?\n")


def is_http(data):
    head = data.lstrip(b"\r\n")[:2048]
    if not head or head.startswith(b"SSH-") or b"SSH-".startswith(head):
        return False                              # banner SSH (o su comienzo): va directo al SSH
    if any(head.startswith(m + b" ") for m in METHODS):
        return True
    first = head.partition(b"\n")[0].rstrip(b"\r")
    return TEXT_LINE.fullmatch(first) is not None


def pick_target(head, current):
    """Destino segun CONNECT o la cabecera X-Real-Host (solo puertos locales permitidos)."""
    lines = head.split(b"\r\n")
    first = lines[0].split()
    if len(first) >= 2 and first[0].upper() == b"CONNECT":
        h, p = split_hostport(first[1].decode("latin1"))
        if p is not None:
            t = local_target(h, p)
            if t:
                return t
    for line in lines[1:]:
        if line.lower().startswith(b"x-real-host:"):
            h, p = split_hostport(line.split(b":", 1)[1].decode("latin1"))
            if p is not None:
                t = local_target(h, p)
                if t:
                    return t
            break
    return current


def make_response(head):
    lines = head.split(b"\r\n")
    first = lines[0].split()
    if first and first[0].upper() == b"CONNECT":
        return b"HTTP/1.1 200 Connection established\r\n\r\n"
    hdr = {}
    for line in lines[1:]:
        k, sep, v = line.partition(b":")
        if sep:
            hdr[k.strip().lower()] = v.strip()
    if b"upgrade" in hdr or STATUS == 101:
        r = (b"HTTP/1.1 101 Switching Protocols\r\n"
             b"Upgrade: websocket\r\n"
             b"Connection: Upgrade\r\n")
        key = hdr.get(b"sec-websocket-key")
        if key:
            acc = base64.b64encode(hashlib.sha1(key + GUID).digest())
            r += b"Sec-WebSocket-Accept: " + acc + b"\r\n"
        return r + b"\r\n"
    return b"HTTP/1.1 200 Connection established\r\n\r\n"


# ------------------------------ Sockets ---------------------------------------
def tune(transport, client):
    sock = transport.get_extra_info("socket")
    if sock is None or sock.family == getattr(socket, "AF_UNIX", -1):
        return
    opts = [(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1), (socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)]
    if client and hasattr(socket, "TCP_KEEPIDLE"):
        opts += [(socket.IPPROTO_TCP, socket.TCP_KEEPIDLE, KEEP_IDLE),
                 (socket.IPPROTO_TCP, socket.TCP_KEEPINTVL, KEEP_INTVL),
                 (socket.IPPROTO_TCP, socket.TCP_KEEPCNT, KEEP_CNT)]
    for lvl, opt, val in opts:
        try:
            sock.setsockopt(lvl, opt, val)
        except OSError:
            pass


def pause(transport):
    try:
        if not transport.is_closing():
            transport.pause_reading()
    except Exception:
        pass


def resume(transport):
    try:
        if not transport.is_closing():
            transport.resume_reading()
    except Exception:
        pass


def finish(transport):
    """Cierra entregando lo pendiente; si el otro lado ya no recibe, lo corta mas tarde."""
    if transport is None or transport.is_closing():
        return
    try:
        transport.close()
        if transport.get_write_buffer_size():
            asyncio.get_event_loop().call_later(CLOSE_TIMEOUT, transport.abort)
    except Exception:
        pass


def source_for(peer):
    """Direccion 127.x.y.z de salida: la misma para cada IP de cliente; distinta si no se sabe (SSL)."""
    if isinstance(peer, tuple) and peer:
        key = str(peer[0]).encode()
    else:
        key = b"%d-%d" % (os.getpid(), next(SERIAL))
    h = zlib.crc32(key)
    return "127.%d.%d.%d" % (1 + h % 254, (h >> 8) % 256, 1 + (h >> 16) % 254)


# ------------------------------ Conexiones ------------------------------------
class Upstream(asyncio.Protocol):
    """Punta hacia SSH/Dropbear: lo que llega va directo al cliente."""

    def __init__(self, client):
        self.client = client
        self.transport = None
        self.adopted = False        # es la conexion que usa el cliente (no un intento descartado)
        self.dead = False

    def connection_made(self, transport):
        self.transport = transport
        tune(transport, False)

    def data_received(self, data):
        out = self.client.transport
        if not out.is_closing():
            out.write(data)

    def eof_received(self):
        return False

    def connection_lost(self, exc):
        self.dead = True
        if self.adopted:
            finish(self.client.transport)

    def pause_writing(self):        # el destino no da abasto: se deja de leer del cliente
        pause(self.client.transport)

    def resume_writing(self):
        resume(self.client.transport)


class Client(asyncio.Protocol):
    """Punta del cliente: primero el saludo (payload/SOCKS5) y despues reenvio directo."""

    def __init__(self, loop):
        self.loop = loop
        self.transport = None
        self.peer = None            # transporte hacia el destino
        self.relay = False
        self.buf = bytearray()
        self.held = False           # lectura pausada porque el saludo acumulo demasiado
        self.slow = False           # el cliente no da abasto (su cola de envio esta llena)
        self.eof = False
        self.lost = False
        self.exc = None
        self.waiter = None
        self.task = None

    def connection_made(self, transport):
        self.transport = transport
        tune(transport, True)
        self.task = self.loop.create_task(self.run())

    def wake(self):
        w = self.waiter
        if w is not None and not w.done():
            w.set_result(None)

    def data_received(self, data):
        if self.relay:
            if not self.peer.is_closing():
                self.peer.write(data)
            return
        self.buf += data
        if len(self.buf) >= EARLY_MAX and not self.held:
            self.held = True
            pause(self.transport)
        self.wake()

    def eof_received(self):
        self.eof = True
        self.wake()
        return not self.relay       # durante el saludo todavia se puede responder

    def connection_lost(self, exc):
        self.eof = self.lost = True
        self.exc = exc
        self.wake()
        finish(self.peer)

    def pause_writing(self):        # el cliente no da abasto: se deja de leer del destino
        self.slow = True
        if self.peer is not None:
            pause(self.peer)

    def resume_writing(self):
        self.slow = False
        if self.peer is not None:
            resume(self.peer)

    async def read(self, timeout):
        """Lo que haya llegado (hasta BUF); None si se agota el tiempo, b'' si el cliente cerro."""
        if not self.buf and not self.eof:
            self.waiter = self.loop.create_future()
            try:
                await asyncio.wait_for(self.waiter, timeout)
            except asyncio.TimeoutError:
                return None
            finally:
                self.waiter = None
        if self.exc is not None:
            raise self.exc
        data = bytes(self.buf[:BUF])
        del self.buf[:BUF]
        if self.held and len(self.buf) < EARLY_MAX:
            self.held = False
            resume(self.transport)
        return data

    def send(self, data):
        if self.lost:
            raise ConnectionResetError("cliente desconectado")
        self.transport.write(data)

    async def read_exact(self, buf, n):
        while len(buf) < n:
            more = await self.read(HEAD_WAIT)
            if not more:
                raise ConnectionError("cerrado")
            buf += more
        return buf

    async def socks5(self, buf):
        """Negocia SOCKS5 (sin autenticacion). Devuelve (destino, sobrante) o None."""
        buf = await self.read_exact(buf, 2)
        buf = await self.read_exact(buf, 2 + buf[1])
        methods, buf = buf[2:2 + buf[1]], buf[2 + buf[1]:]
        if 0 not in methods:
            self.send(b"\x05\xff")
            return None
        self.send(b"\x05\x00")
        buf = await self.read_exact(buf, 4)
        cmd, atyp = buf[1], buf[3]
        if atyp == 1:
            buf = await self.read_exact(buf, 10)
            host, rest = socket.inet_ntoa(buf[4:8]), buf[8:]
        elif atyp == 3:
            buf = await self.read_exact(buf, 5)
            n = buf[4]
            buf = await self.read_exact(buf, 5 + n + 2)
            host, rest = buf[5:5 + n].decode("latin1"), buf[5 + n:]
        elif atyp == 4:
            buf = await self.read_exact(buf, 22)
            host, rest = socket.inet_ntop(socket.AF_INET6, buf[4:20]), buf[20:]
        else:
            self.send(b"\x05\x08\x00\x01\x00\x00\x00\x00\x00\x00")
            return None
        port = struct.unpack(">H", rest[:2])[0]
        rest = rest[2:]
        target = local_target(host, port) if cmd == 1 else None
        if target is None:
            code = 0x07 if cmd != 1 else 0x02            # comando no soportado / no permitido
            self.send(bytes([5, code, 0, 1, 0, 0, 0, 0, 0, 0]))
            return None
        self.send(b"\x05\x00\x00\x01\x00\x00\x00\x00\x00\x00")
        return target, rest

    async def handshake(self):
        """(destino, datos ya recibidos para el) o None si hay que cerrar."""
        target = ("127.0.0.1", DEFAULT)
        buf = await self.read(FIRST_WAIT)
        if buf == b"":
            return None
        buf = buf or b""                              # None: SSH directo, el servidor habla primero

        if buf[:1] == b"\x05" and SOCKS:
            return await self.socks5(buf)
        rounds = 0
        while buf and is_http(buf) and rounds < MAX_ROUNDS:
            buf = buf.lstrip(b"\r\n")
            m = HEAD_END.search(buf)
            while m is None:                      # cabecera incompleta ([split]) o payload sin linea vacia
                more = await self.read(NEXT_WAIT)
                if more == b"" or len(buf) > MAX_HEAD:
                    return None
                if more is None:                  # ya no llega nada: lo recibido es el payload completo
                    break
                ini = max(0, len(buf) - 8)        # sigue buscando donde se quedo (no desde el principio)
                buf += more
                m = HEAD_END.search(buf, ini)
            if m:
                head, buf = buf[:m.start()], buf[m.end():]
            else:
                head, buf = buf, b""
            head = NL.sub(b"\r\n", head)          # saltos LF o CRLF: las cabeceras se leen igual
            target = pick_target(head, target)
            self.send(make_response(head))
            rounds += 1
            buf = buf.lstrip(b"\r\n")
            if not buf:                           # espera el siguiente payload o el banner SSH
                more = await self.read(NEXT_WAIT)
                if more == b"":
                    return None
                buf = (more or b"").lstrip(b"\r\n")
        if buf and not buf.startswith(b"SSH-") and is_http(buf):
            return None                           # demasiados payloads
        return target, buf

    async def open_once(self, target, source, timeout):
        if not source:
            _, up = await asyncio.wait_for(
                self.loop.create_connection(lambda: Upstream(self), target[0], target[1]), timeout)
            return up
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        try:
            s.setblocking(False)
            try:      # el puerto se elige al conectar: no se agotan aunque haya miles en TIME_WAIT
                s.setsockopt(socket.IPPROTO_IP, BIND_NO_PORT, 1)
            except OSError:
                pass
            s.bind((source, 0))
            await asyncio.wait_for(self.loop.sock_connect(s, target), timeout)
            _, up = await self.loop.create_connection(lambda: Upstream(self), sock=s)
        except BaseException:
            s.close()
            raise
        return up

    async def connect(self, target):
        """Conecta con el destino local, con reintentos cortos si se esta reiniciando."""
        global SPREAD, SPREAD_OK
        source = source_for(self.transport.get_extra_info("peername")) if SPREAD else None
        for attempt, wait in enumerate(RETRY_WAITS):
            if wait:
                await asyncio.sleep(wait)
            if self.lost:
                raise ConnectionResetError("cliente desconectado")
            try:
                if source and SPREAD:
                    try:
                        up = await self.open_once(target, source, CONNECT_TIMEOUT if SPREAD_OK else SPREAD_TIMEOUT)
                        SPREAD_OK = True
                        return up
                    except ConnectionRefusedError:
                        raise                     # el destino esta caido: no es culpa de la direccion
                    except (OSError, asyncio.TimeoutError) as e:
                        if SPREAD_OK:
                            raise
                        up = await self.open_once(target, None, CONNECT_TIMEOUT)
                        SPREAD = False            # desde 127.x.y.z no se puede, desde 127.0.0.1 si
                        log("no se puede salir desde 127.x.y.z (%r): se usa 127.0.0.1" % e)
                        return up
                return await self.open_once(target, None, CONNECT_TIMEOUT)
            except (OSError, asyncio.TimeoutError):
                if attempt == len(RETRY_WAITS) - 1:
                    raise

    async def run(self):
        try:
            res = await asyncio.wait_for(self.handshake(), HANDSHAKE_MAX)
            if res is None:
                finish(self.transport)
                return
            target, first = res
            up = await self.connect(target)
            # sin ningun await entre medias: primero lo guardado y despues el reenvio directo
            self.peer = up.transport
            up.adopted = True
            self.relay = True
            if self.slow:
                pause(self.peer)
            if self.held:                         # antes de escribir: si el destino no da abasto
                self.held = False                 # volvera a pausar la lectura (pause_writing)
                resume(self.transport)
            data = first + bytes(self.buf)
            self.buf = bytearray()
            if data and not self.peer.is_closing():
                self.peer.write(data)
            if self.eof:                          # el cliente ya cerro: se entrega y se cierra
                finish(self.peer)
            if up.dead:
                finish(self.transport)
        except Exception:
            finish(self.transport)
            finish(self.peer)


# ------------------------------ Servidor --------------------------------------
def listen_sockets(listen, workers):
    """Sockets de escucha ya abiertos: un grupo por proceso de trabajo (SO_REUSEPORT)."""
    if listen.startswith("unix:"):
        path = listen[5:]
        try:
            os.unlink(path)
        except FileNotFoundError:
            pass
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            s.bind(path)
            os.chmod(path, 0o660)
            s.listen(BACKLOG)
        except OSError as e:
            log("no se pudo escuchar en %s: %s" % (path, e))
            sys.exit(1)
        s.setblocking(False)
        return [[s]] * workers                        # todos aceptan del mismo socket
    host, port = split_hostport(listen) if ":" in listen else ("", int(listen))
    if host:
        addrs = [(socket.AF_INET6 if ":" in host else socket.AF_INET, host)]
    else:
        addrs = [(socket.AF_INET, "0.0.0.0"), (socket.AF_INET6, "::")]

    def bind(fam, h, reuseport):
        s = socket.socket(fam, socket.SOCK_STREAM)
        try:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            if reuseport:
                s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
            if fam == socket.AF_INET6:
                s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
            s.bind((h, port))
            s.listen(BACKLOG)
        except OSError:
            s.close()
            raise
        s.setblocking(False)
        return s

    groups = [[] for _ in range(workers)]
    for fam, h in addrs:
        try:
            if workers > 1:
                bind(fam, h, False).close()           # que no haya otro programa en el puerto
            for g in groups:
                g.append(bind(fam, h, workers > 1))
        except OSError as e:
            if fam == socket.AF_INET6 and not host:
                log("sin IPv6 en el puerto %d (%s): solo IPv4" % (port, e))
                continue
            log("no se pudo escuchar en %s:%s: %s" % (h, port, e))
            sys.exit(1)
    return groups


async def serve(socks):
    loop = asyncio.get_event_loop()
    servers = []
    for s in socks:
        if s.family == getattr(socket, "AF_UNIX", -1):
            kw = {}
            if sys.version_info >= (3, 13) and type(loop).__module__.startswith("asyncio"):
                kw["cleanup_socket"] = False          # un proceso que termina no borra el socket de todos
            servers.append(await loop.create_unix_server(lambda: Client(loop), sock=s, backlog=BACKLOG, **kw))
        else:
            servers.append(await loop.create_server(lambda: Client(loop), sock=s, backlog=BACKLOG))
    await loop.create_future()                        # sirve hasta que se detenga el proceso


def new_loop():
    if uvloop is not None:
        try:
            return uvloop.new_event_loop()
        except Exception as e:
            log("uvloop no funciona (%r): se usa asyncio" % e)
    return asyncio.new_event_loop()


def run_worker(socks):
    loop = new_loop()
    asyncio.set_event_loop(loop)
    try:
        loop.run_until_complete(serve(socks))
    except KeyboardInterrupt:
        pass


def auto_workers():
    """Un proceso por nucleo, con tope segun la RAM (cada uno usa unos 15 MB)."""
    try:
        n = len(os.sched_getaffinity(0))
    except (AttributeError, OSError):
        n = os.cpu_count() or 1
    mem = 0
    try:
        with open("/proc/meminfo") as f:
            for line in f:
                if line.startswith("MemTotal:"):
                    mem = int(line.split()[1]) // 1024
                    break
    except (OSError, ValueError, IndexError):
        pass
    if mem < 1500:
        return 1
    return max(1, min(n, 2 if mem < 3800 else 4))


def die_with_parent():
    try:
        import ctypes
        ctypes.CDLL(None).prctl(1, int(signal.SIGTERM))      # PR_SET_PDEATHSIG
    except Exception:
        pass


def supervise(groups):
    """Mantiene vivos los procesos de trabajo; si caen sin parar, sale (systemd reinicia todo)."""
    kids = {}
    state = {"stop": False}
    stopsigs = {signal.SIGTERM, signal.SIGINT}

    def kill(pid):
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass

    def stop(signum=None, frame=None):
        state["stop"] = True
        for pid in list(kids):
            kill(pid)

    def spawn(i):
        signal.pthread_sigmask(signal.SIG_BLOCK, stopsigs)    # que ninguna senal caiga a medias
        pid = os.fork()
        if pid == 0:
            signal.signal(signal.SIGTERM, signal.SIG_DFL)
            signal.signal(signal.SIGINT, signal.SIG_DFL)
            signal.pthread_sigmask(signal.SIG_UNBLOCK, stopsigs)
            die_with_parent()
            try:
                run_worker(groups[i])
            except BaseException as e:
                log("proceso %d: %r" % (i, e))
            os._exit(1)
        kids[pid] = i
        signal.pthread_sigmask(signal.SIG_UNBLOCK, stopsigs)
        if state["stop"]:
            kill(pid)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    if hasattr(gc, "freeze"):
        gc.freeze()                                   # los procesos comparten la memoria ya cargada
    for i in range(len(groups)):
        spawn(i)
    deaths = []
    while kids:
        try:
            pid, status = os.wait()
        except ChildProcessError:
            break
        i = kids.pop(pid, None)
        if i is None or state["stop"]:
            continue
        now = time.monotonic()
        deaths = [t for t in deaths if now - t < 60] + [now]
        if len(deaths) > 5:
            log("los procesos de trabajo fallan sin parar: se detiene el proxy")
            stop()
            for p in list(kids):
                try:
                    os.waitpid(p, 0)
                except OSError:
                    pass
            sys.exit(1)
        log("el proceso de trabajo %d termino (estado %d): se inicia otro" % (i, status))
        time.sleep(0.5)
        if not state["stop"]:
            spawn(i)
    sys.exit(0 if state["stop"] else 1)


def main():
    global DEFAULT, ALLOWED, STATUS, SOCKS, SPREAD
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("-l", "--listen", required=True)
    ap.add_argument("-t", "--target", type=int, required=True)
    ap.add_argument("-a", "--allow", default="")
    ap.add_argument("-s", "--status", type=int, choices=(101, 200), default=101)
    ap.add_argument("-w", "--workers", type=int, default=0)
    ap.add_argument("--self", dest="selfips", default="")
    ap.add_argument("--socks", action="store_true")
    ap.add_argument("--no-spread", action="store_true")
    a = ap.parse_args()
    DEFAULT = a.target
    ALLOWED = {int(p) for p in a.allow.split(",") if p.strip().isdigit()}
    STATUS = a.status
    SOCKS = a.socks
    SPREAD = not a.no_spread
    SELF.update(x.strip().lower() for x in a.selfips.split(",") if x.strip())
    SELF.add(socket.gethostname().lower())
    workers = max(1, min(a.workers, 64)) if a.workers > 0 else auto_workers()
    groups = listen_sockets(a.listen, workers)
    log("escuchando en %s -> 127.0.0.1:%d (permitidos: %s; procesos: %d, %s)"
        % (a.listen, DEFAULT, ",".join(str(p) for p in sorted(ALLOWED)) or "-", workers,
           "uvloop" if uvloop is not None else "asyncio"))
    if workers == 1:
        run_worker(groups[0])
    else:
        supervise(groups)


if __name__ == "__main__":
    main()
PYEOF
  tool_put "$t" /usr/local/bin/vps-proxy.py
  cat > "$t" <<'PYEOF' || { rm -f "$t"; return 1; }
#!/usr/bin/env python3
"""vps-probe: pruebas de conexion reales de los protocolos de VPS PANEL (uso interno).

  vps-probe banner  PUERTO            SSH directo (Dropbear/OpenSSH): banner SSH
  vps-probe ws      PUERTO            payload WebSocket -> 101/200 -> banner SSH
  vps-probe tls     PUERTO            TLS -> banner SSH, y TLS + payload -> 101 -> banner SSH
  vps-probe connect PUERTO DESTINO    CONNECT DESTINO -> 200 -> banner SSH
  vps-probe socks5  PUERTO DESTINO    SOCKS5 -> banner SSH
  vps-probe v2ws    PUERTO PATH       handshake WebSocket de V2Ray -> 101
  vps-probe v2wss   PUERTO PATH       igual, por TLS (V2Ray con certificado de dominio)
  vps-probe udpgw   PUERTO            BadVPN: datagrama de ida y vuelta por udpgw
  vps-probe dns     PUERTO DOMINIO    SlowDNS: consulta DNS -> respuesta
  vps-probe ovpn    PUERTO tcp|udp    OpenVPN: reinicio de control -> respuesta del servidor
  vps-probe http    PUERTO            responde HTTP
  vps-probe tcp     PUERTO            acepta conexiones TCP
  vps-probe hello   PUERTO            proxy: payload -> 101/200, sin entrar al destino
  vps-probe tlshello PUERTO           SSL: TLS + payload -> 101/200, sin entrar al destino
  vps-probe udp     PUERTO            algun programa escucha en el puerto UDP
  vps-probe wg      PUERTO [IFAZ]     la interfaz de WireGuard existe
  vps-probe hcr     PUERTO [MODO]     HCR: crea una sesion, baja el banner SSH y la cierra (auto: sin TLS y con TLS)
  vps-probe hcrping PUERTO [MODO]     HCR: responde a una peticion, sin entrar a SSH
  vps-probe vmess   PUERTO UUID PATH [SNI]   V2Ray: entra con esa cuenta por VMess y lo que manda vuelve
  vps-probe llega   PUERTO IP tcp|udp SSH    el firewall del proveedor deja entrar a ese puerto (abierto, cerrado o nada si
                                      no se puede saber desde aqui)
  vps-probe watch [LISTA ESTADO REGISTRO]
                                      vigilante (cada minuto desde cron): levanta los servicios
                                      caidos y reinicia los que dejan de responder
Opcion: --host IP (por defecto 127.0.0.1). Sale con 0 si pasa; si no, imprime el motivo.
"""
import os
import socket
import struct
import sys
import time

TIMEOUT = 8
HOST = "127.0.0.1"
IDENT = b"SSH-2.0-vpspanel_probe\r\n"


class Fail(Exception):
    pass


def connect(port):
    try:
        return socket.create_connection((HOST, port), timeout=TIMEOUT)
    except ConnectionRefusedError:
        raise Fail("conexion rechazada en el puerto %d (nada escucha ahi)" % port)
    except socket.timeout:
        raise Fail("sin respuesta al conectar al puerto %d" % port)
    except OSError as e:
        raise Fail("no se pudo conectar al puerto %d: %s" % (port, e.strerror or e))


def recv_line(s, limit=512):
    buf = b""
    try:
        while not buf.endswith(b"\n") and len(buf) < limit:
            c = s.recv(1)
            if not c:
                break
            buf += c
    except socket.timeout:
        pass
    return buf


def recv_head(s):
    buf = b""
    try:
        while b"\r\n\r\n" not in buf and len(buf) < 16384:
            c = s.recv(1)
            if not c:
                break
            buf += c
    except socket.timeout:
        pass
    if not buf:
        raise Fail("el servidor cerro la conexion sin responder al payload")
    if b"\r\n\r\n" not in buf:
        raise Fail("respuesta incompleta al payload: %r" % buf[:80])
    return buf.split(b"\r\n", 1)[0].decode("latin1", "replace")


def ssh_banner(s, where):
    s.sendall(IDENT)
    line = recv_line(s)
    if not line:
        raise Fail("%s: no llego el banner SSH (el destino no responde)" % where)
    if not line.startswith(b"SSH-"):
        raise Fail("%s: respuesta que no es SSH: %r" % (where, line[:60]))
    return line.strip().decode("latin1", "replace")


def status_ok(line, codes=("101", "200")):
    parts = line.split()
    return len(parts) >= 2 and parts[1] in codes


PAYLOAD = (b"GET / HTTP/1.1\r\nHost: vpspanel.probe\r\nUpgrade: websocket\r\n"
           b"Connection: Upgrade\r\n\r\n")


def p_banner(port):
    s = connect(port)
    return ssh_banner(s, "puerto %d" % port)


def p_ws(port):
    s = connect(port)
    s.sendall(PAYLOAD)
    st = recv_head(s)
    if not status_ok(st):
        raise Fail("respuesta inesperada al payload: %s" % st)
    b = ssh_banner(s, "despues de %s" % st)
    return "%s -> %s" % (st, b)


def tls_wrap(s):
    import ssl                       # lo pesado se carga solo si hace falta: el vigilante corre cada minuto
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    try:
        return ctx.wrap_socket(s, server_hostname="vpspanel.probe")
    except ssl.SSLError as e:
        raise Fail("fallo el saludo TLS: %s" % e)
    except OSError as e:
        raise Fail("el servidor cerro la conexion durante el saludo TLS: %s" % e)


def tls_close(s):
    """cierre TLS ordenado (close_notify): evita errores "unexpected eof" en el log de stunnel"""
    try:
        s.settimeout(2)
        s.unwrap().close()
    except Exception:
        try:
            s.close()
        except Exception:
            pass


def p_tls(port):
    s = tls_wrap(connect(port))
    b = ssh_banner(s, "TLS directo")
    tls_close(s)
    s = tls_wrap(connect(port))
    s.sendall(PAYLOAD)
    st = recv_head(s)
    if not status_ok(st):
        raise Fail("TLS + payload: respuesta inesperada: %s" % st)
    ssh_banner(s, "TLS + payload")
    tls_close(s)
    return "%s, TLS + payload OK" % b


def p_connect(port, target):
    s = connect(port)
    s.sendall(("CONNECT %s HTTP/1.1\r\nHost: %s\r\n\r\n" % (target, target)).encode())
    st = recv_head(s)
    if not status_ok(st, ("200",)):
        raise Fail("CONNECT %s rechazado: %s" % (target, st))
    b = ssh_banner(s, "CONNECT %s" % target)
    return "CONNECT %s -> %s" % (target, b)


def p_socks5(port, target):
    h, p = target.rsplit(":", 1)
    s = connect(port)
    s.sendall(b"\x05\x01\x00")
    r = s.recv(2)
    if r != b"\x05\x00":
        raise Fail("SOCKS5: metodo rechazado (%r)" % r)
    hb = h.encode()
    s.sendall(b"\x05\x01\x00\x03" + bytes([len(hb)]) + hb + struct.pack(">H", int(p)))
    r = s.recv(10)
    if len(r) < 2 or r[1] != 0:
        raise Fail("SOCKS5: CONNECT a %s rechazado (%r)" % (target, r[:2]))
    b = ssh_banner(s, "SOCKS5 %s" % target)
    return "SOCKS5 %s -> %s" % (target, b)


def clave_ws():
    import binascii
    return binascii.b2a_base64(os.urandom(16)).strip()


def azar(a, b):
    return a + int.from_bytes(os.urandom(4), "big") % (b - a + 1)


def p_v2ws(port, path):
    s = connect(port)
    key = clave_ws()
    s.sendall(b"GET " + path.encode() + b" HTTP/1.1\r\nHost: vpspanel.probe\r\nUpgrade: websocket\r\n"
              b"Connection: Upgrade\r\nSec-WebSocket-Key: " + key + b"\r\nSec-WebSocket-Version: 13\r\n\r\n")
    st = recv_head(s)
    if not status_ok(st, ("101",)):
        raise Fail("el path %s no acepta WebSocket: %s" % (path, st))
    return "WebSocket %s -> %s" % (path, st)


def p_v2wss(port, path):
    s = tls_wrap(connect(port))
    key = clave_ws()
    s.sendall(b"GET " + path.encode() + b" HTTP/1.1\r\nHost: vpspanel.probe\r\nUpgrade: websocket\r\n"
              b"Connection: Upgrade\r\nSec-WebSocket-Key: " + key + b"\r\nSec-WebSocket-Version: 13\r\n\r\n")
    st = recv_head(s)
    tls_close(s)
    if not status_ok(st, ("101",)):
        raise Fail("el path %s no acepta WebSocket por TLS: %s" % (path, st))
    return "TLS + WebSocket %s -> %s" % (path, st)


def recv_exact(s, n):
    buf = b""
    while len(buf) < n:
        c = s.recv(n - len(buf))
        if not c:
            raise Fail("udpgw cerro la conexion")
        buf += c
    return buf


def p_udpgw(port):
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    u.bind(("127.0.0.1", 0))
    u.settimeout(TIMEOUT)
    uport = u.getsockname()[1]
    t = connect(port)
    data = b"vpspanel-udpgw-%d" % azar(1000, 9999)
    body = struct.pack("<BH", 0, 7) + socket.inet_aton("127.0.0.1") + struct.pack(">H", uport) + data
    t.sendall(struct.pack("<H", len(body)) + body)
    try:
        got, addr = u.recvfrom(2048)
    except socket.timeout:
        raise Fail("udpgw no reenvio el datagrama UDP")
    if got != data:
        raise Fail("udpgw reenvio datos distintos")
    u.sendto(b"eco:" + got, addr)
    try:
        n = struct.unpack("<H", recv_exact(t, 2))[0]
        pkt = recv_exact(t, n)
    except socket.timeout:
        raise Fail("udpgw no devolvio la respuesta UDP por TCP")
    if pkt[9:] != b"eco:" + data:
        raise Fail("respuesta udpgw inesperada")
    return "datagrama UDP de ida y vuelta OK"


def p_dns(port, domain):
    qid = azar(1, 65535)
    name = "p%d.%s" % (azar(10000, 99999), domain.strip("."))
    q = struct.pack(">HHHHHH", qid, 0x0100, 1, 0, 0, 0)
    for label in name.split("."):
        q += bytes([len(label)]) + label.encode()
    q += b"\x00" + struct.pack(">HH", 16, 1)
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    u.settimeout(TIMEOUT)
    u.sendto(q, (HOST, port))
    try:
        r, _ = u.recvfrom(4096)
    except socket.timeout:
        raise Fail("el servidor DNS del puerto %d no responde" % port)
    except ConnectionRefusedError:
        raise Fail("nada escucha en el puerto UDP %d" % port)
    if len(r) < 12 or struct.unpack(">H", r[:2])[0] != qid or not r[2] & 0x80:
        raise Fail("respuesta DNS invalida")
    return "responde consultas DNS"


def p_ovpn(port, proto="tcp"):
    pkt = bytes([7 << 3]) + os.urandom(8) + b"\x00" + b"\x00\x00\x00\x00"
    if proto == "udp":
        u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        u.settimeout(TIMEOUT)
        u.sendto(pkt, (HOST, port))
        try:
            r, _ = u.recvfrom(4096)
        except (socket.timeout, ConnectionRefusedError):
            raise Fail("OpenVPN UDP no responde en el puerto %d" % port)
    else:
        s = connect(port)
        s.sendall(struct.pack(">H", len(pkt)) + pkt)
        try:
            n = struct.unpack(">H", recv_exact(s, 2))[0]
            r = recv_exact(s, n)
        except socket.timeout:
            raise Fail("OpenVPN no respondio al inicio de sesion")
    if not r or (r[0] >> 3) not in (8, 10):
        raise Fail("respuesta que no es de OpenVPN")
    return "OpenVPN responde (%s)" % proto


def p_http(port):
    s = connect(port)
    s.sendall(b"GET / HTTP/1.1\r\nHost: vpspanel.probe\r\nConnection: close\r\n\r\n")
    line = recv_line(s)
    if not line.startswith(b"HTTP/1."):
        raise Fail("no responde HTTP: %r" % line[:60])
    return line.strip().decode("latin1", "replace")


def p_tcp(port):
    connect(port).close()
    return "acepta conexiones"


def p_hello(port):
    """El proxy responde el payload; se cierra antes de que conecte con SSH (comprobacion ligera)."""
    s = connect(port)
    s.sendall(PAYLOAD)
    st = recv_head(s)
    s.close()
    if not status_ok(st):
        raise Fail("respuesta inesperada al payload: %s" % st)
    return st


def p_tlshello(port):
    s = tls_wrap(connect(port))
    s.sendall(PAYLOAD)
    st = recv_head(s)
    tls_close(s)
    if not status_ok(st):
        raise Fail("TLS + payload: respuesta inesperada: %s" % st)
    return st


def p_udp(port):
    for f in ("/proc/net/udp", "/proc/net/udp6"):
        try:
            with open(f) as fh:
                for line in fh.readlines()[1:]:
                    if int(line.split()[1].rsplit(":", 1)[1], 16) == port:
                        return "escucha en el puerto %d/udp" % port
        except OSError:
            pass
    raise Fail("nada escucha en el puerto UDP %d" % port)


def p_wg(port, iface="wg0"):
    if not os.path.exists("/sys/class/net/%s" % iface):
        raise Fail("la interfaz %s no existe" % iface)
    return "interfaz %s activa" % iface


# HCR: cada peticion va en su propia conexion. Cabecera de 62 bytes (orden, version, sesion, clave, numero y largo) y
# respuesta de 14 (estado, version, numero y largo) + datos, ofuscados con SHA-256.
def hcr_pide(port, tls, orden, ses, clave=b"\0" * 32):
    def lee(n):
        b = b""
        while len(b) < n:
            c = s.recv(n - len(b))
            if not c:
                raise Fail("HCR cerro la conexion sin responder")
            b += c
        return b
    s = connect(port)
    if tls:
        s = tls_wrap(s)
    s.sendall(struct.pack(">BB16s32sQI", orden, 1, ses, clave, 0, 0))
    try:
        est, ver, num, n = struct.unpack(">BBQI", lee(14))
        if ver != 1 or est > 4 or n > 1 << 20:
            raise Fail("respuesta que no es de HCR")
        d = lee(n)
    except socket.timeout:
        raise Fail("HCR no responde")
    s.close()
    if d:
        from hashlib import sha256
        k = b"".join(sha256(ses + struct.pack(">BQBI", orden, num, 1, i)).digest() for i in range((n + 31) // 32))
        d = bytes(a ^ b for a, b in zip(d, k))
    return est, d


def hcr_modos(modo):
    return {"plain": (0,), "tls": (1,)}.get(modo, (0, 1))


def p_hcrping(port, modo="auto"):
    for tls in hcr_modos(modo):
        hcr_pide(port, tls, 6, os.urandom(16), os.urandom(32))       # sesion que no existe: contesta con un error
    return "HCR responde"


def p_hcr(port, modo="auto"):
    for tls in hcr_modos(modo):
        b = b""
        ses = os.urandom(16)
        est, d = hcr_pide(port, tls, 1, ses)
        if est == 4 and d.startswith(b"INVALID"):
            continue                 # un servidor mas nuevo que pide otra forma de crear la sesion: responde, y eso basta
        if est or len(d) < 32:
            raise Fail("HCR no pudo abrir la sesion SSH: %s" % (d[:40].decode("latin1", "replace") or "estado %d" % est))
        clave, fin = d[:32], time.time() + TIMEOUT
        while b"SSH-" not in b:
            est, b = hcr_pide(port, tls, 3, ses, clave)
            if est > 2 or time.time() > fin:
                raise Fail("HCR abre la sesion, pero no llega el banner SSH (el destino no responde)")
        b = b[b.index(b"SSH-"):].split(b"\n")[0].strip()
        hcr_pide(port, tls, 5, ses, clave)
    return "HCR%s -> %s" % ({"plain": "", "tls": " con TLS"}.get(modo, " sin TLS y con TLS"), b.decode("latin1", "replace") or "responde")


def p_vmess(port, uid, path, sni="-"):
    """como lo haria una app: un V2Ray aparte hace de movil, entra con la cuenta y manda unos bytes que tienen que volver"""
    import json
    import subprocess
    import tempfile
    import threading
    prog = "/usr/local/bin/v2ray"
    eco = socket.socket()
    eco.bind(("127.0.0.1", 0))
    eco.listen(8)

    def vuelve():
        while True:
            c = eco.accept()[0]
            b = c.recv(64)
            if b:
                c.sendall(b)
            c.close()
    threading.Thread(target=vuelve, daemon=True).start()
    libre = socket.socket()
    libre.bind(("127.0.0.1", 0))
    entra = libre.getsockname()[1]
    libre.close()
    red = {"network": "ws", "wsSettings": {"path": path}}
    if sni != "-":
        red.update(security="tls", tlsSettings={"serverName": sni, "allowInsecure": True, "alpn": ["http/1.1"]})
    cfg = {"log": {"loglevel": "warning", "access": "none"},
           "inbounds": [{"listen": "127.0.0.1", "port": entra, "protocol": "dokodemo-door",
                         "settings": {"address": "127.0.0.1", "port": eco.getsockname()[1], "network": "tcp"}}],
           "outbounds": [{"protocol": "vmess", "streamSettings": red, "settings": {"vnext": [
               {"address": HOST, "port": port, "users": [{"id": uid, "alterId": 0, "security": "auto"}]}]}}]}
    with tempfile.TemporaryDirectory() as d:                 # solo root lo puede leer: lleva la cuenta
        with open(d + "/c.json", "w") as f:
            json.dump(cfg, f)
        v4 = b"V2Ray 4." in subprocess.run([prog, "-version"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout[:40]
        p = subprocess.Popen([prog] + ([] if v4 else ["run"]) + ["-config", d + "/c.json"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            fin = time.time() + 12
            while True:
                try:
                    s = socket.create_connection(("127.0.0.1", entra), 2)
                    break
                except OSError:
                    if p.poll() is not None or time.time() > fin:
                        raise Fail("no se pudo hacer la prueba (V2Ray no arranca como cliente)")
                    time.sleep(0.05)
            m, v, ini = os.urandom(24), b"", time.time()
            s.settimeout(6)                                  # a una cuenta que no conoce, V2Ray la deja esperando
            try:
                s.sendall(m)
                while len(v) < len(m):
                    b = s.recv(64)
                    if not b:
                        break
                    v += b
            except OSError:
                pass
            if v != m:
                raise Fail("V2Ray no acepta la cuenta")
            return "la cuenta entra (%d ms)" % ((time.time() - ini) * 1000)
        finally:
            p.kill()
            p.wait()


def p_llega(port, ip, proto="tcp", sshd="22"):
    """Se llama a la IP publica desde el propio VPS. Si la pone el proveedor por fuera (Oracle, AWS...), el paquete sale, pasa
    por su firewall y vuelve a entrar: aqui se ve llegar, antes de que lo toque el firewall del sistema. El puerto SSH, por el
    que se administra, sirve de control: si tampoco vuelve, no se puede saber."""
    import ctypes
    s = socket.socket()
    try:
        s.bind((ip, 0))
        return ""                                            # la IP es de este equipo: lo que se le manda no sale de aqui
    except OSError:
        pass
    finally:
        s.close()
    dir_ip = socket.inet_aton(ip)
    oye = socket.socket(socket.AF_PACKET, socket.SOCK_DGRAM, socket.htons(0x0800))
    # solo lo que viene de esa misma IP: con cientos de personas navegando no se pierde nada
    filtro = b"".join(struct.pack("=HBBI", *x) for x in (
        (0x20, 0, 0, 12), (0x15, 0, 1, struct.unpack(">I", dir_ip)[0]), (6, 0, 0, 128), (6, 0, 0, 0)))
    mem = ctypes.create_string_buffer(filtro)
    oye.setsockopt(socket.SOL_SOCKET, 26, struct.pack("@HP", 4, ctypes.addressof(mem)))      # SO_ATTACH_FILTER
    oye.settimeout(0.1)
    quiere, control = (port, proto), (int(sshd), "tcp")
    visto, abiertos, ini, n = set(), [], time.time(), 0
    while quiere not in visto:
        t = time.time() - ini
        if t > 3:
            return "cerrado" if control in visto else ""
        if t >= n * 0.9:                                     # se repite: un paquete se puede perder
            n += 1
            for p, pr in {quiere, control} - visto:
                c = socket.socket(socket.AF_INET, socket.SOCK_STREAM if pr == "tcp" else socket.SOCK_DGRAM)
                c.setblocking(False)
                abiertos.append(c)
                try:
                    c.connect((ip, p))
                    if pr == "udp":
                        c.send(b"vpspanel")
                except OSError:
                    pass                                     # TCP: la conexion sigue en marcha
        try:
            d, de = oye.recvfrom(128)
        except socket.timeout:
            continue
        h = (d[0] & 15) * 4
        if de[2] != 0 or d[12:16] != dir_ip or len(d) < h + 14:       # 0: paquete que entra
            continue
        if d[9] == 17 or d[9] == 6 and d[h + 13] & 0x12 == 2:
            visto.add((struct.unpack_from(">H", d, h + 2)[0], "udp" if d[9] == 17 else "tcp"))
    return "abierto"


MODES = {"vmess": p_vmess, "llega": p_llega, "banner": p_banner, "ws": p_ws, "tls": p_tls, "connect": p_connect, "socks5": p_socks5,
         "v2ws": p_v2ws, "v2wss": p_v2wss, "udpgw": p_udpgw, "dns": p_dns, "ovpn": p_ovpn, "http": p_http, "tcp": p_tcp,
         "hello": p_hello, "tlshello": p_tlshello, "udp": p_udp, "wg": p_wg, "hcr": p_hcr, "hcrping": p_hcrping}


# ------------------------------ Vigilante -------------------------------------
HEALTH = "/etc/vpspanel/health.list"        # "unidad|prueba|puerto|dato" (lo escribe el panel)
STATE = "/run/vpspanel/watch.json"          # se borra en cada arranque del VPS
WLOG = "/var/log/vpspanel/watchdog.log"
FAILS = 3            # pruebas fallidas seguidas antes de reiniciar
COOLDOWN = 600       # entre reinicios de un servicio que no responde (se alarga si se repite)
RECOVER = 300        # entre intentos de levantar un servicio caido (se alarga si se repite)
GRACE = 90           # un servicio recien arrancado todavia no se prueba
NETOPT = "/usr/local/bin/vps-netopt"


def note(path, msg):
    try:
        import syslog
        syslog.openlog("vpspanel")
        syslog.syslog("vigilante: " + msg)
    except Exception:
        pass
    try:
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
        if os.path.exists(path) and os.path.getsize(path) > 262144:
            with open(path, "rb") as f:
                f.seek(-65536, 2)
                tail = f.read().split(b"\n", 1)[-1]
            with open(path, "wb") as f:
                f.write(tail)
        with open(path, "a") as f:
            f.write("%s %s\n" % (time.strftime("%Y-%m-%d %H:%M:%S"), msg))
    except OSError:
        pass


def systemctl(*args):
    import subprocess
    try:
        return subprocess.run(["systemctl"] + list(args), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              universal_newlines=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def unit_states(units):
    """unidad -> {propiedad: valor} con una sola llamada a systemctl."""
    out = systemctl("show", "-p", "LoadState", "-p", "ActiveState", "-p", "UnitFileState",
                    "-p", "ActiveEnterTimestampMonotonic", "--", *units)
    blocks = [b for b in out.split("\n\n") if b.strip()]
    if len(blocks) != len(units):
        return {}
    return {u: dict(l.split("=", 1) for l in b.strip().split("\n") if "=" in l) for u, b in zip(units, blocks)}


def run_probe(entry):
    unit, mode, port, extra = entry
    try:
        args = [extra] if extra and mode in ("v2ws", "v2wss", "dns", "ovpn", "wg", "hcrping") else []
        MODES[mode](port, *args)
        return None
    except Fail as e:
        return str(e)
    except Exception as e:
        return "%s: %s" % (type(e).__name__, e)


def watch(health=HEALTH, state=STATE, wlog=WLOG):
    global TIMEOUT
    import fcntl
    import json
    import threading
    TIMEOUT = min(TIMEOUT, 6)
    entries = []
    try:
        with open(health) as f:
            for line in f:
                p = line.rstrip("\n").split("|")
                if len(p) == 4 and p[0] and (p[1] == "failed" or p[1] in MODES) and p[2].isdigit():
                    entries.append((p[0], p[1], int(p[2]), p[3]))
    except OSError:
        return 0
    if not entries:
        return 0
    try:
        os.makedirs(os.path.dirname(state) or ".", mode=0o700, exist_ok=True)
        lock = open(state + ".lock", "a")
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)      # una sola ronda a la vez
    except OSError:
        return 0
    try:
        with open(state) as f:
            memo = json.load(f)
        assert isinstance(memo, dict)
    except Exception:
        memo = {}
    info = unit_states([e[0] for e in entries])
    if not info:
        return 0                                             # systemd no responde: en la proxima ronda
    now = time.time()
    mono = time.clock_gettime(time.CLOCK_MONOTONIC) * 1e6
    try:
        busy = os.getloadavg()[0] > 4 * (os.cpu_count() or 1)
    except OSError:
        busy = False
    if any(e[1] == "hcrping" for e in entries) and os.path.exists(NETOPT):
        import subprocess                                    # la red se reconfiguro (DHCP): vuelve a poner la ventana inicial
        try:
            subprocess.run([NETOPT, "iw"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
        except (OSError, subprocess.SubprocessError):
            pass
    todo = []
    for e in entries:
        unit = e[0]
        p = info.get(unit)
        if not p or p.get("LoadState") != "loaded" or p.get("UnitFileState", "").startswith(("disabled", "masked")):
            memo.pop(unit, None)                              # desinstalado o detenido a proposito
            continue
        m = memo.get(unit)
        if not isinstance(m, dict):
            m = memo[unit] = {}
        st = p.get("ActiveState")
        if st == "failed":
            m["fails"] = 0
            n = m.get("starts", 0)
            if now - m.get("started", 0) >= RECOVER * min(2 ** n, 12):
                systemctl("reset-failed", unit)
                systemctl("start", "--no-block", unit)
                m["started"], m["starts"] = now, n + 1
                note(wlog, "%s estaba caido (failed): se vuelve a iniciar" % unit)
            continue
        if st != "active":
            m["fails"] = 0                                    # parado a mano o arrancando: no se toca
            continue
        since = p.get("ActiveEnterTimestampMonotonic", "")
        if since.isdigit() and int(since) and mono - int(since) < GRACE * 1e6:
            continue
        if e[1] == "failed":
            m["starts"] = 0
            continue
        todo.append(e)
    why_of = {}
    hilos = [threading.Thread(target=lambda e=e: why_of.__setitem__(e, run_probe(e))) for e in todo]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join()
    for (unit, mode, port, extra), why in [(e, why_of.get(e, "la prueba no termino")) for e in todo]:
        m = memo[unit]
        if why is None:
            if m.get("restarts"):
                note(wlog, "%s vuelve a responder" % unit)
            m.update(ok=True, fails=0, restarts=0, starts=0)
            continue
        m["fails"] = m.get("fails", 0) + 1
        if m["fails"] < FAILS:
            continue
        n = m.get("restarts", 0)
        if not m.get("ok") and n >= 1:
            continue            # su prueba nunca paso (configuracion propia): no se insiste
        if now - m.get("restarted", 0) < COOLDOWN * min(2 ** max(n - 1, 0), 6):
            continue
        if busy:
            if m["fails"] == FAILS:
                note(wlog, "%s no responde (%s), pero el VPS esta sobrecargado: no se reinicia" % (unit, why))
            continue
        systemctl("restart", "--no-block", unit)
        m.update(restarted=now, restarts=n + 1, fails=0)
        note(wlog, "%s no responde (%d veces seguidas: %s): se reinicia" % (unit, FAILS, why))
    try:
        with open(state + ".new", "w") as f:
            json.dump(memo, f)
        os.replace(state + ".new", state)
    except OSError:
        pass
    return 0


def main():
    global HOST
    args = sys.argv[1:]
    if args and args[0] == "watch":
        return watch(*args[1:4])
    if "--host" in args:
        i = args.index("--host")
        HOST = args[i + 1]
        del args[i:i + 2]
    if not args or args[0] not in MODES or len(args) < 2:
        print(__doc__)
        return 2
    try:
        msg = MODES[args[0]](int(args[1]), *args[2:])
    except Fail as e:
        print(e)
        return 1
    except Exception as e:                            # error inesperado: se muestra tal cual
        print("%s: %s" % (type(e).__name__, e))
        return 1
    print(msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
PYEOF
  tool_put "$t" /usr/local/bin/vps-probe
  rm -f "$t"
}

install_firewall() {   # vps-fw y el servicio que reaplica las reglas al arrancar
  cat > /usr/local/bin/vps-fw <<'EOF'
#!/bin/bash
# vps-fw: reglas de firewall de VPS PANEL
#   vps-fw apply            abre los puertos de /etc/vpspanel/fw.ports y el NAT de fw.nat
#   vps-fw clear            quita todas las reglas del panel
#   vps-fw udpclean PUERTO  quita las reglas que deja UDP Custom (no las borra al detenerse)
#   vps-fw udpfin           lo llama systemd al cerrarse UDP Custom: si se rompe 3 veces en 10 minutos, sigue sin el acelerador
# Las reglas se cambian de una sola vez con iptables-restore: el puerto nunca queda cerrado entre quitarlas y ponerlas.
BASE=/etc/vpspanel
TAG=vpspanel
STATE=/run/vpspanel/fw.state     # huella de las reglas aplicadas (se borra al reiniciar el VPS)

del_tagged() {   # iptables|ip6tables tabla cadena
  local r
  "$1" -w -t "$2" -S "$3" 2>/dev/null | grep -- "--comment $TAG" | sed 's/^-A /-D /' |
    while read -r r; do "$1" -w -t "$2" $r 2>/dev/null; done
}

clear_rules() {
  local ipt
  for ipt in iptables ip6tables; do
    command -v $ipt >/dev/null 2>&1 || continue
    del_tagged $ipt filter INPUT
    del_tagged $ipt filter FORWARD
    del_tagged $ipt nat POSTROUTING
    del_tagged $ipt mangle FORWARD
  done
}

huella() {   # puertos y NAT pedidos + las reglas actuales de las cadenas que usa el panel
  {
    cat "$BASE/fw.ports" "$BASE/fw.nat" "$0" 2>/dev/null
    echo "$DEV"
    iptables-save; ip6tables-save
  } 2>/dev/null | awk '/^[*]/ { t = $0; next }
                       /^-A / { if ($2 == "INPUT" || $2 == "FORWARD" || (t == "*nat" && $2 == "POSTROUTING")) print t, $0; next }
                       /^:/ { if ($1 == ":INPUT" || $1 == ":FORWARD") print t, $1, $2; next }
                       !/^(#|COMMIT)/' | sha256sum
}

plan() {   # iptables|ip6tables  ->  lo que hay que quitar y poner, en el formato de iptables-restore
  local t viejas sub p pr
  viejas=$("$1-save" 2>/dev/null | awk -v tag="--comment $TAG " '/^[*]/ { t = substr($0, 2) }
             /^-A / && index($0 " ", tag) { sub(/^-A /, "-D "); print t, $0 }')
  for t in filter nat mangle; do
    [[ $t == filter || $1 == iptables ]] || continue
    echo "*$t"
    sed -n "s/^$t //p" <<< "$viejas"
    if [[ $t == filter && -s $BASE/fw.ports ]]; then
      while IFS=/ read -r p pr; do
        [[ $p =~ ^[0-9]+$ && $pr =~ ^(tcp|udp)$ ]] || continue
        echo "-I INPUT -p $pr -m $pr --dport $p -m comment --comment $TAG -j ACCEPT"
      done < "$BASE/fw.ports"
    fi
    if [[ $1 == iptables && -s $BASE/fw.nat ]]; then
      while read -r sub; do
        [[ $sub =~ ^[0-9./]+$ ]] || continue
        case $t in
          filter) echo "-I FORWARD -s $sub -m comment --comment $TAG -j ACCEPT"
                  echo "-I FORWARD -d $sub -m state --state RELATED,ESTABLISHED -m comment --comment $TAG -j ACCEPT" ;;
          nat)    echo "-A POSTROUTING -s $sub ${DEV:+-o $DEV }-m comment --comment $TAG -j MASQUERADE" ;;
          mangle) # tamano maximo de segmento segun la ruta: evita paginas que no cargan en redes moviles (MTU bajo)
                  for p in -s -d; do
                    echo "-A FORWARD $p $sub -p tcp --tcp-flags SYN,RST SYN -m comment --comment $TAG -j TCPMSS --clamp-mss-to-pmtu"
                  done ;;
        esac
      done < "$BASE/fw.nat"
    fi
    echo COMMIT
  done | awk '/^[*]/ { cab = $0; n = 0; next } /^COMMIT/ { if (n) print; next } { if (!n++) print cab; print }'   # sin tablas vacias
}

reglas() {   # quita y vuelve a poner las reglas del panel, al principio de las cadenas
  local ipt pl
  for ipt in iptables ip6tables; do
    command -v $ipt >/dev/null 2>&1 || continue
    $ipt -w -S INPUT >/dev/null 2>&1 || continue
    pl=$(plan $ipt)
    [[ -z $pl ]] || $ipt-restore -w --noflush <<< "$pl" >/dev/null 2>&1 || una_a_una $ipt
  done
}

una_a_una() {   # iptables|ip6tables  ->  lo mismo sin iptables-restore (version antigua, o un modulo que falta)
  local ipt=$1 p pr sub
  del_tagged $ipt filter INPUT; del_tagged $ipt filter FORWARD
  del_tagged $ipt nat POSTROUTING; del_tagged $ipt mangle FORWARD
  if [[ -s $BASE/fw.ports ]]; then
    while IFS=/ read -r p pr; do
      [[ $p =~ ^[0-9]+$ && $pr =~ ^(tcp|udp)$ ]] || continue
      $ipt -w -I INPUT -p "$pr" -m "$pr" --dport "$p" -m comment --comment $TAG -j ACCEPT 2>/dev/null \
        || $ipt -w -I INPUT -p "$pr" -m "$pr" --dport "$p" -j ACCEPT
    done < "$BASE/fw.ports"
  fi
  if [[ $ipt == iptables && -s $BASE/fw.nat ]]; then
    while read -r sub; do
      [[ $sub =~ ^[0-9./]+$ ]] || continue
      iptables -w -t nat -A POSTROUTING -s "$sub" ${DEV:+-o "$DEV"} -m comment --comment $TAG -j MASQUERADE
      iptables -w -I FORWARD -s "$sub" -m comment --comment $TAG -j ACCEPT
      iptables -w -I FORWARD -d "$sub" -m state --state RELATED,ESTABLISHED -m comment --comment $TAG -j ACCEPT
      for p in -s -d; do
        iptables -w -t mangle -A FORWARD "$p" "$sub" -p tcp --tcp-flags SYN,RST SYN \
          -m comment --comment $TAG -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null
      done
    done < "$BASE/fw.nat"
  fi
}

otros_firewalls() {   # ufw y firewalld (si estan activos): solo se agrega lo que falta (cada orden tarda)
  local st run perm p pr
  [[ -s $BASE/fw.ports ]] || return 0
  if command -v ufw >/dev/null 2>&1; then
    st=$(ufw status 2>/dev/null)
    if [[ $st == *'Status: active'* ]]; then
      while IFS=/ read -r p pr; do
        grep -qE "^$p(/$pr)?[[:space:]]+ALLOW[[:space:]]+Anywhere" <<< "$st" || ufw allow "$p/$pr" >/dev/null 2>&1
      done < "$BASE/fw.ports"
    fi
  fi
  if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
    run=" $(firewall-cmd --list-ports 2>/dev/null) "
    perm=" $(firewall-cmd --permanent --list-ports 2>/dev/null) "
    while IFS=/ read -r p pr; do
      [[ $run == *" $p/$pr "* ]] || firewall-cmd -q --add-port="$p/$pr" 2>/dev/null
      [[ $perm == *" $p/$pr "* ]] || firewall-cmd -q --permanent --add-port="$p/$pr" 2>/dev/null
    done < "$BASE/fw.ports"
    if [[ -s $BASE/fw.nat ]]; then
      firewall-cmd -q --query-masquerade 2>/dev/null || firewall-cmd -q --add-masquerade
      firewall-cmd -q --permanent --query-masquerade 2>/dev/null || firewall-cmd -q --permanent --add-masquerade
    fi
  fi
}

apply() {
  DEV=$(ip -4 route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit }}')
  [[ -s $BASE/fw.nat ]] && sysctl -qw net.ipv4.ip_forward=1
  # si las reglas ya estan tal como se aplicaron, no se tocan (quitarlas y ponerlas deja un hueco)
  if [[ ! -s $STATE || $(< "$STATE") != "$(huella)" ]]; then
    reglas
    { [[ -d ${STATE%/*} ]] || mkdir -m 700 "${STATE%/*}"; } 2>/dev/null && huella 2>/dev/null > "$STATE"
  fi
  otros_firewalls
  return 0
}

udpclean() {   # puerto
  local ipt r p=$1
  [[ $p =~ ^[0-9]+$ ]] || return 0
  for ipt in iptables ip6tables; do
    command -v $ipt >/dev/null 2>&1 || continue
    $ipt -w -t nat -S PREROUTING 2>/dev/null | grep -E -- "-p udp .*-j DNAT --to-destination :$p\$" |
      sed 's/^-A /-D /' | while read -r r; do $ipt -w -t nat $r 2>/dev/null; done
    $ipt -w -S INPUT 2>/dev/null | grep -E -- "^-A INPUT -p udp -m udp --dport $p -j ACCEPT\$" |
      sed 's/^-A /-D /' | while read -r r; do $ipt -w $r 2>/dev/null; done
  done
  return 0
}

udpfin() {   # EXIT_CODE y EXIT_STATUS los pone systemd; detenerlo o reiniciarlo no cuenta, ni quedarse sin puerto o sin RAM
  local f=/run/vpspanel/udp.fin t
  case ${EXIT_CODE:-}-${EXIT_STATUS:-} in
    exited-2|killed-SEGV|killed-ABRT|killed-BUS|killed-ILL|killed-FPE|killed-TRAP|dumped-*) ;;
    *) return 0 ;;
  esac
  mkdir -p /run/vpspanel; t=$(date +%s); echo "$t" >> "$f"
  (( $(awk -v t="$t" '$1 > t - 600' "$f" | wc -l) >= 3 )) || return 0
  rm -f "$f"; touch "$BASE/motor.off.udp"
  echo "$(date '+%F %T') udp-custom se rompio 3 veces en 10 minutos: sigue sin el acelerador (REPARAR lo vuelve a activar)" >> /var/log/vpspanel/watchdog.log
}

case ${1:-} in
  apply)    apply ;;
  clear)    clear_rules; rm -f "$STATE" ;;
  udpclean) udpclean "${2:-}" ;;
  udpfin)   udpfin ;;
  *) echo "uso: vps-fw apply|clear|udpclean PUERTO"; exit 1 ;;
esac
EOF
  chmod 755 /usr/local/bin/vps-fw
  cat > /etc/systemd/system/vps-firewall.service <<'EOF'
[Unit]
Description=VPS Panel - puertos de los protocolos en el firewall
After=network-pre.target netfilter-persistent.service ufw.service firewalld.service nftables.service
Wants=network-pre.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/vps-fw apply
ExecReload=/usr/local/bin/vps-fw apply

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable vps-firewall >/dev/null 2>&1
}

helper_put() {   # nombre  (contenido por la entrada)  ->  /usr/local/bin/nombre, de una vez
  local t rc=1
  t=$(mktemp) || return 1
  cat > "$t" && [[ -s $t ]] && tool_put "$t" "/usr/local/bin/$1" && rc=0
  rm -f "$t"
  return $rc
}

install_helpers() {
  local rc=0
  helper_put vps-sessions <<'EOF' || rc=1
#!/bin/bash
# Sesiones SSH y Dropbear activas, una por linea: "usuario pid segundos"
R=/run/vpspanel
export LC_ALL=C
P=$(ps -eo user:32=,pid=,etimes=,comm= 2>/dev/null)              # :32 = nombre entero (sin eso, "legenda+": no contaba ni se limitaba)
# OpenSSH: el proceso de cada sesion corre como el usuario.
awk '($4=="sshd" || $4=="sshd-session") && $1!="root" && $1!="sshd" {print $1, $2, $3}' <<< "$P"
# Dropbear: las sesiones de solo tunel siguen como root; el usuario sale del journal
# ("dropbear[PID]: ... auth succeeded for 'usuario'"; con el programa anterior, "[PID] ..." dentro del
# mensaje). Solo se leen las lineas nuevas desde la ultima vez
# (cursor del journal); las sesiones vivas se recuerdan en $R y se comprueba que cada PID siga
# siendo el mismo proceso (momento de inicio en /proc/PID/stat).
D=$(awk '$4=="dropbear" {print $2, $3}' <<< "$P")
[[ -n $D ]] || exit 0
M=/dev/null N=/dev/null CF=/dev/null C=
J='-u vps-dropbear -u vps-wsepro -u vps-ws -u vps-socks -u vps-stunnel -u vps-hcrssh'      # quien lanza Dropbear en este VPS
if { [[ -d $R ]] || mkdir -m 700 "$R" || [[ -d $R ]]; } 2>/dev/null && { exec 9>> "$R/sessions.lock"; } 2>/dev/null; then
  flock -w 20 9
  M=$R/dropbear.map N=$R/dropbear.new CF=$R/dropbear.cursor
  [[ -s $CF ]] && read -r C < "$CF"
fi
if [[ -n $C ]]; then
  L=$(journalctl -q $J --after-cursor="$C" --show-cursor -o short 2>/dev/null) || C=
fi
# primera vez (o cursor ilegible: journal borrado o rotado): se revisan los ultimos 3 dias
[[ -n $C ]] || L=$(journalctl -q $J --since "-3 days" --show-cursor -o short 2>/dev/null)
awk -v live="$D" -v map="$M" -v new="$N" -v cf="$CF" '
  function inicio(p,   f, l, a) {          # momento de inicio del proceso (campo 22 de /proc/PID/stat)
    f = "/proc/" p "/stat"; l = ""
    if ((getline l < f) <= 0) l = ""
    close(f); sub(/^.*\) /, "", l); split(l, a, " "); return a[20]
  }
  BEGIN {
    n = split(live, v, "\n"); for (i = 1; i <= n; i++) { split(v[i], x, " "); age[x[1]] = x[2] }
    while ((getline l < map) > 0) { split(l, x, " "); if (x[1] in age) { ini[x[1]] = x[2]; usr[x[1]] = x[3] } }
    close(map)
  }
  /^-- cursor: / { c = substr($0, 12); next }
  / [^ ]+\[[0-9]+\]: .*auth succeeded for \047[^\047]+\047/ {
    match($0, /\[[0-9]+\]: /); p = substr($0, RSTART + 1, RLENGTH - 4); u = substr($0, RSTART + RLENGTH)
    if (match(u, /^\[[0-9]+\] /)) p = substr(u, 2, RLENGTH - 3)       # -E: el PID de la sesion va dentro del mensaje
    if (!(p in age)) next
    u = $0; sub(/^.*auth succeeded for \047/, "", u); sub(/\047.*$/, "", u)
    usr[p] = u; ini[p] = inicio(p)
  }
  END {
    printf "" > new
    for (p in usr) if (ini[p] != "" && ini[p] == inicio(p)) { print p, ini[p], usr[p] > new; print usr[p], p, age[p] }
    if (c != "") print c > cf
  }' <<< "$L"
[[ $N == /dev/null ]] || mv -f "$N" "$M"
EOF
  helper_put vps-limiter <<'EOF' || rc=1
#!/bin/bash
# Limita conexiones simultaneas por usuario (SSH/Dropbear): se quedan las mas antiguas. Una sesion
# de mas solo se corta cuando ya lleva GRACE segundos: al reconectar, la sesion anterior (caida)
# tarda hasta 90-120 s en cerrarse y la nueva no debe cortarse mientras tanto.
DB=/etc/vpspanel/users.db
GRACE=130
[[ -e /etc/systemd/system/vps-hcr.service ]] && GRACE=170        # HCR guarda hasta 150 s la sesion de un movil que se fue
export LC_ALL=C
[[ -s $DB ]] || exit 0
grep -qE '\|[0-9]*[1-9][0-9]*$' "$DB" || exit 0                  # nadie tiene limite
S=$(/usr/local/bin/vps-sessions)
[[ -n $S ]] || exit 0
mapfile -t K < <(sort -k3,3rn <<< "$S" | awk -v g="$GRACE" -v db="$DB" '
  BEGIN { while ((getline l < db) > 0) { split(l, a, "|"); if (a[1] != "" && a[4] + 0 > 0) lim[a[1]] = a[4] + 0 } }
  $1 in lim { if (++n[$1] > lim[$1] && $3 + 0 >= g) print $2 }')
(( ${#K[@]} )) && kill -9 "${K[@]}" 2>/dev/null
exit 0
EOF

  helper_put vps-cortar <<'EOF' || rc=1
#!/bin/bash
# vps-cortar USUARIO...   cierra TODAS las conexiones de esos usuarios. Se usa cuando la cuenta ya no existe, esta bloqueada o
# tiene otra clave. Sus sesiones SSH y Dropbear se cierran una a una. UDP Custom y V2Ray no saben cortar a un solo usuario (y
# OpenVPN no vuelve a pedir la clave hasta pasada una hora): se reinician, y los demas entran otra vez solos en 1-2 segundos.
S=$(/usr/local/bin/vps-sessions 2>/dev/null)
for u in "$@"; do
  [[ $u =~ ^[a-z_][a-z0-9_-]*$ ]] || continue
  i=$(id -u "$u" 2>/dev/null) && (( i < 1000 || i >= 60000 )) && continue        # nunca root ni cuentas del sistema
  awk -v u="$u" '$1 == u {print $2}' <<< "$S" | xargs -r kill -9 2>/dev/null
  [[ -z $i ]] || pkill -KILL -u "$u" 2>/dev/null
  for x in server server-udp; do
    grep -qs "^CLIENT_LIST,$u," "/run/openvpn-server/status-$x.log" && systemctl try-restart "openvpn-server@$x" 2>/dev/null
  done
done
for x in udp-custom v2ray; do systemctl try-restart "$x" 2>/dev/null; done
exit 0
EOF

  helper_put vps-cleanup <<'EOF' || rc=1
#!/bin/bash
# Elimina cuentas SSH y V2Ray vencidas. Una cuenta vence a las 00:00 UTC de su fecha (igual que
# en la tabla de cuentas del panel, donde ya sale en rojo). Las cuentas de prueba vencen a la hora
# exacta de users.exp (usuario|segundos): en ese momento pasan a ser cuentas vencidas normales.
#   vps-cleanup          a mano (ELIMINAR USUARIOS VENCIDOS)
#   vps-cleanup --auto   cada minuto desde cron. Con la eliminacion automatica desactivada
#                        (/etc/vpspanel/autodel.off) las vencidas quedan bloqueadas, sin borrarse.
# Nunca toca root ni cuentas del sistema (UID fuera de 1000-59999), aunque esten en users.db.
BASE=/etc/vpspanel
DB=$BASE/users.db
PX=$BASE/users.exp
V2DB=$BASE/v2ray.db
V2CFG=/usr/local/etc/v2ray/config.json
LEG=$BASE/legendario.db                                      # usuarios legendarios: los usan cientos de personas a la vez
LKD=$BASE/vencidas                                           # cuentas que se bloquearon aqui al vencer
exec 9>"$BASE/cleanup.lock"
if [[ ${1:-} == --auto ]]; then flock -n 9 || exit 0; else flock -w 30 9; fi
today=$(date -u +%F)
now=$(date +%s)
vencida() { [[ $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && ! $1 > $today ]]; }   # fecha <= hoy (UTC)
normal() { local i; i=$(id -u "$1" 2>/dev/null) || return 0; (( i >= 1000 && i < 60000 )); }   # no existe o UID normal
rewrite() {   # archivo comando [args]  ->  reemplazo atomico: la base nunca queda a medias
  local f=$1 t; shift
  t=$(mktemp "$BASE/.tmp-XXXXXX") || return 1
  if "$@" < "$f" > "$t"; then chmod 600 "$t"; mv -f "$t" "$f" && return 0; fi
  rm -f "$t"; return 1
}
# Cuentas de prueba que llegaron a su hora: fecha = hoy (vencida) y el sistema las bloquea
if [[ -s $PX ]]; then
  while IFS='|' read -r u t; do
    [[ $u =~ ^[a-z_][a-z0-9_-]*$ && $t =~ ^[0-9]+$ ]] && (( t <= now )) || continue
    if grep -q "^${u}|" "$DB" 2>/dev/null; then
      rewrite "$DB" awk -F'|' -v OFS='|' -v u="$u" -v d="$today" '$1 == u {$3 = d} 1'
      normal "$u" && usermod -e "$today" "$u" >/dev/null 2>&1
      logger -t vpspanel "cuenta de prueba vencida: $u"
    fi
    rewrite "$PX" awk -F'|' -v u="$u" '$1 != u'
  done < "$PX"
fi
# V2Ray: iguala su lista con la del panel (cuentas creadas por fuera, vencidas...) si alguna cambio o si empezo otro dia
v2_iguala() {
  local m=/run/vpspanel/v2.sync d=/run/vpspanel/v2.dia visto=''
  [[ -f $V2CFG && -x /usr/local/bin/vps-v2user ]] || return 0
  { read -r visto < "$d"; } 2>/dev/null
  [[ -f $m && ! $V2CFG -nt $m && ! $V2DB -nt $m && $visto == "$today" ]] && return 0
  exec 9>&-                                                  # vps-v2user toma el mismo candado
  /usr/local/bin/vps-v2user iguala 2>&1 | logger -t vpspanel
  { [[ -d /run/vpspanel ]] || mkdir -m 700 /run/vpspanel; echo "$today" > "$d"; } 2>/dev/null
}
es_leg() { grep -qxF -- "$1" "$LEG" 2>/dev/null; }
S='' legs=()                                                 # legs: legendarios que acaban de vencer (ver vps-cortar)
cierra() {   # usuario -> corta sus sesiones SSH y Dropbear (Dropbear corre como root)
  local pids
  [[ -n $S ]] || S=$(/usr/local/bin/vps-sessions 2>/dev/null)
  pids=$(awk -v u="$1" '$1==u {print $2}' <<< "$S")
  [[ -n $pids ]] && kill -9 $pids 2>/dev/null
  pkill -KILL -u "$1" 2>/dev/null
}
echa() { (( ${#legs[@]} )) && /usr/local/bin/vps-cortar "${legs[@]}"; }          # a todos los que usaban un legendario vencido
if [[ -s $LKD ]]; then                                       # bloqueadas al vencer que ya se renovaron: vuelven a entrar
  while read -r u; do
    e=$(awk -F'|' -v u="$u" '$1 == u {print $3; exit}' "$DB" 2>/dev/null)
    [[ -n $e ]] && vencida "$e" && continue
    [[ -n $e ]] && normal "$u" && usermod -U "$u" >/dev/null 2>&1
    rewrite "$LKD" awk -v u="$u" '$0 != u'
  done < <(cat "$LKD")
fi
if [[ ${1:-} == --auto && -f $BASE/autodel.off ]]; then      # las vencidas quedan bloqueadas, sin borrarse
  while IFS='|' read -r u p e l || [[ -n $u ]]; do
    [[ $u =~ ^[a-z_][a-z0-9_-]*$ ]] && vencida "$e" && normal "$u" || continue
    # SSH mira la fecha de la cuenta; UDP Custom solo la clave: sin cerrarla, una cuenta vencida seguia entrando por UDP
    grep -qs "^$u:[^!*]" /etc/shadow || continue             # ya esta cerrada
    usermod -L "$u" >/dev/null 2>&1 || continue
    echo "$u" >> "$LKD"; chmod 600 "$LKD"
    cierra "$u"
    es_leg "$u" && legs+=("$u")
    logger -t vpspanel "cuenta vencida bloqueada: $u (vencia $e)"
  done < <(cat "$DB" 2>/dev/null)
  v2_iguala
  echa
  exit 0
fi
if [[ -s $DB ]]; then
  while IFS='|' read -r u p e l || [[ -n $u ]]; do
    [[ $u =~ ^[a-z_][a-z0-9_-]*$ ]] && vencida "$e" || continue
    if ! normal "$u"; then logger -t vpspanel "no se elimina $u: es una cuenta del sistema"; continue; fi
    usermod -L "$u" >/dev/null 2>&1                           # nadie mas entra con esa cuenta
    cierra "$u"
    userdel -f "$u" 2>/dev/null
    if ! id "$u" >/dev/null 2>&1; then                       # si no se pudo, se reintenta al minuto
      rewrite "$DB" awk -F'|' -v u="$u" '$1 != u'
      [[ -s $PX ]] && rewrite "$PX" awk -F'|' -v u="$u" '$1 != u'
      es_leg "$u" && { legs+=("$u"); rewrite "$LEG" awk -v u="$u" '$0 != u'; }
      logger -t vpspanel "cuenta SSH vencida eliminada: $u (vencia $e)"
    fi
  done < "$DB"
fi
if [[ -s $V2DB ]] && awk -F'|' -v h="$today" '$3 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\r?$/ && substr($3, 1, 10) <= h { v = 1 } END { exit !v }' "$V2DB"; then
  exec 9>&-                                                  # vps-v2user toma el mismo candado
  while IFS='|' read -r n id e || [[ -n $n ]]; do
    [[ -n $n ]] && vencida "${e%$'\r'}" || continue
    if [[ -f $V2CFG ]]; then /usr/local/bin/vps-v2user borra "$n" >/dev/null 2>&1        # sin reiniciar: no corta a los demas
    else rewrite "$V2DB" awk -F'|' -v n="$n" '$1 != n'; fi &&
      logger -t vpspanel "cuenta V2Ray vencida eliminada: $n (vencia $e)"
  done < <(cat "$V2DB")
fi
v2_iguala
echa                                                         # al final: cuando ya nadie puede volver a entrar con ella
exit 0
EOF

  helper_put vps-v2user <<'EOF' || rc=1
#!/usr/bin/env python3
"""vps-v2user: cuentas de V2Ray de VPS PANEL. Cambia v2ray.db, config.json y el V2Ray en marcha a la vez (nadie se
desconecta) y con el mismo candado que el panel y vps-cleanup.

  vps-v2user iguala                      pone de acuerdo v2ray.db y config.json (ver v2_sync en el panel)
  vps-v2user crea NOMBRE UUID FECHA      cuenta nueva
  vps-v2user borra NOMBRE                la quita de todas partes
  vps-v2user renueva NOMBRE FECHA        cambia su vencimiento (y V2Ray la vuelve a aceptar si estaba vencida)
  vps-v2user clientes                    las cuentas vigentes, en JSON (para escribir config.json de nuevo)
  vps-v2user alta NOMBRE UUID | baja NOMBRE     solo en el V2Ray en marcha (0 si V2Ray lo confirmo)
  vps-v2user quita ENTRADA               igual, con una entrada entera (un puerto): las demas ni se enteran

Las lineas de v2ray.db que no se entienden se conservan tal cual."""
import fcntl
import json
import os
import re
import sys
import tempfile
import time

BASE = os.environ.get("VPSPANEL_BASE", "/etc/vpspanel")
DB = BASE + "/v2ray.db"
LOCK = BASE + "/cleanup.lock"
CFG = os.environ.get("VPS_V2CFG", "/usr/local/etc/v2ray/config.json")
MARK = os.environ.get("VPSPANEL_RUN", "/run/vpspanel") + "/v2.sync"
SOCK = "/run/v2ray/api.sock"
CMD = "v2ray.core.app.proxyman.command."
GEMELA = "vless-legendario"             # segunda entrada (modo del usuario legendario): siempre con las mismas cuentas que VMess
FECHA = re.compile(r"\d{4}-\d\d-\d\d$")


# ---- V2Ray en marcha (gRPC por el socket de su API) ----
def campo(n, dato):                     # campo de longitud variable de protobuf
    if isinstance(dato, str):
        dato = dato.encode()
    out, k = bytes([n << 3 | 2]), len(dato)
    while k > 127:
        out += bytes([k & 127 | 128])
        k >>= 7
    return out + bytes([k]) + dato


def tipo(nombre, dato):
    return campo(1, "types.v2fly.org/" + nombre) + campo(2, dato)


def en_marcha(op, entrada):
    return llama("AlterInbound", campo(1, entrada) + campo(2, op))


def llama(metodo, m):
    import subprocess
    if not os.path.exists(SOCK):
        return False
    r = subprocess.run(["curl", "-sS", "-m", "5", "--unix-socket", SOCK, "--http2-prior-knowledge", "-D", "-", "-o", "/dev/null",
                        "-H", "content-type: application/grpc", "-H", "te: trailers", "--data-binary", "@-",
                        "http://localhost/" + CMD + "HandlerService/" + metodo],
                       input=b"\0" + len(m).to_bytes(4, "big") + m, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return b"grpc-status: 0" in r.stdout


def alta(nombre, uuid, entrada="vmess"):
    cuenta = tipo("v2ray.core.proxy.%s.Account" % entrada[:5], campo(1, uuid))            # vmess o vless
    return en_marcha(tipo(CMD + "AddUserOperation", campo(1, campo(2, nombre) + campo(3, cuenta))), entrada)


def baja(nombre, entrada="vmess"):
    return en_marcha(tipo(CMD + "RemoveUserOperation", campo(1, nombre)), entrada)


# ---- Las dos listas ----
def leer_db():
    try:
        with open(DB, encoding="utf-8", errors="surrogateescape") as f:
            return [l.rstrip("\r") for l in f.read().split("\n") if l.strip()]
    except FileNotFoundError:
        return []


def escribir(ruta, texto, modo=None):   # de una sola vez: un corte nunca la deja a medias (V2Ray corre como nobody: mismo dueno y permisos)
    ruta = os.path.realpath(ruta)
    fd, t = tempfile.mkstemp(prefix=".tmp-", dir=os.path.dirname(ruta))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", errors="surrogateescape") as f:
            f.write(texto)
            f.flush()
            os.fsync(f.fileno())
        if modo is None:
            st = os.stat(ruta)
            os.chown(t, st.st_uid, st.st_gid)
            modo = st.st_mode & 0o7777
        os.chmod(t, modo)
        os.replace(t, ruta)
    except BaseException:
        os.unlink(t)
        raise


def nombre_libre(quiere, uuid, usados):
    n = re.sub(r"[^a-z0-9_-]", "", quiere.lower().split("@")[0])[:28]
    if not re.match(r"[a-z_][a-z0-9_-]{2,}$", n):
        n = "v2-" + re.sub(r"[^a-z0-9]", "", uuid.lower())[:6]
    base, k = n, 2
    while n in usados:
        n = "%s-%d" % (base[:27], k)
        k += 1
    return n


def marcar(inicio):                      # revisado: hasta que cambie alguno de los dos archivos no hay nada que hacer
    try:
        os.makedirs(os.path.dirname(MARK), mode=0o700, exist_ok=True)
        open(MARK, "a").close()
        t = max([inicio] + [os.stat(f).st_mtime for f in (CFG, DB) if os.path.exists(f)])
        os.utime(MARK, (t, t))
    except OSError:
        pass


def iguala(crea=None, borra=None, renueva=None):
    with open(LOCK, "a") as candado:
        fcntl.flock(candado, fcntl.LOCK_EX)
        inicio = time.time()
        try:
            with open(CFG, encoding="utf-8") as f:
                cfg = json.load(f)
        except FileNotFoundError:                # V2Ray desinstalado: solo cambia la lista del panel
            cfg = {"inbounds": [{"protocol": "vmess"}]}
        except ValueError:
            print("config.json no es JSON valido: no se toca")
            marcar(inicio)
            return 1
        entrada = [i for i in cfg.get("inbounds") or [] if i.get("protocol") == "vmess"]
        if not entrada:
            print("config.json no tiene una entrada vmess: no se toca")
            marcar(inicio)
            return 1 if crea or borra or renueva else 0
        ajustes = entrada[0].setdefault("settings", {})
        clientes = [c for c in ajustes.get("clients") or [] if isinstance(c, dict)]
        lineas = leer_db()
        db = {}                                  # nombre -> [uuid, fecha, numero de linea]
        for i, l in enumerate(lineas):
            p = l.split("|")
            if len(p) >= 2 and p[0] and p[1]:
                db.setdefault(p[0], [p[1], p[2] if len(p) > 2 else "-", i])
        if crea:
            if crea[0] in db or any(c.get("email") == crea[0] for c in clientes):
                print("ya existe: " + crea[0])
                return 1
            db[crea[0]] = [crea[1], crea[2], len(lineas)]
            lineas.append("|".join(crea))
        if renueva:
            if renueva[0] not in db:
                print("no existe: " + renueva[0])
                return 1
            v = db[renueva[0]]
            p = (lineas[v[2]].split("|") + [""])[:3]
            p[2] = v[1] = renueva[1]
            lineas[v[2]] = "|".join(p)
        # la misma cuenta se reconoce por su uuid; el nombre dentro de V2Ray (email) puede ser otro y no se toca
        id_de = lambda c: str(c.get("id", "")).lower()
        correo = lambda c: str(c.get("email") or "")
        dueno = {v[0].lower(): n for n, v in db.items()}
        for c in clientes:
            n = correo(c)
            if id_de(c) in dueno or not id_de(c):
                continue
            if borra and n == borra:
                continue
            n = nombre_libre(n, id_de(c), db)                      # creada fuera del panel: entra en la lista
            db[n] = [str(c["id"]), "-", len(lineas)]
            lineas.append("%s|%s|-" % (n, c["id"]))
            print("estaba en V2Ray y no en el panel: " + n)
            dueno[id_de(c)] = n
        hoy = time.strftime("%Y-%m-%d", time.gmtime())
        fuera = {n for n, v in db.items() if FECHA.match(v[1]) and v[1] <= hoy}         # vencidas
        if borra:
            fuera.add(borra)
            if borra in db:
                lineas[db[borra][2]] = None
        quedan, altas, reinicia = [], [], False
        for c in clientes:
            n = dueno.get(id_de(c))
            if n in fuera or (borra and correo(c) == borra):
                print("fuera de V2Ray: " + (n or correo(c)))
                if not (correo(c) and baja(correo(c))):
                    reinicia = True              # sin nombre, o V2Ray no lo confirmo: se quita al reiniciar
                continue
            if not correo(c) and n:
                c = dict(c, email=n)             # con nombre se podra quitar sin reiniciar
            quedan.append(c)
        hay = {id_de(c) for c in quedan}
        for n in [x[0] for x in (crea, renueva) if x]:             # solo la que se crea o se renueva: nada vuelve a entrar solo
            u = db[n][0]
            if n not in fuera and u.lower() not in hay:
                quedan.append({"id": u, "alterId": 0, "email": n})
                altas.append((n, u))
                print("alta en V2Ray: " + n)
        texto = "".join(l + "\n" for l in lineas if l is not None)
        cambia, sobran, faltan = quedan != ajustes.get("clients"), [], []
        ajustes["clients"] = quedan
        for i in cfg.get("inbounds") or []:
            if i.get("tag") == GEMELA:
                quiere = [{k: c[k] for k in ("id", "email") if c.get(k)} for c in quedan]
                tiene = i.setdefault("settings", {}).get("clients") or []
                sobran, faltan = [c for c in tiene if c not in quiere], [c for c in quiere if c not in tiene]
                cambia, i["settings"]["clients"] = cambia or quiere != tiene, quiere
        if os.path.exists(CFG) and cambia:
            escribir(CFG, json.dumps(cfg, indent=2, ensure_ascii=False) + "\n")
        try:
            with open(DB, encoding="utf-8", errors="surrogateescape", newline="") as f:
                igual = f.read() == texto
        except FileNotFoundError:
            igual = False
        if not igual:                            # la base al final: si algo fallo antes, la proxima vez se vuelve a igualar
            escribir(DB, texto, 0o600)
        hecho = [alta(n, u) for n, u in altas] + [bool(correo(c)) and baja(correo(c), GEMELA) for c in sobran]
        hecho += [bool(correo(c)) and alta(correo(c), c["id"], GEMELA) for c in faltan]
        if reinicia or not all(hecho):
            os.system("systemctl try-restart v2ray")
        marcar(inicio)
    return 0


def clientes():
    # cuentas vigentes de v2ray.db para escribir la configuracion de nuevo; cada una conserva su nombre dentro de V2Ray
    try:
        with open(CFG, encoding="utf-8") as f:
            entrada = [i for i in json.load(f)["inbounds"] if i.get("protocol") == "vmess"][0]
            de = {str(c.get("id", "")).lower(): c for c in entrada["settings"]["clients"]}
    except (OSError, ValueError, LookupError, AttributeError, TypeError):
        de = {}
    hoy, out, vistos = time.strftime("%Y-%m-%d", time.gmtime()), [], set()
    for p in (l.split("|") for l in leer_db()):
        if len(p) < 2 or not p[0] or not p[1] or p[1].lower() in vistos or (len(p) > 2 and FECHA.match(p[2]) and p[2] <= hoy):
            continue
        vistos.add(p[1].lower())
        out.append({"id": p[1], "alterId": 0, "email": str(de.get(p[1].lower(), {}).get("email") or p[0])})
    print(",".join(json.dumps(c, ensure_ascii=False, separators=(",", ":")) for c in out))
    return 0


def main(a):
    if a == ["iguala"]:
        return iguala()
    if a == ["clientes"]:
        return clientes()
    if len(a) == 4 and a[0] == "crea":
        return iguala(crea=a[1:])
    if len(a) == 2 and a[0] == "borra":
        return iguala(borra=a[1])
    if len(a) == 3 and a[0] == "renueva":
        return iguala(renueva=a[1:])
    if len(a) == 3 and a[0] == "alta":
        return 0 if alta(a[1], a[2]) else 1
    if len(a) == 2 and a[0] == "baja":
        return 0 if baja(a[1]) else 1
    if len(a) == 2 and a[0] == "quita":
        return 0 if llama("RemoveInbound", campo(1, a[1])) else 1
    print(__doc__)
    return 2


sys.exit(main(sys.argv[1:]))
EOF
  cat > /etc/cron.d/vpspanel <<'EOF'
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
* * * * * root /usr/local/bin/vps-limiter >/dev/null 2>&1
* * * * * root /usr/local/bin/vps-cleanup --auto >/dev/null 2>&1
* * * * * root [ -e /etc/vpspanel/watchdog.off ] || /usr/local/bin/vps-probe watch >/dev/null 2>&1
41 3 * * * root [ -x /usr/local/bin/vpspanel ] && /usr/local/bin/vpspanel --backup auto >/dev/null 2>&1
EOF
  chmod 644 /etc/cron.d/vpspanel
  systemctl enable --now cron >/dev/null 2>&1
  install_tools || rc=1
  install_firewall
  install_rollback
  (( rc )) || echo "$HELPERS_V" > "$BASE/.helpers"     # si algo no se pudo escribir, se reintenta
}

install_rollback() {   # vps-rollback: vuelve a la version anterior del panel (sirve aunque la nueva falle)
  cat > /usr/local/bin/vps-rollback <<'EOF'
#!/bin/bash
# vps-rollback: vuelve a una version anterior de VPS PANEL. Antes de cada actualizacion el panel
# guarda la version instalada en /var/backups/vpspanel/scripts. Usuarios y configuracion no cambian.
#   vps-rollback          instala la version guardada mas reciente que sea distinta de la actual
#   vps-rollback --list   muestra las versiones guardadas
D=/var/backups/vpspanel/scripts
T=/usr/local/bin/vpspanel
[[ $EUID -eq 0 ]] || { echo " Ejecuta como root."; exit 1; }
ver() { sed -n 's/^VERSION=\([0-9][0-9.]*\).*/\1/p' "$1" 2>/dev/null | head -1; }
mapfile -t L < <(ls -1t "$D"/vpspanel-*.sh 2>/dev/null)
if [[ ${1:-} == --list ]]; then
  (( ${#L[@]} )) || { echo " No hay versiones anteriores guardadas."; exit 0; }
  for f in "${L[@]}"; do
    m=''; cmp -s "$f" "$T" && m='  (la instalada)'
    printf ' %s  version %-6s %s%s\n' "$(date -r "$f" '+%d/%m/%Y %H:%M')" "$(ver "$f")" "${f##*/}" "$m"
  done
  exit 0
fi
for f in "${L[@]}"; do
  cmp -s "$f" "$T" && continue
  bash -n "$f" 2>/dev/null || continue                      # una copia danada no se instala
  if [[ -s $T ]]; then                                       # la actual tambien se guarda (para volver a ella)
    v=$(ver "$T"); c=$D/vpspanel-${v:-x}-$(sha256sum "$T" | cut -c1-12).sh
    if [[ -f $c ]]; then touch "$c"; else cp "$T" "$c.tmp" && chmod 600 "$c.tmp" && mv -f "$c.tmp" "$c"; fi
  fi
  if [[ -s /etc/vpspanel/legendario.on ]] && ! grep -q '^leg_desactivar()' "$f"; then
    echo " Esa version no conoce la preparacion para el usuario legendario: se quita antes..."
    bash -c 'VPSPANEL_SOURCE_ONLY=1 source "$1"; init_fs; load_ports; init_ui; init_env; leg_desactivar' _ "$T" >/dev/null 2>&1 </dev/null
  fi
  if install -m 755 "$f" "$T.rollback" && mv -f "$T.rollback" "$T"; then
    touch "$f"
    echo " Panel restaurado a la version $(ver "$f") (${f##*/})."
    echo " Usuarios y configuracion no cambian. Abre el panel con: vpspanel"
    exit 0
  fi
  rm -f "$T.rollback"; echo " No se pudo instalar ${f##*/}"; exit 1
done
echo " No hay una version anterior guardada."
exit 1
EOF
  chmod 755 /usr/local/bin/vps-rollback
}

# Eliminacion automatica de cuentas vencidas: activada por defecto (se apaga con autodel.off)
autodel_on() { [[ ! -f $BASE/autodel.off ]]; }

# Vigilante: levanta los servicios caidos y reinicia los que dejan de responder (watchdog.off lo apaga)
watchdog_on() { [[ ! -f $BASE/watchdog.off ]]; }

toggle_watchdog() {
  if watchdog_on; then
    touch "$BASE/watchdog.off"
    ok "Reparacion automatica DESACTIVADA"
    info "Los servicios caidos ya no se levantan solos (systemd si reinicia los que se cierran)."
  else
    rm -f "$BASE/watchdog.off"
    health_sync
    ok "Reparacion automatica ACTIVADA"
    info "Cada minuto se prueba cada servicio activo; si no responde 3 veces seguidas, se reinicia."
    info "Registro: $LOG_DIR/watchdog.log"
  fi
}

toggle_autodel() {
  if autodel_on; then
    touch "$BASE/autodel.off"
    ok "Eliminacion automatica de usuarios vencidos DESACTIVADA"
    info "Las cuentas vencidas quedan bloqueadas pero no se borran (ELIMINAR USUARIOS VENCIDOS)."
  else
    rm -f "$BASE/autodel.off"
    ok "Eliminacion automatica de usuarios vencidos ACTIVADA"
    /usr/local/bin/vps-cleanup --auto 2>/dev/null && info "Se revisaron las cuentas: las vencidas ya se eliminaron."
  fi
}

# Los proxies (vps-ws, vps-socks, vps-wsepro y el de SSL) cargan vps-proxy.py al arrancar. Si el archivo se
# renovo despues de que arrancaran, siguen con el motor anterior: se reinician solo esos (un corte de 1-2 s).
# La fecha del archivo es la de su ultimo cambio real (tool_put); se compara con la edad del proceso.
proxy_refresh() {
  local f=/usr/local/bin/vps-proxy.py par u r pid age fage fm
  [[ -n ${NOSTART:-} || ! -f $f ]] && return 0
  fm=$(stat -c %Y "$f" 2>/dev/null)
  [[ $fm =~ ^[0-9]+$ ]] || return 0
  fage=$(( $(date +%s) - fm ))
  for par in vps-ws:vps-ws vps-socks:vps-socks vps-wsepro:vps-wsepro vps-sslws:vps-stunnel; do
    u=${par%%:*}; r=${par#*:}                    # r: la unidad que se reinicia (SSL: stunnel arrastra a vps-sslws)
    grep -q "^ExecStart=$MOTOR " "/etc/systemd/system/$u.service" 2>/dev/null && continue       # no usa ese archivo
    systemctl is-active --quiet "$u" 2>/dev/null || continue
    pid=$(systemctl show -p MainPID "$u" 2>/dev/null | cut -d= -f2)
    [[ $pid =~ ^[1-9][0-9]*$ ]] || continue
    age=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
    [[ $age =~ ^[0-9]+$ ]] && (( age > fage )) || continue
    systemctl restart "$r" >> "$LOG" 2>&1
    logln "proxy reiniciado ($r): usaba un vps-proxy.py anterior"
  done
  return 0
}

# Instalaciones anteriores: se agrega a la configuracion existente solo lo nuevo (lo demas no se toca).
# Cada funcion devuelve 0 si cambio algo.
ssl_tune() {
  local f=$BASE/stunnel.conf t
  [[ -f $f ]] && ! grep -q '^sessionCacheTimeout' "$f" || return 1
  t=$(mktemp) || return 1
  { sed '/^\[/,$d' "$f"; ssl_opts; sed -n '/^\[/,$p' "$f"; } > "$t"
  cat "$t" > "$f"; rm -f "$t"
}
squid_tune() {
  local f=/etc/squid/squid.conf
  grep -q '^# VPS PANEL' "$f" 2>/dev/null && ! grep -q '^pinger_enable' "$f" || return 1
  grep -q '^client_lifetime' "$f" || printf '%s\n' 'client_lifetime 7 days' 'max_filedescriptors 65535' >> "$f"
  squid_ligero >> "$f"
  squid_dropin
}
go_tune() {   # archivo de la unidad, % de RAM  ->  deja en la unidad la linea de go_env que toca (0 si la cambio)
  local e; e=$(go_env "$2")
  [[ -n $e && -f $1 ]] && ! grep -qxF "$e" "$1" || return 1
  sed -i -e '/^Environment=.*GOMEMLIMIT/d' -e "0,/^ExecStart=/s//$e\nExecStart=/" "$1" && systemctl daemon-reload
}
ram_new() {   # 0 si la RAM del VPS cambio mas de un 20 % (otro plan) desde que se calcularon los ajustes que dependen de ella
  local a='' r
  { read -r a < "$BASE/.ram"; } 2>/dev/null
  read -r _ r _ < /proc/meminfo
  [[ $a =~ ^[0-9]+$ && $r =~ ^[0-9]+$ ]] || { echo "$r" > "$BASE/.ram"; return 1; }
  (( r * 10 > a * 12 || r * 10 < a * 8 ))
}
v2ray_tune() {
  local u=/etc/systemd/system/v2ray.service rc=1
  v2_tune && rc=0
  if grep -qx 'Restart=on-failure' "$u" 2>/dev/null && grep -q '^ExecStart=/usr/local/bin/v2ray ' "$u"; then
    sed -i 's/^Restart=on-failure$/Restart=always/' "$u" && systemctl daemon-reload && rc=0
  fi
  if [[ -f $u ]] && grep -q '^ExecStart=/usr/local/bin/v2ray ' "$u" && ! grep -q '^RuntimeDirectory=' "$u"; then
    sed -i 's/^NoNewPrivileges=true$/&\nRuntimeDirectory=v2ray\nRuntimeDirectoryMode=0700/' "$u" && systemctl daemon-reload && rc=0
  fi
  go_tune "$u" 35 && rc=0
  v2_leg_unit && rc=0
  return $rc
}
ovpn_tune() {   # archivo red opciones...  ->  sin bloqueos al autenticar, mas clientes y colas mas largas
  local f=$1 net=$2 ver a o rc=1; shift 2
  grep -q '^# VPS PANEL' "$f" 2>/dev/null || return 1
  ver=$(openvpn --version 2>/dev/null | awk 'NR==1{print $2}'); ver=${ver:-2.4}
  a=$(ovpn_auth "$ver")
  if ! grep -q '^txqueuelen' "$f"; then
    sed -i -e "s/^data-ciphers AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC$/data-ciphers $(ovpn_ciphers)/" \
      -e "s/^server 10\\.8\\.[0-9.]* 255\\.255\\.255\\.0$/server ${net%/*} $OVPN_MASK/" -e "s/^max-clients 250$/max-clients $(ovpn_max)/" "$f" && rc=0
  fi
  if [[ -n ${RAM_NEW:-} ]] && ! grep -qx "max-clients $(ovpn_max)" "$f"; then
    sed -i -E "s/^max-clients (500|1500|4000)$/max-clients $(ovpn_max)/" "$f"; rc=0
  fi
  for o in "$@" 'txqueuelen 1000' "$a"; do
    [[ $o == fast-io ]] && dpkg --compare-versions "$ver" ge 2.7 && continue
    [[ -z $o ]] || grep -qx "$o" "$f" || { sed -i "0,/^plugin /s//$o\nplugin /" "$f"; rc=0; }
  done
  return $rc
}
openvpn_tune() { grep -q '^proto tcp' "$OVPN_DIR/server.conf" 2>/dev/null && ovpn_tune "$OVPN_DIR/server.conf" "$OVPN_NET" tcp-nodelay 'tcp-queue-limit 256'; }
ovpnudp_tune() { ovpn_tune "$OVPN_DIR/server-udp.conf" "$OVPN_UDP_NET" fast-io; }
slowdns_tune() { go_tune /etc/systemd/system/vps-slowdns.service 25; }
psiphon_tune() { go_tune /etc/systemd/system/vps-psiphon.service 30; }
svc_upgrade() {   # aplica los ajustes nuevos y reinicia solo los servicios que cambiaron (si estan activos)
  local k u keep=$LOG
  log_use sistema "Ajustes de los servicios"
  for k in ssl squid v2ray openvpn ovpnudp slowdns psiphon; do
    proto_installed "$k" || continue
    "${k}_tune" || continue
    u=$(svc_unit "$k")
    logln "$u: ajustes nuevos aplicados"
    [[ -n ${NOSTART:-} ]] || systemctl try-restart "$u" >> "$LOG" 2>&1
  done
  LOG=$keep
  return 0
}

helpers_update() {   # instalaciones anteriores o actualizadas: vps-cleanup, vps-rollback, el cron y el motor de los proxies
  [[ -f $BASE/.prep ]] || return 0
  local k usa='' v='' m
  { read -r v < "$BASE/.helpers"; } 2>/dev/null
  RAM_NEW=''; ram_new && RAM_NEW=1
  leg_check
  # al dia; salvo que el VPS tenga ahora otra RAM, o que el sistema haya subido de version (otro OpenSSL) y el motor ya
  # no arranque: entonces se compila de nuevo
  [[ $v == "$HELPERS_V" && -z $RAM_NEW ]] && { [[ ! -x $MOTOR || -f $BASE/motor.off ]] || motor_ok; } && return 0
  [[ -n ${IP:-} ]] || init_env
  install_helpers >/dev/null 2>&1
  grep -qs '^IPQoS none' /etc/ssh/sshd_config.d/00-vpspanel.conf && grep -qsx "LimitNOFILE=$SSH_NOFILE" "$SSH_DROP" ||
    cfg_ssh >/dev/null 2>&1
  for k in dropbear ws socks wsepro ssl badvpn hcr; do proto_installed "$k" && usa+=" $k"; done
  veil_installed && usa+=" veil"
  if [[ -n $usa ]]; then
    [[ $v == 8 ]] && rm -f "$BASE/motor.off"      # la 3.10.0 la ponia sola si su motor fallaba: se prueba el nuevo
    m=$(stat -c %Y "$MOTOR" 2>/dev/null)
    if install_motor; then
      if [[ ! $v =~ ^(9|1[0-3])$ || -n $RAM_NEW || $m != "$(stat -c %Y "$MOTOR")" ]]; then     # desde la 4.0.0 los proxies no cambian: ni se reinician
        info "Aplicando el motor nuevo a los proxies (se reconectan una vez)..."
        for k in $usa; do
          if [[ $k == veil ]]; then ( veil_fw_tool; veil_unit; veil_check || { touch "$BASE/motor.off.veil"; veil_unit; } ) >/dev/null 2>&1
          else apply_proto "$k" >/dev/null 2>&1; fi
        done
      fi
      motor_old_rm
    else
      proxy_python && uvloop_install              # antes de proxy_refresh: reinicia una sola vez
      apt_busy && rm -f "$BASE/.helpers"          # apt ocupado: se intenta la proxima vez
    fi
  fi
  [[ -n $RAM_NEW ]] && leg_on && netopt_on && { leg_red_off; netopt_apply quiet; }      # la memoria TCP va con la RAM
  [[ -f $V2VLESS ]] || v2_vless_fuera              # hasta la 4.3.1 se encendia solo
  svc_upgrade
  if proto_installed udp && [[ ! $v =~ ^1[0-3]$ || -n $RAM_NEW ]]; then          # desde la 4.1.0 no cambia nada: ni se reinicia
    [[ $v == "$HELPERS_V" ]] || info "Aplicando las mejoras de UDP Custom (se reconecta una vez)..."
    apply_proto udp >/dev/null 2>&1
    [[ -s $UDP_ACEL ]] || ! apt_busy || rm -f "$BASE/.helpers"      # sin compilador y apt ocupado: la proxima vez
  fi
  v2_sync
  fw_sync
  proxy_refresh
  read -r _ k _ < /proc/meminfo; echo "$k" > "$BASE/.ram"; RAM_NEW=''
  return 0
}

motor_old_rm() {   # el motor de la 3.10.0, cuando ya ningun servicio lo usa
  grep -qs "^ExecStart=$MOTOR_OLD " /etc/systemd/system/vps-*.service || rm -f "$MOTOR_OLD"
}

ssh_restart() { systemctl restart ssh >> "$LOG" 2>&1 || systemctl restart sshd >> "$LOG" 2>&1; }

# Compatibilidad con las apps de tunel: muchas usan librerias SSH antiguas (familia Ganymed/Trilead)
# que no conocen rsa-sha2-256/512. OpenSSH 8.8+ (Ubuntu 22.04, Debian 12...) ya no ofrece ssh-rsa:
# si el VPS solo tiene llave RSA (pasa en varias imagenes) la app falla con "Cannot negotiate,
# proposals do not match". Se crean las llaves que falten (ECDSA, ED25519) y se agregan con "+"
# ssh-rsa y el intercambio de claves SHA-1: las apps modernas siguen usando los algoritmos nuevos.
ssh_conf_others() {   # archivos de configuracion de sshd que no son del panel
  local c
  echo /etc/ssh/sshd_config
  for c in /etc/ssh/sshd_config.d/*.conf; do
    [[ -f $c && $c != */00-vpspanel.conf ]] && echo "$c"
  done
  return 0
}

ssh_hostkeys() {   # crea las llaves del servidor que falten; imprime HostKey si sshd no las cargaria solo
  local t f
  local -a cf
  mapfile -t cf < <(ssh_conf_others)
  for t in rsa ecdsa ed25519; do
    f=/etc/ssh/ssh_host_${t}_key
    if [[ ! -s $f ]]; then
      rm -f "$f" "$f.pub"
      ssh-keygen -q -t "$t" -N '' -f "$f" >> "$LOG" 2>&1 && logln "llave del servidor creada: $t"
    fi
  done
  # Con lineas HostKey en la configuracion no se usan las llaves por defecto: se agregan las que falten
  grep -qsE '^[[:space:]]*HostKey[[:space:]]' "${cf[@]}" || return 0
  for t in rsa ecdsa ed25519; do
    f=/etc/ssh/ssh_host_${t}_key
    [[ -s $f ]] || continue
    grep -qsE "^[[:space:]]*HostKey[[:space:]]+${f}[[:space:]]*\$" "${cf[@]}" || echo "HostKey $f"
  done
  return 0
}

ssh_legacy() {   # algoritmos extra con "+" (solo los que esta version de OpenSSH soporta)
  local q a
  local -a kex=()
  q=$(ssh -Q kex 2>/dev/null)
  for a in diffie-hellman-group14-sha1 diffie-hellman-group-exchange-sha1; do
    grep -qx "$a" <<< "$q" && kex+=("$a")
  done
  (( ${#kex[@]} )) && echo "KexAlgorithms +$(IFS=,; echo "${kex[*]}")"
  ssh -Q key 2>/dev/null | grep -qx ssh-rsa && echo "HostKeyAlgorithms +ssh-rsa"
  return 0
}

# sshd espera con un solo ppoll() a sus puertos y a un sitio por cada entrada que permite MaxStartups, este o no ocupado. Si
# son mas que su limite de archivos abiertos, el sistema rechaza la llamada y sshd la repite sin descanso: un nucleo al 100 % y
# ninguna conexion atendida. El limite y MaxStartups van siempre juntos.
SSH_NOFILE=65536
SSH_DROP=/etc/systemd/system/ssh.service.d/vpspanel.conf
ssh_limits() {
  local t
  printf -v t '[Service]\nTasksMax=infinity\nLimitNOFILE=%s' "$SSH_NOFILE"
  [[ -f $SSH_DROP && $(< "$SSH_DROP") == "$t" ]] && return 0
  mkdir -p "${SSH_DROP%/*}" && printf '%s\n' "$t" > "$SSH_DROP" && systemctl daemon-reload
}
ssh_archivos() {   # limite real del sshd en marcha: un contenedor u otro ajuste pueden dejarlo mas bajo de lo pedido
  local u p=''
  for u in ssh sshd; do
    p=$(systemctl show -p MainPID --value "$u" 2>/dev/null)
    [[ $p =~ ^[1-9][0-9]*$ ]] && break
  done
  [[ $p =~ ^[1-9][0-9]*$ ]] && awk '/^Max open files/ { print $4; exit }' "/proc/$p/limits" 2>/dev/null
}
ssh_entradas() { sshd -T 2>/dev/null | awk -v i="$1" '$1 == "maxstartups" { split($2, a, ":"); print a[i]; exit }'; }   # 1 o 3
ssh_cabe() {   # el sshd en marcha puede con sus MaxStartups
  local n m
  n=$(ssh_archivos); m=$(ssh_entradas 3)
  [[ $n =~ ^[0-9]+$ && $m =~ ^[0-9]+$ ]] || return 0                # no se puede comprobar
  (( n >= m + 16 ))
}
ssh_ajusta() {   # si no puede, las entradas bajan a lo que cabe: antes menos a la vez que SSH colgado
  local n
  ssh_cabe && return 0
  n=$(( $(ssh_archivos) - 16 )); (( n >= 16 )) || return 0
  sed -i "s/^MaxStartups .*/MaxStartups $(( n * 3 / 4 )):30:$n/" /etc/ssh/sshd_config.d/00-vpspanel.conf
  logln "sshd solo puede abrir $(( n + 16 )) archivos: MaxStartups baja a $n"
  ssh_restart
}

# Por cada conexion de un usuario, PAM abria una sesion completa (un systemd --user por usuario, unos 3 MB) y rehacia el
# mensaje de bienvenida del sistema. Las cuentas de tunel (shell /bin/false) no lo necesitan; las demas siguen igual.
ssh_pam() {
  local f=/etc/pam.d/sshd t l='session [success=done default=ignore] pam_succeed_if.so quiet shell = /bin/false # vpspanel'
  [[ -f $f ]] && ! grep -q '# vpspanel$' "$f" && [[ -n $(find /lib /usr/lib -name pam_succeed_if.so 2>/dev/null | head -1) ]] || return 0
  t=$(mktemp) || return 0
  awk -v l="$l" '!p && /^[ \t]*(session|@include[ \t]+common-session)/ { print l; p = 1 } { print } END { exit !p }' "$f" > "$t" &&
    [[ -s $t ]] && cat "$t" > "$f"
  rm -f "$t"
  return 0
}

ssh_startups() {   # entradas a la vez antes de que sshd empiece a rechazar (medido: con 300, de 700 a la vez se quedaban fuera 166)
  if leg_on; then echo "$(( LEG_N * 3 / 2 )):30:$(( LEG_N * 2 ))"; else echo 300:30:1000; fi
}
cfg_ssh() {
  local f=/etc/ssh/sshd_config.d/00-vpspanel.conf out hk lg
  rm -f "$RUN_DIR/ssh_ok"
  mkdir -p /etc/ssh/sshd_config.d
  [[ -d /run/sshd ]] || install -d -m 0755 -o root -g root /run/sshd   # sshd -t la exige (root, 0755)
  grep -qE '^\s*Include\s+/etc/ssh/sshd_config\.d' /etc/ssh/sshd_config \
    || sed -i '1i Include /etc/ssh/sshd_config.d/*.conf' /etc/ssh/sshd_config
  ssh_limits
  ssh_pam
  hk=$(ssh_hostkeys)
  lg=$(ssh_legacy)
  {
    echo "PasswordAuthentication yes"
    echo "AllowTcpForwarding yes"
    echo "PermitTunnel yes"
    echo "UseDNS no"
    echo "TCPKeepAlive yes"
    echo "ClientAliveInterval 30"
    echo "ClientAliveCountMax 3"
    echo "MaxSessions 100"
    echo "MaxStartups $(ssh_startups)"
    echo "LoginGraceTime 60"
    echo "Compression no"
    echo "IPQoS none"                                  # OpenSSH marcaba como "trafico de fondo" las sesiones con terminal o comando
    # OpenSSH 9.8 o mas nuevo castiga a la IP que falla la clave: SlowDNS y Squid entran a SSH desde 127.0.0.1, y un usuario
    # con la clave mal dejaba fuera a todos los demas. Las IP de fuera siguen castigadas igual.
    sshd -T 2>/dev/null | grep -q '^persourcepenalties' && echo "PerSourcePenaltyExemptList 127.0.0.0/8,::1/128"
    echo "Banner $(banner_path)"
    echo "# Compatibilidad con apps de tunel (librerias SSH antiguas)"
    [[ -n $hk ]] && echo "$hk"
    [[ -n $lg ]] && echo "$lg"
  } > "$f"
  if ! out=$(sshd -t 2>&1); then
    printf '%s\n' "$out" >> "$LOG"
    if [[ -n $lg ]]; then                                   # se reintenta sin los algoritmos extra
      sed -i '/^KexAlgorithms +/d; /^HostKeyAlgorithms +/d' "$f"
      sshd -t >/dev/null 2>&1 && warn "sshd no acepto los algoritmos de compatibilidad; se omiten."
    fi
  fi
  if ! out=$(sshd -t 2>&1); then
    printf '%s\n' "$out" >> "$LOG"
    err "Configuracion SSH invalida; se revierte. Detalle:"
    printf '%s\n' "$out" | gray_lines 6
    rm -f "$f"
    return 1
  fi
  # Lo que sshd usa de verdad: una linea "PasswordAuthentication no" antes del Include ganaria
  if [[ $(sshd -T 2>/dev/null | awk '$1=="passwordauthentication"{print $2; exit}') == no ]]; then
    sed -i -E 's/^[[:space:]]*(PasswordAuthentication[[:space:]]+no)/# \1   # desactivado por VPS PANEL/I' /etc/ssh/sshd_config
    logln "sshd_config: se comento PasswordAuthentication no"
  fi
  ssh_restart
  ssh_ajusta
  return 0
}

# ------------------------------ Instaladores --------------------------
mk_selfsigned() { # CN
  openssl req -x509 -nodes -newkey rsa:2048 -days 3650 -subj "/CN=${1:-localhost}" \
    -keyout "$BASE/key.tmp" -out "$BASE/crt.tmp" >/dev/null 2>&1 \
    && cat "$BASE/crt.tmp" "$BASE/key.tmp" > "$CERT"
  rm -f "$BASE/key.tmp" "$BASE/crt.tmp"
  chmod 600 "$CERT"
  is_on ssl && systemctl restart vps-stunnel
  return 0
}

inst_dropbear() {
  local k
  log_use dropbear "Instalar Dropbear"
  ensure_base || return 1
  need_port dropbear "$PORT_DROPBEAR" || return 1
  info "Instalando Dropbear..."
  # dropbear-bin: solo el programa (el paquete "dropbear" agrega dropbear-initramfs en algunas versiones)
  apt_i dropbear-bin || { warn "Se prueba con el paquete dropbear..."; apt_i dropbear; } || return 1
  systemctl disable --now dropbear >> "$LOG" 2>&1
  dropbear_keys || return 1
  grep -qx /bin/false /etc/shells || echo /bin/false >> /etc/shells
  install_motor
  unit_dropbear || return 1
  # si ya habia proxys instalados, pasan a contar con Dropbear (WS-ePro lo usa como destino; los demas, con poca RAM libre)
  for k in wsepro ws socks ssl squid; do apply_proto "$k" >/dev/null 2>&1; done
}

dropbear_keys() {   # llaves del servidor (Dropbear no las crea solo con dropbear-bin)
  local t f kg
  kg=$(command -v dropbearkey) || { err "No se encontro dropbearkey (paquete dropbear-bin incompleto)"; return 1; }
  mkdir -p /etc/dropbear
  for t in rsa ecdsa ed25519; do
    f=/etc/dropbear/dropbear_${t}_host_key
    [[ -s $f ]] && continue
    if [[ $t == rsa ]]; then "$kg" -t rsa -s 2048 -f "$f" >> "$LOG" 2>&1
    else "$kg" -t "$t" -f "$f" >> "$LOG" 2>&1 || rm -f "$f"; fi       # ed25519 no existe en 2019.78
  done
  [[ -s /etc/dropbear/dropbear_rsa_host_key || -s /etc/dropbear/dropbear_ecdsa_host_key ]] \
    || { err "No se pudieron crear las llaves de Dropbear"; show_tail "$LOG"; return 1; }
}

unit_dropbear() {   # servicio con el puerto y el banner actuales
  # KillMode=process: reiniciar Dropbear (puerto, banner) no corta a los usuarios conectados.
  # Dropbear solo admite 5 inicios de sesion a la vez por IP y 30 en total, y miles de moviles comparten la IP de su
  # operador: el motor atiende el puerto y le pasa cada conexion a un Dropbear propio, sin ese limite.
  local db; db=$(command -v dropbear || echo /usr/sbin/dropbear)
  if motor_use dropbear; then
    mkunit vps-dropbear "Dropbear SSH" \
      "$MOTOR proxy -n vps-dropbear -l $PORT_DROPBEAR -t $PORT_DROPBEAR -a $PORT_DROPBEAR -s 101 --directo$([[ -s $MOTOR_LIB ]] && echo " --vivero $MOTOR_LIB") --entrega $PORT_DROPBEAR:$(dropbear_inetd "$db")" \
      "KillMode=process"
  else
    mkunit vps-dropbear "Dropbear SSH" \
      "$db -F -E -R -p $PORT_DROPBEAR -W $(dropbear_win) -K 30 $(banner_opt)" \
      "KillMode=process"
  fi
  fw_sync
  motor_verify dropbear Dropbear unit_dropbear
}

inst_ssl() {
  log_use ssl "Instalar SSL"
  ensure_base || return 1
  need_port ssl "$PORT_SSL" || return 1
  info "Instalando SSL (stunnel)..."
  install_tools
  install_motor || uvloop_install
  [[ -s $CERT ]] || mk_selfsigned "$(get_host)"
  conf_ssl
}

ssl_opts() {   # sesiones TLS reutilizables (reconectar es mas rapido) y deteccion de clientes caidos
  printf '%s\n' 'sessionCacheTimeout = 3600' 'socket = l:SO_KEEPALIVE=1' 'socket = l:TCP_KEEPIDLE=60' \
    'socket = l:TCP_KEEPINTVL=30' 'socket = l:TCP_KEEPCNT=8'
}
conf_ssl() {   # SSH directo, payload o WebSocket dentro de TLS: el motor nativo o, si no lo hay, stunnel + proxy interno
  local MOTOR_UNIT=vps-stunnel PROXY_KEY=ssl
  if motor_tls; then
    mkunit vps-stunnel "SSL a SSH" "$(motor_exec "$PORT_SSL" "$SSH_PORT" 101 --tls "$CERT")" "$(proxy_opts ssl)"
    if [[ -f /etc/systemd/system/vps-sslws.service ]]; then
      systemctl stop vps-sslws >/dev/null 2>&1; rm -f /etc/systemd/system/vps-sslws.service; systemctl daemon-reload
    fi
    fw_sync
    motor_verify ssl "SSL (stunnel)" conf_ssl
    return
  fi
  if ! command -v stunnel4 >/dev/null 2>&1; then      # solo hace falta si el motor nativo no puede con TLS
    apt_i stunnel4 || return 1
    systemctl disable --now stunnel4 >> "$LOG" 2>&1
  fi
  cat > "$BASE/stunnel.conf" <<EOF
foreground = yes
pid =
cert = $CERT
client = no
socket = a:SO_REUSEADDR=1
socket = l:TCP_NODELAY=1
socket = r:TCP_NODELAY=1
$(ssl_opts)

[ssl-ssh]
accept = $PORT_SSL
connect = $SSL_SOCK
EOF
  cat > /etc/systemd/system/vps-sslws.service <<EOF
[Unit]
Description=Proxy interno de SSL (SSH directo o payload/WebSocket dentro de TLS)
PartOf=vps-stunnel.service
StartLimitIntervalSec=0

[Service]
Type=simple
RuntimeDirectory=vps-sslws
ExecStart=$(proxy_exec "unix:$SSL_SOCK" "$SSH_PORT" 101)
Restart=always
RestartSec=2
LimitNOFILE=$(unit_nofile)
TasksMax=infinity
OOMScoreAdjust=-250
EOF
  mkunit vps-stunnel "Stunnel SSL a SSH" "/usr/bin/stunnel4 $BASE/stunnel.conf" "" \
    "Requires=vps-sslws.service
After=vps-sslws.service"
  fw_sync
  verify ssl "SSL (stunnel)"
}

inst_badvpn() {
  log_use badvpn "Instalar BadVPN-UDPGW"
  ensure_base || return 1
  need_port badvpn "$PORT_BADVPN" || return 1
  install_motor
  unit_badvpn
}
badvpn_bin() {   # el programa original solo se compila si el motor nativo no sirve en este VPS
  /usr/local/bin/badvpn-udpgw --help >/dev/null 2>&1 && return 0
  info "Compilando BadVPN-UDPGW..."
  apt_i gcc make cmake git libc6-dev || return 1
  run "Compilando badvpn-udpgw (1-2 minutos)" build_badvpn
}

# En estas funciones cada paso comprueba el anterior a mano: "set -e" no sirve, bash lo ignora cuando la llamada lleva
# "|| return" (un Go con la suma SHA256 equivocada se instalaba igual, y una compilacion fallida pasaba por buena).
build_badvpn() (   # subshell: la salida va al registro
  t=$(mktemp -d) || exit 1
  trap 'rm -rf "$t"' EXIT
  git clone --depth 1 "$BADVPN_REPO" "$t/src" && mkdir "$t/build" && cd "$t/build" || exit 1
  cmake ../src -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 || exit 1
  make -j"$(nproc)" || exit 1
  install -m755 udpgw/badvpn-udpgw /usr/local/bin/badvpn-udpgw
)

unit_badvpn() {
  if motor_use badvpn; then
    mkunit vps-badvpn "BadVPN UDPGW" "$MOTOR udpgw -n vps-badvpn -l 127.0.0.1:$PORT_BADVPN --flujos $(badvpn_flows)" \
      "KillMode=process$(m=$(badvpn_mem); echo "${m:+$'\n'$m}")"
  else
    badvpn_bin || return 1
    mkunit vps-badvpn "BadVPN UDPGW" \
      "/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:$PORT_BADVPN --max-clients 1000 $(badvpn_opts)" "$(badvpn_mem)"
  fi
  motor_verify badvpn BadVPN-UDPGW unit_badvpn
}

# ---- Proxys en Python (WebSocket, SOCKS Python, WS-ePro y el interno de SSL) ----
# Un solo motor (vps-proxy.py) para todos: responde payloads y WebSocket, CONNECT y SOCKS5,
# acepta SSH directo y solo reenvia a puertos locales de tunel (SSH, Dropbear, OpenVPN).
proxy_allow() { printf '%s,%s,%s' "$SSH_PORT" "$PORT_DROPBEAR" "$(ovpn_port)"; }
# shellcheck disable=SC2046   # hostname -I: una IP por palabra, a proposito
proxy_self()  { local a; a=$(printf '%s\n' "$IP" $(hostname -I 2>/dev/null) | awk 'NF && !s[$0]++' | paste -sd, -); printf '%s' "${a:-127.0.0.1}"; }
proxy_exec() { # escucha destino respuesta(101|200) [--socks]
  if [[ $1 != unix:* ]] && motor_use "$PROXY_KEY"; then motor_exec "$@"; return; fi
  printf '%s /usr/local/bin/vps-proxy.py -l %s -t %s -a %s -s %s --self %s%s' \
    "$(command -v python3 || echo /usr/bin/python3)" "$1" "$2" "$(proxy_allow)" "$3" "$(proxy_self)" "${4:+ $4}"
}

inst_ws() {
  log_use ws "Instalar WebSocket"
  ensure_base || return 1
  need_port ws "$PORT_WS" || return 1
  info "Instalando proxy WebSocket..."
  install_tools
  install_motor || uvloop_install
  unit_ws
}

unit_ws() {
  local MOTOR_UNIT=vps-ws PROXY_KEY=ws
  mkunit vps-ws "Proxy WebSocket a SSH" "$(proxy_exec "$PORT_WS" "$SSH_PORT" 101)" "$(proxy_opts "$PROXY_KEY")"
  fw_sync
  motor_verify ws "WebSocket" unit_ws
}

inst_socks() {
  log_use socks "Instalar SOCKS Python"
  ensure_base || return 1
  need_port socks "$PORT_SOCKS" || return 1
  info "Instalando SOCKS Python..."
  install_tools
  install_motor || uvloop_install
  unit_socks
}

unit_socks() {   # proxy HTTP (payload/CONNECT, responde 200) y SOCKS5 hacia SSH
  local MOTOR_UNIT=vps-socks PROXY_KEY=socks
  mkunit vps-socks "SOCKS Python (proxy HTTP y SOCKS5 a SSH)" "$(proxy_exec "$PORT_SOCKS" "$SSH_PORT" 200 --socks)" "$(proxy_opts "$PROXY_KEY")"
  fw_sync
  motor_verify socks "SOCKS Python" unit_socks
}

wsepro_target() { if proto_installed dropbear; then echo "$PORT_DROPBEAR"; else echo "$SSH_PORT"; fi; }

inst_wsepro() {
  log_use wsepro "Instalar WS-ePro"
  ensure_base || return 1
  need_port wsepro "$PORT_WSEPRO" || return 1
  info "Instalando WS-ePro..."
  install_tools
  install_motor || uvloop_install
  unit_wsepro
}

unit_wsepro() {   # WebSocket hacia Dropbear (o SSH si Dropbear no esta instalado)
  local MOTOR_UNIT=vps-wsepro PROXY_KEY=wsepro
  mkunit vps-wsepro "WS-ePro (WebSocket a Dropbear/SSH)" "$(proxy_exec "$PORT_WSEPRO" "$(wsepro_target)" 101)" "$(proxy_opts "$PROXY_KEY")"
  fw_sync
  motor_verify wsepro "WS-ePro" unit_wsepro
}

inst_squid() {
  log_use squid "Instalar Squid"
  ensure_base || return 1
  need_port squid "$PORT_SQUID" || return 1
  info "Instalando Squid..."
  # la configuracion va antes que el paquete: asi arranca una sola vez y ya con ella. Con la de fabrica busca su propio
  # nombre en el DNS y, si no lo encuentra, la instalacion se queda esperando varios minutos.
  [[ -f /etc/squid/squid.conf ]] || { mkdir -p /etc/squid; squid_conf; }
  apt_i squid || return 1
  conf_squid
}

squid_dropin() {   # mas conexiones a la vez y reinicio automatico si Squid se cae
  mkdir -p /etc/systemd/system/squid.service.d
  printf '[Service]\nLimitNOFILE=65535\nRestart=on-failure\nRestartSec=3\nOOMScoreAdjust=-250\n' \
    > /etc/systemd/system/squid.service.d/vpspanel.conf
  systemctl daemon-reload
}
squid_conf() {
  local ips
  # shellcheck disable=SC2046
  ips=$(printf '%s\n' 127.0.0.1 ::1 "$IP" $(hostname -I 2>/dev/null) | awk 'NF && !s[$0]++' | paste -sd' ' -)
  cat > /etc/squid/squid.conf <<EOF
# VPS PANEL: solo se permite llegar a los puertos de tunel de este VPS (no es un proxy abierto)
http_port $PORT_SQUID
visible_hostname vps-panel
via off
forwarded_for delete
cache deny all
access_log none
shutdown_lifetime 1 seconds
client_lifetime 7 days
max_filedescriptors 65535
acl self_dst dst $ips
acl tunnel_ports port $SSH_PORT $PORT_DROPBEAR $PORT_WS $PORT_SOCKS $PORT_WSEPRO $(ovpn_port)
http_access allow self_dst tunnel_ports
http_access deny all
$(squid_ligero)
EOF
}
squid_ligero() {   # lo que un tunel no usa: ping a otros proxys, cache en RAM, estadisticas por IP
  printf '%s\n' 'pinger_enable off' 'cache_mem 0' 'client_db off' 'digest_generation off' 'netdb_filename none' 'logfile_rotate 0'
}
conf_squid() {
  local out
  squid_conf
  if ! out=$(squid -k parse -f /etc/squid/squid.conf 2>&1); then
    printf '%s\n' "$out" >> "$LOG"
    err "squid.conf no es valido:"
    printf '%s\n' "$out" | grep -iE 'error|fatal|warn|bungled' | gray_lines 8
    return 1
  fi
  squid_dropin
  svc_restart squid
  fw_sync
  VERIFY_WAIT=40 verify squid Squid
}

# ------------------------------ V2Ray ---------------------------------
v2_cmd() {   # subcomando de V2Ray segun la version (v5: "run -config"; v4: "-config")
  if /usr/local/bin/v2ray version 2>/dev/null | grep -q '^V2Ray 4\.'; then echo "-config"; else echo "run -config"; fi
}

v2_download() (   # ultimo release oficial, verificado con SHA256
  case $(uname -m) in
    x86_64|amd64)  a=64 ;;
    aarch64|arm64) a=arm64-v8a ;;
    *) echo "Arquitectura no soportada: $(uname -m)"; exit 1 ;;
  esac
  t=$(mktemp -d) || exit 1
  trap 'rm -rf "$t"' EXIT
  curl -fsSL --retry 3 --connect-timeout 15 -o "$t/v2.zip" "$V2_RELEASE/v2ray-linux-$a.zip" || exit 1
  curl -fsSL --retry 3 --connect-timeout 15 -o "$t/v2.dgst" "$V2_RELEASE/v2ray-linux-$a.zip.dgst" || exit 1
  want=$(awk -F'= *' 'toupper($1) ~ /SHA2-256|SHA256/ {print $2; exit}' "$t/v2.dgst" | tr -d '[:space:]')
  got=$(sha256sum "$t/v2.zip" | awk '{print $1}')
  echo "SHA256 esperado: $want"
  echo "SHA256 obtenido: $got"
  [ -n "$want" ] && [ "$want" = "$got" ] || { echo "La verificacion SHA256 de V2Ray fallo"; exit 1; }
  unzip -oq "$t/v2.zip" -d "$t/x" && install -m755 "$t/x/v2ray" /usr/local/bin/v2ray || exit 1
  mkdir -p /usr/local/share/v2ray
  for f in geoip.dat geosite.dat; do [ -f "$t/x/$f" ] && install -m644 "$t/x/$f" /usr/local/share/v2ray/; done
  /usr/local/bin/v2ray version | head -1
)

v2_tls_on() { [[ -f $V2TLS_ON ]]; }
v2_tls_active() { v2_tls_on && [[ -s $V2TLS_DIR/fullchain.pem && -s $V2TLS_DIR/privkey.pem ]]; }

v2_buf() {   # KB que V2Ray guarda por conexion y sentido. Por defecto 512: medido, 833 KB por cada movil lento que
             # descarga; con 64 son 350 y la velocidad es la misma (1,4 Gbps con 100 ms de latencia)
  local r; r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  leg_on && r=$(( r / 2 ))                        # con cientos de personas en lineas lentas: medido, un tercio menos de RAM
  if (( r < 900 )); then echo 32; elif (( r < 3500 )); then echo 64; elif (( r < 8000 )); then echo 128; else echo 256; fi
}

v2_write_config() {   # config con las cuentas de v2ray.db (asi una reinstalacion no las pierde)
  local clients tls=''
  if v2_tls_active; then   # TLS en el propio V2Ray, con el certificado del dominio
    printf -v tls '\n        "security": "tls",\n        "tlsSettings": { "alpn": ["http/1.1"], "certificates": [ { "certificateFile": "%s", "keyFile": "%s" } ] },' \
      "$V2TLS_DIR/fullchain.pem" "$V2TLS_DIR/privkey.pem"
  fi
  clients=$(/usr/local/bin/vps-v2user clientes 2>> "$LOG") || clients=$(awk -F'|' 'NF >= 2 && $1 != "" && $2 != "" {
              printf "%s{\"id\":\"%s\",\"alterId\":0,\"email\":\"%s\"}", (n++ ? "," : ""), $2, $1 }' "$V2DB")
  mkdir -p "$(dirname "$V2CFG")"
  cat > "$V2CFG" <<EOF
{
  "log": { "loglevel": "warning", "access": "none" },
  "policy": { "levels": { "0": { "connIdle": 900, "uplinkOnly": 5, "downlinkOnly": 10, "bufferSize": $(v2_buf) } } },
  "api": { "tag": "api", "services": [ "HandlerService" ] },
  "routing": { "rules": [ { "type": "field", "inboundTag": [ "api" ], "outboundTag": "api" } ] },
  "inbounds": [
    {
      "tag": "vmess",
      "port": $PORT_V2RAY,
      "listen": "0.0.0.0",
      "protocol": "vmess",
      "settings": { "clients": [$clients] },
      "streamSettings": {
        "network": "ws",$tls
        "wsSettings": { "path": "$V2PATH" }
      }
    },
    { "tag": "api", "listen": "$V2API", "protocol": "dokodemo-door", "settings": { "address": "127.0.0.1", "network": "unix" } }
  ],
  "outbounds": [ { "protocol": "freedom" } ]
}
EOF
  chmod 644 "$V2CFG"
  v2_leg
  return 0
}

v2_unit() {
  cat > /etc/systemd/system/v2ray.service <<EOF
[Unit]
Description=V2Ray Service
Documentation=https://www.v2fly.org/
After=network.target nss-lookup.target
StartLimitIntervalSec=0

[Service]
User=nobody
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
RuntimeDirectory=v2ray
RuntimeDirectoryMode=0700
Environment=V2RAY_LOCATION_ASSET=/usr/local/share/v2ray
$(go_env 35)
ExecStart=/usr/local/bin/v2ray $(v2_cmd) $V2CFG
Restart=always
RestartSec=2
LimitNOFILE=$(unit_nofile)
TasksMax=infinity
OOMScoreAdjust=-250

[Install]
WantedBy=multi-user.target
EOF
  rm -f /etc/systemd/system/v2ray.service.d/10-donot_touch_single_conf.conf
  systemctl daemon-reload
  v2_leg_unit
  return 0
}

v2_test() {   # valida la configuracion antes de reiniciar; muestra el error de V2Ray si lo hay
  local -a args=(test -config "$V2CFG")
  local out
  /usr/local/bin/v2ray version 2>/dev/null | grep -q '^V2Ray 4\.' && args=(-test -config "$V2CFG")
  if ! out=$(/usr/local/bin/v2ray "${args[@]}" 2>&1); then
    printf '%s\n' "$out" >> "$LOG"
    err "La configuracion de V2Ray no es valida:"
    printf '%s\n' "$out" | gray_lines 8
    return 1
  fi
}

# ---- V2Ray con cientos de personas (modo del usuario legendario) ---------------------
# Lo que frenaba a V2Ray, medido con 700 moviles que usan la misma cuenta:
#  - VMess apunta cada conexion en una lista para rechazar las repetidas. En el programa oficial caben 131.072 y se vacia cada
#    2-4 minutos: con 600 conexiones nuevas por segundo, 3 de cada 100 se quedaban colgadas hasta un minuto; con 1000 por
#    segundo se llena y rechaza casi todas. No hay ninguna opcion para cambiarla, asi que se usa una copia del programa
#    oficial (ya verificado) en la que solo cambia ese numero. El archivo oficial no se toca. La copia se prueba con 600
#    conexiones VMess reales antes de usarla y, si algo falla, sigue el oficial.
#  - VLESS no lleva esa lista ni cifra otra vez lo que ya va cifrado: cerca de un tercio menos de CPU y una quinta parte menos
#    de RAM. Viene apagado (necesita otro puerto, abierto tambien en el proveedor); si se enciende, usa las mismas cuentas.
#  - Con VMess, V2Ray guardaba cada conexion 10 segundos despues de que la app la cerrara. Con 600 nuevas por segundo eran 766 MB
#    de RAM; esperando 2-3 segundos son menos de la mitad.
#  - Cada conexion dejaba una linea en el registro del sistema, y una que no llegaba a entrar ocupaba su sitio un minuto.
v2_vless_on() { leg_on && grep -qs '"tag": *"vless-legendario"' "$V2CFG"; }

v2_vless_libre() {   # deja en PORT_VLESS un puerto que no use otro programa (todos menos los ultimos pasan por Cloudflare)
  local n o
  for n in "$PORT_VLESS" "${PDEF[vless]}" 2086 2095 2053 2083 8081 8082 8083 8084; do
    port_check vless "$n" || continue
    o=$(port_owner "$n")
    [[ -z $o || $o == v2ray* ]] && { PORT_VLESS=$PCHK; return 0; }
  done
  return 1
}

v2_leg() {   # pone en config.json lo del modo, o lo quita si se desactivo. 0 = cambio algo (y V2Ray lo acepta)
  local t on=false rc=1 p=$PORT_VLESS
  [[ -s $V2CFG ]] && command -v jq >/dev/null 2>&1 || return 1
  if leg_on; then
    on=true
    if [[ ! -f $V2VLESS ]]; then p=0
    elif ! v2_vless_on; then                       # la primera vez: un puerto libre (si no lo hay, sin VLESS)
      if v2_vless_libre; then [[ $PORT_VLESS == "$p" ]] || save_ports; p=$PORT_VLESS; else p=0; fi
    fi
  elif ! grep -qE '"tag": *"vless-legendario"|"loglevel": *"error"' "$V2CFG"; then return 1; fi      # sin nada del modo
  t=$(mktemp --suffix=.json) || return 1
  if jq --argjson on "$on" --argjson b "$(v2_buf)" --argjson p "$p" '
          [.inbounds[]? | select(.protocol == "vmess")][0] as $m
          | .inbounds |= map(select(.tag != "vless-legendario"))
          | .policy.levels["0"].bufferSize = $b
          | if $on then .log.loglevel = "error" | .policy.levels["0"].handshake //= 10
              | .policy.levels["0"] |= (if .uplinkOnly == 5 and .downlinkOnly == 10 then .uplinkOnly = 2 | .downlinkOnly = 3 else . end)
              | if $m and $p > 0 then .inbounds += [{ tag: "vless-legendario", port: $p, listen: ($m.listen // "0.0.0.0"),
                  protocol: "vless", streamSettings: $m.streamSettings, settings: { decryption: "none",
                    clients: [$m.settings.clients[]? | { id } + (if .email then { email } else {} end)] } }] else . end
            else .log.loglevel = "warning"
              | .policy.levels["0"] |= ((if .handshake == 10 then del(.handshake) else . end)
                  | if .uplinkOnly == 2 and .downlinkOnly == 3 then .uplinkOnly = 5 | .downlinkOnly = 10 else . end)
            end' "$V2CFG" > "$t" 2>> "$LOG" && [[ -s $t ]] &&
     ! jq -e --slurpfile n "$t" '. == $n[0]' "$V2CFG" >/dev/null 2>&1 && V2CFG=$t v2_test >/dev/null 2>&1; then
    cat "$t" > "$V2CFG" && rc=0                    # cat: conserva permisos
  fi
  rm -f "$t"
  return $rc
}

v2_filtro_src() { cat <<'PYEOF'
"""Copia de V2Ray con la lista contra repeticiones de VMess mas grande (ver "V2Ray con cientos de personas" en el panel).
  v2filtro.py haz ORIGEN DESTINO CUBOS     v2filtro.py prueba PROGRAMA"""
import json
import os
import re
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time

FUNCION = b"common/antireplay.(*ReplayFilter).Check"
CUBOS = 0x8000                          # los que calcula el programa oficial para sus 100.000 entradas


def localiza(d):                        # inicio y fin de esa funcion dentro del archivo (tabla de funciones de Go, x86_64)
    if d[:5] != b"\x7fELF\x02" or struct.unpack_from("<H", d, 18)[0] != 62:
        raise ValueError("no es un programa de x86_64")
    tabla, = struct.unpack_from("<Q", d, 40)
    ancho, n, nombres = struct.unpack_from("<HHH", d, 58)
    sec = [struct.unpack_from("<IIQQQQ", d, tabla + i * ancho) for i in range(n)]
    base = sec[nombres][4]
    por = {bytes(d[base + s[0]:d.index(b"\0", base + s[0])]): s for s in sec}
    texto, f = por[b".text"], por[b".gopclntab"][4]
    if struct.unpack_from("<I", d, f)[0] not in (0xfffffff0, 0xfffffff1):
        raise ValueError("version de Go desconocida")
    n, _, inicio, nombres, _, _, _, funcs = struct.unpack_from("<8Q", d, f + 8)
    inicio, funcs = (inicio or texto[3]) - texto[3] + texto[4], f + funcs
    x = d.index(FUNCION + b"\0", f + nombres)
    x = d.rindex(b"\0", 0, x) + 1 - f - nombres
    for k in range(n):
        a, dato, z = struct.unpack_from("<III", d, funcs + 8 * k)
        if struct.unpack_from("<i", d, funcs + dato + 4)[0] == x:
            return inicio + a, inicio + z
    raise ValueError("no se encuentra la funcion")


def haz(origen, destino, cubos):
    with open(origen, "rb") as f:
        d = bytearray(f.read())
    a, z = localiza(d)
    viejo, nuevo, codigo = struct.pack("<I", CUBOS), struct.pack("<I", cubos), bytes(d[a:z])
    # solo se cambia si todas las veces que aparece el numero es para cargarlo en un registro o en memoria (MOV)
    mov = re.compile(rb"((?:\x41?[\xb8-\xbf]|[\x48\x49]\xc7(?:[\xc0-\xc7]|[\x40-\x47].|\x44\x24.)))" + re.escape(viejo), re.S)
    n = codigo.count(viejo)
    if not 2 <= n <= 12 or len(mov.findall(codigo)) != n:
        raise ValueError("el codigo no es el esperado (%d)" % n)
    d[a:z] = mov.sub(lambda m: m.group(1) + nuevo, codigo)
    with open(destino, "wb") as f:
        f.write(d)
    os.chmod(destino, 0o755)
    print("lista contra repeticiones: %d -> %d entradas (%d constantes)" % (CUBOS * 4, cubos * 4, n))


def prueba(programa, total=600, a_la_vez=60):
    """Servidor y cliente VMess en un mismo proceso: cada conexion entra en claro, sale por VMess hacia si mismo y vuelve."""
    eco = socket.socket()
    eco.bind(("127.0.0.1", 0))
    eco.listen(256)

    def atiende(c):
        with c:
            while True:
                b = c.recv(4096)
                if not b:
                    return
                c.sendall(b)

    def acepta():
        while True:
            threading.Thread(target=atiende, args=(eco.accept()[0],), daemon=True).start()
    threading.Thread(target=acepta, daemon=True).start()
    libres = [socket.socket() for _ in range(2)]
    for s in libres:
        s.bind(("127.0.0.1", 0))
    entra, vmess = [s.getsockname()[1] for s in libres]
    for s in libres:
        s.close()
    uid, red = "b831381d-6324-4d53-ad4f-8cda48b30811", {"network": "ws", "wsSettings": {"path": "/prueba"}}
    cfg = {"log": {"loglevel": "warning", "access": "none"},
           "inbounds": [{"tag": "entra", "listen": "127.0.0.1", "port": entra, "protocol": "dokodemo-door",
                         "settings": {"address": "127.0.0.1", "port": eco.getsockname()[1], "network": "tcp"}},
                        {"tag": "vmess", "listen": "127.0.0.1", "port": vmess, "protocol": "vmess",
                         "settings": {"clients": [{"id": uid, "alterId": 0}]}, "streamSettings": red}],
           "outbounds": [{"tag": "sale", "protocol": "freedom"},
                         {"tag": "tunel", "protocol": "vmess", "streamSettings": red, "settings": {"vnext": [
                             {"address": "127.0.0.1", "port": vmess, "users": [{"id": uid, "alterId": 0, "security": "auto"}]}]}}],
           "routing": {"rules": [{"type": "field", "inboundTag": ["entra"], "outboundTag": "tunel"},
                                 {"type": "field", "inboundTag": ["vmess"], "outboundTag": "sale"}]}}
    with tempfile.TemporaryDirectory() as dir_:
        ruta = dir_ + "/c.json"
        with open(ruta, "w") as f:
            json.dump(cfg, f)
        v4 = b"V2Ray 4." in subprocess.run([programa, "-version"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout[:40]
        p = subprocess.Popen([programa] + ([] if v4 else ["run"]) + ["-config", ruta], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try:
            fin = time.time() + 15
            while True:
                try:
                    socket.create_connection(("127.0.0.1", entra), 1).close()
                    break
                except OSError:
                    if p.poll() is not None or time.time() > fin:
                        raise ValueError("no arranca: " + (p.stdout.read(600).decode("latin1") if p.poll() is not None else ""))
                    time.sleep(0.1)
            bien, pendientes = [], iter(range(total))

            def moviles():
                for _ in pendientes_de():
                    try:
                        with socket.create_connection(("127.0.0.1", entra), 10) as s:
                            s.settimeout(10)
                            m = os.urandom(24)
                            s.sendall(m)
                            r = b""
                            while len(r) < 24:
                                b = s.recv(24 - len(r))
                                if not b:
                                    break
                                r += b
                            if r == m:
                                bien.append(1)
                    except OSError:
                        pass
            llave = threading.Lock()

            def pendientes_de():
                while True:
                    with llave:
                        x = next(pendientes, None)
                    if x is None:
                        return
                    yield x
            h = [threading.Thread(target=moviles) for _ in range(a_la_vez)]
            t = time.time()
            for x in h:
                x.start()
            for x in h:
                x.join()
            print("prueba: %d de %d conexiones VMess en %.1f s" % (len(bien), total, time.time() - t))
            if len(bien) < total - 1:
                raise ValueError("fallan conexiones")
        finally:
            p.kill()
            p.wait()


try:
    if sys.argv[1:2] == ["haz"] and len(sys.argv) == 5:
        haz(sys.argv[2], sys.argv[3], int(sys.argv[4], 0))
    elif sys.argv[1:2] == ["prueba"] and len(sys.argv) == 3:
        prueba(sys.argv[2])
    else:
        sys.exit(__doc__)
except (OSError, ValueError, KeyError, IndexError, struct.error) as e:
    sys.exit("%s: %s" % (type(e).__name__, e))
PYEOF
}

v2_leg_build() (   # entradas/4  ->  hace la copia aparte, la prueba y recien entonces la pone en su sitio
  install -d -m 755 "${V2BIN7%/*/*}" "${V2BIN7%/*}" && t=$(mktemp -d "${V2BIN7%/*}/.b-XXXXXX") || exit 1      # no en /tmp: puede ser noexec
  trap 'rm -rf "$t"' EXIT
  v2_filtro_src > "$t/v2filtro.py"
  python3 "$t/v2filtro.py" haz /usr/local/bin/v2ray "$t/v2ray" "$1" && python3 "$t/v2filtro.py" prueba "$t/v2ray" || exit 1
  mv -f "$t/v2ray" "$V2BIN7"
)

v2_leg_bin() {   # 0: la copia esta lista para el V2Ray instalado (si V2Ray cambia de version se hace otra)
  local r c=0x400000
  [[ -n ${FORCE:-} ]] && rm -f "$BASE/motor.off.v2ray"                 # REPARAR: se vuelve a probar
  [[ $(uname -m) =~ ^(x86_64|amd64)$ && -x /usr/local/bin/v2ray && ! -f $BASE/motor.off && ! -f $BASE/motor.off.v2ray ]] || return 1
  [[ $V2BIN7 -nt /usr/local/bin/v2ray ]] && return 0
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] && (( r < 1500 )) && c=0x100000    # 16 millones de conexiones (32 MB); con poca RAM, 4
  RUN_QUIET=1 run "Preparando V2Ray para $LEG_N personas" v2_leg_build "$c" && return 0
  logln "v2ray: la copia ampliada no sirve en este VPS o con esta version: sigue el programa oficial"
  touch "$BASE/motor.off.v2ray"; rm -f "$V2BIN7"
  return 1
}

v2_leg_unit() {   # programa y memoria de V2Ray con el modo activado (aparte de su unidad). 0 = cambio algo
  local txt='' r p=40 g=200
  if leg_on && [[ -f /etc/systemd/system/v2ray.service ]]; then
    r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
    # medido con 6.300 conexiones: si el tope queda por debajo de lo que necesita, gasta cuatro veces mas CPU limpiando memoria
    (( r < 3500 )) && p=50 g=100
    txt="[Service]"$'\n'"Environment=GOGC=$g GOMEMLIMIT=$(( r * p / 100 ))MiB"
    v2_leg_bin && txt+=$'\nExecStart=\n'"ExecStart=$V2BIN7 $(v2_cmd) $V2CFG"
  fi
  if [[ -z $txt ]]; then
    [[ -f $V2DROP ]] || return 1
    rm -f "$V2DROP"; rmdir "${V2DROP%/*}" 2>/dev/null
  else
    [[ -f $V2DROP && $(< "$V2DROP") == "$txt" ]] && return 1
    mkdir -p "${V2DROP%/*}" && printf '%s\n' "$txt" > "$V2DROP"
  fi
  systemctl daemon-reload
  return 0
}

v2_verify() {   # verifica V2Ray; si la copia ampliada falla en este VPS, vuelve al programa oficial
  verify v2ray V2Ray && return 0
  grep -qs "^ExecStart=$V2BIN7 " "$V2DROP" || return 1
  warn "La copia ampliada de V2Ray no funciona aqui: se usa el programa oficial."
  touch "$BASE/motor.off.v2ray"; rm -f "${V2BIN7:?}"
  v2_leg_unit
  svc_restart v2ray
  verify v2ray V2Ray
}

v2_vless_port() {
  local n=''
  rd0 "Nuevo puerto para VLESS [$PORT_VLESS]: " n || return 3
  [[ -z $n ]] && { info "Sin cambios"; return 0; }
  port_check vless "$n" || { err "$MSG"; return 1; }
  [[ $PCHK == "$PORT_VLESS" ]] && { info "Sin cambios"; return 0; }
  port_igual vless "$PCHK" || { info "Sin cambios: sigue en el $PORT_VLESS"; return 0; }
  port_set vless "$PCHK"
  ok "Puerto de VLESS: $PCHK"
  apply_proto v2ray
  info "Copia otra vez los enlaces VLESS (USUARIO LEGENDARIO > 2)."
}

v2_vless_fuera() {   # apaga VLESS sin reiniciar V2Ray: a los que estan por VMess no se les corta
  rm -f "${V2VLESS:?}"
  v2_vless_on || return 0
  v2_leg || return 1
  if is_on v2ray; then
    if /usr/local/bin/vps-v2user quita vless-legendario >> "$LOG" 2>&1; then run_dir && svc_stamp v2ray > "$RUN_DIR/stamp.v2ray" 2>/dev/null
    else svc_restart v2ray; fi
  fi
  fw_sync
  logln "VLESS apagado"
  return 0
}

v2_vless_modo() {   # enciende o apaga VLESS
  local c=''
  if v2_vless_on; then
    echo " Los enlaces VLESS dejan de servir; los VMESS, no."
    rd "APAGAR VLESS? (s/N): " c
    [[ $c == [sS]* ]] || return 3
    v2_vless_fuera || { err "No se pudo apagar VLESS"; return 1; }
    ok "VLESS apagado"
    return 0
  fi
  echo " VLESS va por otro puerto, con las mismas cuentas."
  echo " V2Ray se reinicia una vez. Con VMess ya basta."
  rd "ENCENDER VLESS? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  : > "$V2VLESS"
  apply_proto v2ray
  if ! v2_vless_on; then rm -f "${V2VLESS:?}"; warn "No hay un puerto libre para VLESS."; return 1; fi
  ok "VLESS encendido en el puerto $PORT_VLESS"
  port_entra vless "$PORT_VLESS"
  info "Sus enlaces: USUARIO LEGENDARIO > 2."
}

v2_hora() {   # VMess rechaza a todos si la hora del VPS se aparta 2 minutos de la de los moviles  ->  1 si va mal, y lo dice
  local d i
  [[ $(timedatectl show -p NTPSynchronized --value 2>/dev/null) == no ]] || return 0
  timedatectl set-ntp true >> "$LOG" 2>&1
  for i in 1 2; do
    d=$(curl -4sI --max-time 4 https://www.cloudflare.com 2>/dev/null | tr -d '\r' | sed -n 's/^[Dd]ate: *//p')
    [[ -n $d ]] && d=$(date -d "$d" +%s 2>/dev/null) || return 0          # no se puede comparar
    d=$(( $(date +%s) - d )); d=${d#-}
    (( d > 60 )) || return 0
    (( i == 2 )) || sleep 6                                               # recien puesta en automatico: se le da tiempo
  done
  warn "La hora del VPS va mal ($(( (d + 30) / 60 )) minutos): asi"
  warn "VMess no deja entrar a nadie. Ponla en"
  warn "automatico: timedatectl set-ntp true"
  return 1
}

v2_prueba() {   # uuid  ->  entra con esa cuenta por VMess, como un movil, y dice si funciona
  local out='' s=- t
  is_on v2ray || { warn "V2Ray esta detenido: nadie puede entrar."; return 1; }
  ! v2_tls_active || s=$(get_host)
  if ! out=$(probe vmess "$PORT_V2RAY" "$1" "$V2PATH" "$s"); then
    logln "prueba de VMess en el $PORT_V2RAY: $out"
    t=$SECONDS
    out=$(check_proto v2ray) || { err "V2Ray no funciona: $out"; info "Prueba REPARAR / REINSTALAR en V2RAY."; return 1; }
    # a los demas les contesta enseguida y a esta cuenta no: el V2Ray en marcha no la conoce. Al reiniciarlo lee su configuracion
    (( SECONDS - t > 2 )) || { FORCE_RESTART=1 svc_restart v2ray; verify v2ray V2Ray >/dev/null 2>&1; }
    out=$(probe vmess "$PORT_V2RAY" "$1" "$V2PATH" "$s") || { err "No entra por VMess: $out"; return 1; }
  fi
  v2_hora || return 1
  case $(port_fuera "$PORT_V2RAY") in
    cerrado) port_cerrado "$PORT_V2RAY" tcp; return 1 ;;
    abierto) ok "Probado: entra por VMess en el puerto $PORT_V2RAY" ;;
    *)       ok "Probado: V2Ray acepta la cuenta (puerto $PORT_V2RAY)" ;;
  esac
}

v2_vless_link() {   # nombre uuid
  local h x; h=$(get_host)
  x="encryption=none&type=ws&path=$(jq -rn --arg w "$V2PATH" '$w | @uri')"
  if v2_tls_active; then x+="&security=tls&sni=$h&host=$h"; else x+="&security=none"; fi
  printf 'vless://%s@%s:%s?%s#%s-VLESS\n' "$2" "$h" "$PORT_VLESS" "$x" "$1"
}

inst_v2ray() {
  log_use v2ray "Instalar V2Ray"
  ensure_base || return 1
  need_port v2ray "$PORT_V2RAY" || return 1
  info "Instalando V2Ray..."
  if [[ -n ${FORCE:-} || ! -x /usr/local/bin/v2ray ]]; then
    run "Descargando V2Ray (release oficial)" v2_download || return 1
  fi
  v2_sync                                        # las cuentas creadas fuera del panel entran antes en v2ray.db
  v2_write_config
  v2_unit
  v2_test || return 1
  svc_restart v2ray
  fw_sync
  v2_verify || return 1
  leg_v2_altas                                   # los usuarios legendarios tambien entran por V2Ray
  return 0
}

# ------------------------------ SlowDNS -------------------------------
mem_check() {   # compilar con Go necesita ~1 GB entre RAM libre y swap
  local m
  m=$(awk '/^(MemAvailable|SwapFree):/ {s += $2} END {print int(s / 1024)}' /proc/meminfo 2>/dev/null)
  if [[ ${m:-0} =~ ^[0-9]+$ ]] && (( m > 0 && m < 900 )); then
    warn "Memoria libre (RAM + swap): ${m} MB. Si la compilacion falla con 'killed',"
    warn "activa MEMORIA SWAP (opcion 18 de PREPARACION DEL SISTEMA) y repite."
  fi
  return 0
}

go_install() (   # Go oficial, verificado con SHA256
  case $(uname -m) in x86_64|amd64) ga=amd64 ;; aarch64|arm64) ga=arm64 ;; *) echo "Arquitectura no soportada"; exit 1 ;; esac
  if [ -x /usr/local/go/bin/go ] && /usr/local/go/bin/go version | grep -q "go$GO_VERSION "; then exit 0; fi
  curl -fsSL --retry 3 --connect-timeout 15 -o /tmp/go.tgz "https://go.dev/dl/go${GO_VERSION}.linux-${ga}.tar.gz" || exit 1
  echo "${GO_SHA256[$ga]}  /tmp/go.tgz" | sha256sum -c - || { rm -f /tmp/go.tgz; exit 1; }
  rm -rf /usr/local/go
  tar -C /usr/local -xzf /tmp/go.tgz || exit 1
  rm -f /tmp/go.tgz
  /usr/local/go/bin/go version
)

build_dnstt() (
  t=$(mktemp -d) || exit 1
  trap 'rm -rf "$t"' EXIT
  git clone "$DNSTT_REPO" "$t/dnstt" && cd "$t/dnstt" || exit 1
  git checkout -q "$DNSTT_COMMIT" || echo "aviso: no existe el commit $DNSTT_COMMIT, se usa el ultimo"
  cd dnstt-server || exit 1
  export GOPATH=$t/gopath GOCACHE=$t/gocache GOFLAGS=-mod=mod CGO_ENABLED=0 GOTOOLCHAIN=local
  /usr/local/go/bin/go build -o /usr/local/bin/dnstt-server . || exit 1
  /usr/local/bin/dnstt-server -h 2>&1 | head -2 || true
)

inst_slowdns() {
  log_use slowdns "Instalar SlowDNS"
  ensure_base || return 1
  local ns cur
  cur=$(cat "$BASE/slowdns/ns" 2>/dev/null)
  if [[ -n ${SLOWDNS_NS:-} ]]; then ns=$SLOWDNS_NS
  else
    rd0 "NameServer (NS) del dominio, ej. ns.midominio.com${cur:+ [$cur]}: " ns || return 3
    ns=${ns:-$cur}
  fi
  [[ $ns =~ ^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || { err "NameServer invalido"; return 1; }
  need_port slowdns "$PORT_SLOWDNS" udp || return 1
  if [[ -n ${FORCE:-} || ! -x /usr/local/bin/dnstt-server ]]; then
    info "Compilando dnstt-server (Go $GO_VERSION)..."
    apt_i git ca-certificates || return 1
    mem_check
    run "Descargando Go $GO_VERSION" go_install || return 1
    run "Compilando dnstt-server (1-3 minutos)" build_dnstt || return 1
  fi
  mkdir -p "$BASE/slowdns"
  if [[ ! -s $BASE/slowdns/server.key ]]; then
    run "Generando llaves de SlowDNS" /usr/local/bin/dnstt-server -gen-key \
      -privkey-file "$BASE/slowdns/server.key" -pubkey-file "$BASE/slowdns/server.pub" || return 1
  fi
  echo "$ns" > "$BASE/slowdns/ns"
  unit_slowdns
}

unit_slowdns() {   # usa el NameServer guardado
  local ns ipt
  ns=$(<"$BASE/slowdns/ns")
  ipt=$(command -v iptables || echo /usr/sbin/iptables)
  mkunit vps-slowdns "SlowDNS (dnstt)" \
    "/usr/local/bin/dnstt-server -udp :$PORT_SLOWDNS -privkey-file $BASE/slowdns/server.key $ns 127.0.0.1:$SSH_PORT" \
    "$(go_env 25)
ExecStartPre=-$ipt -w -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT --to-ports $PORT_SLOWDNS
ExecStartPre=$ipt -w -t nat -I PREROUTING -p udp --dport 53 -j REDIRECT --to-ports $PORT_SLOWDNS
ExecStopPost=-$ipt -w -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT --to-ports $PORT_SLOWDNS"
  fw_sync
  verify slowdns SlowDNS || return 1
  [[ -n ${NOSTART:-} ]] && return 0
  info "NameServer: $ns"
  info "Llave publica: $(cat "$BASE/slowdns/server.pub")"
  info "Registros DNS: A ns1.<dominio> -> $IP  |  NS $ns -> ns1.<dominio>"
}

# ------------------------------ OpenVPN -------------------------------
# OpenVPN propio del panel: TCP (funciona por Squid, SOCKS Python o payload), sin certificado
# de cliente: usuario y contrasena son los de las cuentas SSH (vencimiento incluido).
ovpn_mkpki() (   # CA y certificado del servidor con openssl
  umask 077
  cd "$OVPN_DIR" || exit 1
  cat > pki.cnf <<'EOF'
[req]
distinguished_name = dn
prompt = no
[dn]
CN = VPS-PANEL-CA
[v3_ca]
basicConstraints = critical,CA:TRUE
keyUsage = critical,keyCertSign,cRLSign
subjectKeyIdentifier = hash
[v3_srv]
basicConstraints = CA:FALSE
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
EOF
  openssl req -x509 -config pki.cnf -extensions v3_ca -newkey rsa:2048 -nodes -sha256 -days 3650 \
    -keyout ca.key -out ca.crt || exit 1
  openssl req -new -config pki.cnf -newkey rsa:2048 -nodes -sha256 -subj /CN=vps-panel-server \
    -keyout server.key -out server.csr || exit 1
  openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 3650 -sha256 \
    -extfile pki.cnf -extensions v3_srv -out server.crt || exit 1
  rm -f server.csr pki.cnf
  chmod 644 ca.crt server.crt
)

inst_openvpn() {
  log_use openvpn "Instalar OpenVPN"
  ensure_base || return 1
  [[ -c /dev/net/tun ]] || { err "Este VPS no tiene /dev/net/tun (TUN desactivado; en OpenVZ/LXC se activa en el panel del proveedor)."; return 1; }
  if [[ -f /etc/openvpn/server.conf && ! -f $OVPN_DIR/server.conf ]]; then   # instalacion anterior (script externo)
    warn "Se reemplaza la instalacion anterior de OpenVPN (copia en /etc/openvpn/server.conf.bak)."
    systemctl disable --now openvpn@server >> "$LOG" 2>&1
    mv -f /etc/openvpn/server.conf /etc/openvpn/server.conf.bak
  fi
  need_port openvpn "$PORT_OVPN" || return 1
  info "Instalando OpenVPN..."
  apt_i openvpn || return 1
  mkdir -p "$OVPN_DIR"; chmod 700 "$OVPN_DIR"
  if [[ ! -s $OVPN_DIR/ca.crt || ! -s $OVPN_DIR/server.crt || ! -s $OVPN_DIR/server.key ]]; then
    run "Generando certificados de OpenVPN" ovpn_mkpki || return 1
  fi
  ovpn_conf
}

ovpn_ciphers() {   # sin AES en el procesador, ChaCha20 es varias veces mas rapido que AES
  if grep -qw aes /proc/cpuinfo 2>/dev/null; then echo AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC
  else echo CHACHA20-POLY1305:AES-128-GCM:AES-256-GCM:AES-128-CBC; fi
}
ovpn_auth() {   # version de OpenVPN  ->  linea para el servidor; deja lista la regla de PAM
  # El plugin de contrasenas comprobaba cada cuenta con el servidor detenido, y PAM espera 2 segundos cuando la clave esta
  # mal: un solo usuario vencido reintentando congelaba la conexion de TODOS. Desde la 2.5 se comprueba aparte (y la espera
  # contra quien prueba claves se conserva); en las anteriores se quita la espera.
  local nd='' pam
  dpkg --compare-versions "$1" ge 2.5 || nd=' nodelay'
  pam="auth     required pam_unix.so$nd"$'\n''account  required pam_unix.so'
  [[ $(cat /etc/pam.d/openvpn-vpspanel 2>/dev/null) == "$pam" ]] || printf '%s\n' "$pam" > /etc/pam.d/openvpn-vpspanel
  [[ -n $nd ]] || echo 'setenv deferred_auth_pam 1'
}
ovpn_max() {   # clientes a la vez segun la RAM (el tope anterior era 250)
  local r; r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  if (( r < 900 )); then echo 500; elif (( r < 3500 )); then echo 1500; else echo 4000; fi
}
ovpn_conf() {
  local plugin ver ciph proto auth
  plugin=$(find /usr/lib -name openvpn-plugin-auth-pam.so 2>/dev/null | head -1)
  [[ -n $plugin ]] || { err "No se encontro openvpn-plugin-auth-pam.so (paquete openvpn incompleto)"; return 1; }
  ver=$(openvpn --version 2>/dev/null | awk 'NR==1{print $2}'); ver=${ver:-2.4}
  auth=$(ovpn_auth "$ver")
  if dpkg --compare-versions "${ver:-2.4}" ge 2.5; then
    ciph="data-ciphers $(ovpn_ciphers)"$'\ndata-ciphers-fallback AES-128-CBC'
  else
    ciph=$'cipher AES-128-CBC\nncp-ciphers AES-128-GCM:AES-256-GCM'
  fi
  proto=tcp; [[ -e /proc/net/if_inet6 ]] || proto=tcp4
  cat > "$OVPN_DIR/server.conf" <<EOF
# VPS PANEL: OpenVPN TCP; usuario y contrasena = cuentas SSH del panel
port $PORT_OVPN
proto $proto
dev tun
ca ca.crt
cert server.crt
key server.key
dh none
ecdh-curve prime256v1
topology subnet
server ${OVPN_NET%/*} $OVPN_MASK
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
push "dhcp-option DNS 8.8.8.8"
keepalive 10 120
tcp-nodelay
tcp-queue-limit 256
txqueuelen 1000
$ciph
auth SHA256
tls-version-min 1.2
persist-key
persist-tun
verify-client-cert none
username-as-common-name
duplicate-cn
$auth
plugin $plugin openvpn-vpspanel
max-clients $(ovpn_max)
verb 3
EOF
  ovpn_client
  echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/99-vpspanel-forward.conf
  sysctl -qw net.ipv4.ip_forward=1
  svc_restart openvpn-server@server
  fw_sync
  verify openvpn OpenVPN || return 1
  [[ -n ${NOSTART:-} ]] && return 0
  info "Archivo para el cliente: $BASE/openvpn/cliente.ovpn (usuario y contrasena = cuenta SSH)"
}

ovpn_client() {   # archivo .ovpn unico: cada usuario entra con su cuenta SSH
  mkdir -p "$BASE/openvpn"
  {
    echo "# VPS PANEL - OpenVPN. Usuario y contrasena: los de tu cuenta SSH."
    echo "client"
    echo "dev tun"
    echo "proto tcp"
    echo "remote $(get_host) $PORT_OVPN"
    echo "resolv-retry infinite"
    echo "nobind"
    echo "persist-key"
    echo "persist-tun"
    echo "remote-cert-tls server"
    echo "auth-user-pass"
    echo "auth SHA256"
    echo "cipher AES-128-CBC"
    echo "ignore-unknown-option data-ciphers"
    echo "data-ciphers AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC"
    echo "verb 3"
    echo "# Por el proxy del panel (descomenta una): Squid o SOCKS Python"
    echo "# http-proxy $(get_host) $PORT_SQUID"
    echo "# http-proxy $(get_host) $PORT_SOCKS"
    echo "<ca>"
    cat "$OVPN_DIR/ca.crt"
    echo "</ca>"
  } > "$BASE/openvpn/cliente.ovpn"
}

ovpn_show() {
  [[ -s $BASE/openvpn/cliente.ovpn ]] || { err "OpenVPN no esta instalado."; return 1; }
  ovpn_client
  info "Copia este contenido en un archivo .ovpn (usuario y contrasena = cuenta SSH):"
  line_dash
  cat "$BASE/openvpn/cliente.ovpn"
  line_dash
  info "Tambien esta en: $BASE/openvpn/cliente.ovpn"
}

# ----------------------------- OpenVPN UDP ----------------------------
# Segunda instancia de OpenVPN del panel, en UDP: usa la misma CA, el mismo certificado del servidor y las
# mismas cuentas SSH (PAM) que el TCP, pero tiene su propio servicio (openvpn-server@server-udp), su
# configuracion (server-udp.conf), su red (10.8.16.0/20) y su archivo de cliente (cliente-udp.ovpn).
# Instalarla, cambiarle el puerto o quitarla no toca el OpenVPN TCP ni ningun otro servicio.
ovpnudp_excl_ok() {   # 0 si UDP Custom (si esta instalado) ya deja libre el puerto de OpenVPN UDP; si no, hay que reaplicarlo
  local l
  proto_installed udp || return 0
  l=$(sed -n 's/.*-exclude \([0-9,-]*\).*/\1/p' /etc/systemd/system/udp-custom.service 2>/dev/null | head -n1)
  puerto_en_lista "$(ovpnudp_port)" "$l"
}

inst_ovpnudp() {
  log_use ovpnudp "Instalar OpenVPN UDP"
  ensure_base || return 1
  [[ -c /dev/net/tun ]] || { err "Este VPS no tiene /dev/net/tun (TUN desactivado; en OpenVZ/LXC se activa en el panel del proveedor)."; return 1; }
  need_port ovpnudp "$PORT_OVPNUDP" udp || return 1
  if ! command -v openvpn >/dev/null 2>&1; then     # si ya esta (OpenVPN TCP) no se reinstala ni se actualiza
    info "Instalando OpenVPN..."
    apt_i openvpn || return 1
  fi
  [[ -d $OVPN_DIR ]] || { mkdir -p "$OVPN_DIR" && chmod 700 "$OVPN_DIR"; }
  if [[ ! -s $OVPN_DIR/ca.crt || ! -s $OVPN_DIR/server.crt || ! -s $OVPN_DIR/server.key ]]; then
    run "Generando certificados de OpenVPN" ovpn_mkpki || return 1
  fi
  ovpnudp_conf || return 1
  ovpnudp_excl_ok || apply_proto udp                 # UDP Custom captura casi todo el UDP: su puerto tiene que quedar excluido
  return 0
}

ovpnudp_conf() {
  local plugin ver ciph proto auth rapido
  plugin=$(find /usr/lib -name openvpn-plugin-auth-pam.so 2>/dev/null | head -1)
  [[ -n $plugin ]] || { err "No se encontro openvpn-plugin-auth-pam.so (paquete openvpn incompleto)"; return 1; }
  ver=$(openvpn --version 2>/dev/null | awk 'NR==1{print $2}'); ver=${ver:-2.4}
  auth=$(ovpn_auth "$ver")                       # la misma regla de PAM que usa OpenVPN TCP (solo se escribe si cambia)
  if dpkg --compare-versions "${ver:-2.4}" ge 2.5; then
    ciph="data-ciphers $(ovpn_ciphers)"$'\ndata-ciphers-fallback AES-128-CBC'
  else
    ciph=$'cipher AES-128-CBC\nncp-ciphers AES-128-GCM:AES-256-GCM'
  fi
  proto=udp; [[ -e /proc/net/if_inet6 ]] || proto=udp4
  # escribe sin preguntar antes si se puede (medido: 30 % menos CPU por MB); la 2.7 ya no tiene esa opcion
  rapido=fast-io; dpkg --compare-versions "$ver" ge 2.7 && rapido='# fast-io: no existe desde la 2.7'
  cat > "$OVPN_DIR/server-udp.conf" <<EOF
# VPS PANEL: OpenVPN UDP; usuario y contrasena = cuentas SSH del panel
port $PORT_OVPNUDP
proto $proto
dev tun
ca ca.crt
cert server.crt
key server.key
dh none
ecdh-curve prime256v1
topology subnet
server ${OVPN_UDP_NET%/*} $OVPN_MASK
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
push "dhcp-option DNS 8.8.8.8"
keepalive 10 60
$rapido
txqueuelen 1000
$ciph
auth SHA256
tls-version-min 1.2
persist-key
persist-tun
verify-client-cert none
username-as-common-name
duplicate-cn
$auth
plugin $plugin openvpn-vpspanel
max-clients $(ovpn_max)
verb 3
EOF
  ovpnudp_client
  grep -qx 'net.ipv4.ip_forward=1' /etc/sysctl.d/99-vpspanel-forward.conf 2>/dev/null ||
    echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/99-vpspanel-forward.conf
  sysctl -qw net.ipv4.ip_forward=1
  svc_restart openvpn-server@server-udp
  fw_sync
  verify ovpnudp "OpenVPN UDP" || return 1
  veil_upstream_sync                                  # el disfraz VEIL (si esta activado) sigue el puerto de OpenVPN UDP
  [[ -n ${NOSTART:-} ]] && return 0
  info "Archivo para el cliente: $BASE/openvpn/cliente-udp.ovpn (usuario y contrasena = cuenta SSH)"
}

ovpnudp_client() {   # archivo .ovpn de UDP: cada usuario entra con su cuenta SSH
  mkdir -p "$BASE/openvpn"
  {
    echo "# VPS PANEL - OpenVPN UDP. Usuario y contrasena: los de tu cuenta SSH."
    echo "client"
    echo "dev tun"
    echo "proto udp"
    echo "remote $(get_host) $PORT_OVPNUDP"
    echo "resolv-retry infinite"
    echo "nobind"
    echo "persist-key"
    echo "persist-tun"
    echo "remote-cert-tls server"
    echo "auth-user-pass"
    echo "auth SHA256"
    echo "cipher AES-128-CBC"
    echo "ignore-unknown-option data-ciphers"
    echo "data-ciphers AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC"
    echo "explicit-exit-notify 1"
    echo "verb 3"
    echo "<ca>"
    cat "$OVPN_DIR/ca.crt"
    echo "</ca>"
  } > "$BASE/openvpn/cliente-udp.ovpn"
}

ovpnudp_show() {
  [[ -f $OVPN_DIR/server-udp.conf ]] || { err "OpenVPN UDP no esta instalado."; return 1; }
  ovpnudp_client
  info "Copia este contenido en un archivo .ovpn (usuario y contrasena = cuenta SSH):"
  line_dash
  cat "$BASE/openvpn/cliente-udp.ovpn"
  line_dash
  info "Tambien esta en: $BASE/openvpn/cliente-udp.ovpn"
}

# ----------------- Disfraz VEIL para OpenVPN UDP (datos moviles) ---------------
# Algunos operadores moviles reconocen OpenVPN por la forma de su primer paquete y cortan ese flujo: con Wi-Fi
# conecta y con datos moviles no. El disfraz VEIL (Tunelo 1.5 o mas nuevo) cifra cada datagrama con una clave del
# perfil, le da un tamano variable y lo manda a un puerto distinto de una ventana de puertos (por defecto
# 6000-6063/udp), que es lo que hace UDP Custom y por eso pasa. El servicio vpspanel-veil (vps-veil.py) abre esos
# datagramas y se los entrega al OpenVPN UDP de siempre (127.0.0.1:1194). Es opcional: OpenVPN UDP, UDP Custom y el
# resto no se tocan (ni se reinician) y quitarlo no cambia nada mas. UDP Custom reparte casi todo el UDP con DNAT:
# la ventana se deja libre con una regla de nat que el propio servicio coloca la primera y repone cada 20 segundos.
# Como los clientes de UDP Custom saltan por 1-9999, algunos de sus datagramas caen en la ventana: el rele no los
# entiende (no son veil) y, si UDP Custom esta instalado, se los pasa (FALLBACK=127.0.0.1:puerto de UDP Custom).
veil_installed() { [[ -s $VEIL_DIR/veil.conf && -f $VEIL_UNITFILE ]]; }   # sin la unidad (copia restaurada en otro VPS) se puede activar de nuevo con la misma clave
veil_get() { sed -n "s/^$1=//p" "$VEIL_DIR/veil.conf" 2>/dev/null | head -n1; }
veil_win() { local w; w=$(veil_get PORTS); echo "${w:-$VEIL_WIN}"; }

veil_win_ok() {   # "6000-6063" -> 0 si es una ventana valida (de 1 a 65535, hasta 1024 puertos)
  local a b
  [[ $1 =~ ^([0-9]{1,5})-([0-9]{1,5})$ ]] || return 1
  a=$(( 10#${BASH_REMATCH[1]} )); b=$(( 10#${BASH_REMATCH[2]} ))
  (( a >= 1 && b <= 65535 && a <= b && b - a <= 1023 ))
}

veil_busy() {   # ventana -> puertos UDP de la ventana que ya usa otro programa (uno por linea)
  ss -H -lun 2>/dev/null | awk -v lo="${1%-*}" -v hi="${1#*-}" \
    '{ n = split($4, a, ":"); p = a[n] + 0; if (p >= lo + 0 && p <= hi + 0) print p }'
}

veil_tool() {   # el rele (vps-veil.py): se instala solo si cambia
  local t rc=1
  t=$(mktemp) || return 1
  cat > "$t" <<'PYEOF' || { rm -f "$t"; return 1; }
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""vps-veil.py - rele UDP "veil" de Tunelo para OpenVPN (lo instala VPS PANEL, opcion de menu 31).

Algunos operadores moviles reconocen OpenVPN por su primer paquete y cortan el flujo. Este rele escucha en una ventana de
puertos UDP, abre los datagramas cifrados que manda Tunelo (sin cabecera reconocible, de tamano variable y hacia puertos
distintos) y se los entrega a OpenVPN (127.0.0.1:1194). Lo que OpenVPN contesta vuelve cifrado por el mismo puerto por el
que llego el ultimo paquete de ese cliente. OpenVPN conserva su propio TLS: esto solo oculta la forma del trafico.

Lo que llega a la ventana y NO es veil (por ejemplo los clientes de UDP Custom, que saltan por los puertos 1-9999) no se
pierde: si el conf trae FALLBACK=127.0.0.1:PUERTO, el rele se lo pasa tal cual a UDP Custom y devuelve sus respuestas al
cliente por el mismo puerto de la ventana, igual que haria el DNAT de UDP Custom si la ventana no estuviera apartada.

Formato de cada datagrama (todo salvo el nonce va cifrado):
    nonce(8) | cuerpo cifrado | etiqueta(4)
    cuerpo = sesion(4, BE) | longitud(2, BE) | datos | relleno
    ek = SHA256("tunelo-veil-enc" + K)   mk = SHA256("tunelo-veil-mac" + K)
    bloque i del flujo de cifrado = SHA256(ek + nonce + be32(i))
    etiqueta = HMAC-SHA256(mk, nonce + cuerpo cifrado)[:4]
Es el mismo formato que OvpnVeil.kt (Tunelo). Solo biblioteca estandar (Python 3.6 o mas nuevo).

Uso:
    vps-veil.py --conf /etc/vpspanel/veil/veil.conf     (servicio)
    vps-veil.py --genkey                                  (imprime una clave nueva de 16 bytes en hexadecimal)
    vps-veil.py --selftest                                (prueba del formato con un vector conocido)
    vps-veil.py --probe HOST --ports 6000-6063 --key HEX  (envia un saludo OpenVPN disfrazado y espera la respuesta)
"""
import hashlib
import hmac
import os
import random
import selectors
import signal
import socket
import struct
import subprocess
import sys
import time

NONCE, HEAD, TAG = 8, 6, 4
OVERHEAD = NONCE + HEAD + TAG
IDLE_SECONDS = 180
MAX_SESSIONS = 512
FB_IDLE = 300          # segundos sin trafico para cerrar el socket de un cliente que no es veil (FALLBACK)
FB_MAX = 200           # clientes que no son veil atendidos a la vez; la basura de Internet no puede agotar los descriptores
FB_TAKEOVER = 30       # con la tabla llena, se cede el sitio al cliente mas callado si lleva tanto sin hablar
LOG_EVERY = 300
FW_EVERY = 20          # cada cuantos segundos se reafirman las reglas de iptables (si FW_KEEP=1)

# Vector conocido (el mismo que comprueban las pruebas de Tunelo): clave 000102..0f, sesion 0x01020304,
# nonce 0001020304050607, datos 'hola veil', relleno 3.
KAT_KEY = bytes(range(16))
KAT_SESSION = 0x01020304
KAT_NONCE = bytes(range(8))
KAT_DATA = b"hola veil"
KAT_PAD = 3
KAT_WIRE = "00010203040506078f2ee31d6d676671271b3dace97a046dba7b5f92ddf7"


def derive(key):
    return (hashlib.sha256(b"tunelo-veil-enc" + key).digest(),
            hashlib.sha256(b"tunelo-veil-mac" + key).digest())


def xor_keystream(ek, nonce, data):
    n = len(data)
    if n == 0:
        return b""
    base = ek + nonce
    ks = b"".join(hashlib.sha256(base + struct.pack(">I", i)).digest() for i in range((n + 31) // 32))[:n]
    return (int.from_bytes(data, "big") ^ int.from_bytes(ks, "big")).to_bytes(n, "big")


def seal(ek, mk, session, data, nonce, pad):
    body = struct.pack(">IH", session & 0xFFFFFFFF, len(data)) + data + (b"\x00" * pad)
    enc = xor_keystream(ek, nonce, body)
    tag = hmac.new(mk, nonce + enc, hashlib.sha256).digest()[:TAG]
    return nonce + enc + tag


def opened(ek, mk, wire):
    """(sesion, datos) o None si la etiqueta no coincide o el datagrama esta mal formado."""
    if len(wire) < OVERHEAD:
        return None
    nonce, enc, tag = wire[:NONCE], wire[NONCE:-TAG], wire[-TAG:]
    if not hmac.compare_digest(hmac.new(mk, nonce + enc, hashlib.sha256).digest()[:TAG], tag):
        return None
    body = xor_keystream(ek, nonce, enc)
    session, n = struct.unpack(">IH", body[:HEAD])
    if n > len(body) - HEAD:
        return None
    return session, body[HEAD:HEAD + n]


def pad_for(data_len, rnd):
    base = data_len + OVERHEAD
    if base < 128:
        return max(0, 48 + rnd.randrange(113) - base)
    if base < 1200:
        return rnd.randrange(16)
    return 0


class Veil(object):
    def __init__(self, key):
        self.ek, self.mk = derive(key)
        self.rnd = random.Random()

    def seal(self, session, data):
        return seal(self.ek, self.mk, session, data, os.urandom(NONCE), pad_for(len(data), self.rnd))

    def open(self, wire):
        return opened(self.ek, self.mk, wire)


def selftest():
    ek, mk = derive(KAT_KEY)
    wire = seal(ek, mk, KAT_SESSION, KAT_DATA, KAT_NONCE, KAT_PAD)
    ok = True
    if wire.hex() != KAT_WIRE:
        print("FALLO: el vector conocido no coincide:", wire.hex())
        ok = False
    back = opened(ek, mk, wire)
    if back != (KAT_SESSION, KAT_DATA):
        print("FALLO: no se pudo abrir lo que se cifro")
        ok = False
    bad = bytearray(wire)
    bad[10] ^= 1
    if opened(ek, mk, bytes(bad)) is not None:
        print("FALLO: se acepto un datagrama alterado")
        ok = False
    v = Veil(KAT_KEY)
    rnd = random.Random(1)
    for n in (0, 1, 14, 26, 60, 109, 110, 500, 1181, 1182, 1400):
        data = bytes(rnd.randrange(256) for _ in range(n))
        w = v.seal(7, data)
        if v.open(w) != (7, data) or len(w) < n + OVERHEAD or len(w) > 1500:
            print("FALLO: ida y vuelta con", n, "bytes")
            ok = False
    print("selftest:", "OK" if ok else "FALLO", "wire=" + wire.hex())
    return 0 if ok else 1


def parse_ports(text):
    parts = text.split("-")
    lo = int(parts[0])
    hi = int(parts[1]) if len(parts) > 1 else lo
    if not (1 <= lo <= hi <= 65535) or hi - lo > 1023:
        raise ValueError("ventana de puertos no valida: " + text)
    return lo, hi


def read_conf(path):
    conf = {}
    with open(path, "r") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            conf[k.strip().upper()] = v.strip()
    return conf


def log(msg):
    sys.stderr.write("veil: " + msg + "\n")
    sys.stderr.flush()


class Sess(object):
    __slots__ = ("cid", "up", "addr", "lsock", "seen")

    def __init__(self, cid, up, addr, lsock, seen):
        self.cid, self.up, self.addr, self.lsock, self.seen = cid, up, addr, lsock, seen


class Fb(object):
    """Un cliente que no habla veil (p. ej. UDP Custom): su socket hacia FALLBACK y el puerto de la ventana por el que contestarle."""
    __slots__ = ("addr", "up", "lsock", "seen")

    def __init__(self, addr, up, lsock, seen):
        self.addr, self.up, self.lsock, self.seen = addr, up, lsock, seen


def parse_hostport(text, default_host="127.0.0.1"):
    host, _, port = text.rpartition(":")
    return (host or default_host, int(port))


def open_udp(target):
    """Un socket UDP sin bloqueo conectado a target, o None si no se pudo (p. ej. sin descriptores libres)."""
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    except OSError:
        return None
    try:
        s.setblocking(False)
        s.connect(target)
    except OSError:
        s.close()
        return None
    return s


def serve(conf_path):
    conf = read_conf(conf_path)
    key = bytes.fromhex(conf["KEY"])
    lo, hi = parse_ports(conf.get("PORTS", "6000-6063"))
    upstream = parse_hostport(conf.get("UPSTREAM", "127.0.0.1:1194"))
    fallback = None
    fb_text = conf.get("FALLBACK", "").strip()
    if fb_text:
        try:
            fallback = parse_hostport(fb_text)
        except ValueError:
            log("FALLBACK no valido (%s); se ignora" % fb_text)
        if fallback is not None and (not 1 <= fallback[1] <= 65535 or (lo <= fallback[1] <= hi and fallback[0] in (
                "127.0.0.1", "0.0.0.0", "localhost"))):
            log("FALLBACK apunta a la propia ventana o a un puerto no valido (%s); se ignora" % fb_text)
            fallback = None
    bind = conf.get("BIND", "0.0.0.0")
    fw_helper = conf.get("FW_HELPER", "") if conf.get("FW_KEEP", "0") == "1" else ""
    veil = Veil(key)
    sel = selectors.DefaultSelector()
    bound = []
    for p in range(lo, hi + 1):
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            try:
                s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1 << 20)
            except OSError:
                pass
            s.bind((bind, p))
        except OSError as e:
            log("no se pudo abrir el puerto %d/udp (%s); se omite" % (p, e))
            s.close()
            continue
        s.setblocking(False)
        sel.register(s, selectors.EVENT_READ, None)
        bound.append(s)
    if not bound:
        log("ningun puerto de la ventana %d-%d esta libre" % (lo, hi))
        return 2
    log("escuchando %d puertos UDP (%d-%d) -> %s:%d" % (len(bound), lo, hi, upstream[0], upstream[1]))
    if fallback is not None:
        log("lo que no es veil se pasa a %s:%d (UDP Custom)" % fallback)

    sessions = {}
    fb = {}
    stats = {"in": 0, "out": 0, "bad": 0, "new": 0, "fb_in": 0, "fb_out": 0, "fb_new": 0}
    state = {"stop": False, "last_gc": time.monotonic(), "last_log": time.monotonic(), "full_logged": 0.0,
             "open_logged": 0.0, "last_fw": time.monotonic(), "fw_proc": None}

    def stop(*_):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    def fb_drop(f):
        fb.pop(f.addr, None)
        try:
            sel.unregister(f.up)
        except (KeyError, ValueError):
            pass
        f.up.close()

    def to_fallback(lsock, data, addr):
        now = time.monotonic()
        f = fb.get(addr)
        if f is None:
            if len(fb) >= FB_MAX:
                oldest = min(fb.values(), key=lambda x: x.seen)
                if now - oldest.seen < FB_TAKEOVER:
                    return
                fb_drop(oldest)
            up = open_udp(fallback)
            if up is None:
                return
            f = Fb(addr, up, lsock, now)
            fb[addr] = f
            sel.register(up, selectors.EVENT_READ, f)
            stats["fb_new"] += 1
        f.lsock, f.seen = lsock, now
        stats["fb_in"] += 1
        try:
            f.up.send(data)
        except OSError:
            pass

    def from_fallback(f):
        for _ in range(64):
            try:
                data = f.up.recv(65535)
            except (BlockingIOError, InterruptedError):
                return
            except OSError:
                return
            try:
                f.lsock.sendto(data, f.addr)
                stats["fb_out"] += 1
            except OSError:
                pass

    def from_client(lsock, data, addr):
        r = veil.open(data)
        if r is None:
            stats["bad"] += 1
            if fallback is not None:
                to_fallback(lsock, data, addr)
            return
        cid, payload = r
        now = time.monotonic()
        s = sessions.get(cid)
        if s is None:
            if len(sessions) >= MAX_SESSIONS:
                if now - state["full_logged"] > 60:
                    state["full_logged"] = now
                    log("demasiadas sesiones (%d); se ignoran las nuevas" % len(sessions))
                return
            up = open_udp(upstream)
            if up is None:
                if now - state["open_logged"] > 60:
                    state["open_logged"] = now
                    log("no se pudo preparar el reenvio a %s:%d" % (upstream[0], upstream[1]))
                return
            s = Sess(cid, up, addr, lsock, now)
            sessions[cid] = s
            sel.register(up, selectors.EVENT_READ, s)
            stats["new"] += 1
            log("sesion %08x desde %s:%d" % (cid, addr[0], addr[1]))
        s.addr, s.lsock, s.seen = addr, lsock, now
        stats["in"] += 1
        if payload:
            try:
                s.up.send(payload)
            except OSError:
                pass

    def from_upstream(s):
        for _ in range(64):
            try:
                data = s.up.recv(65535)
            except (BlockingIOError, InterruptedError):
                return
            except OSError:
                return
            try:
                s.lsock.sendto(veil.seal(s.cid, data), s.addr)
                stats["out"] += 1
            except OSError:
                pass

    try:
        while True:
            for key_, _ in sel.select(5):
                if key_.data is None:
                    lsock = key_.fileobj
                    for _ in range(64):
                        try:
                            data, addr = lsock.recvfrom(65535)
                        except (BlockingIOError, InterruptedError):
                            break
                        except OSError:
                            break
                        from_client(lsock, data, addr)
                elif isinstance(key_.data, Fb):
                    from_fallback(key_.data)
                else:
                    from_upstream(key_.data)
            now = time.monotonic()
            if now - state["last_gc"] > 10:
                state["last_gc"] = now
                for cid in [c for c, s in sessions.items() if now - s.seen > IDLE_SECONDS]:
                    s = sessions.pop(cid)
                    try:
                        sel.unregister(s.up)
                    except (KeyError, ValueError):
                        pass
                    s.up.close()
                for f in [f for f in fb.values() if now - f.seen > FB_IDLE]:
                    fb_drop(f)
            if fw_helper:
                # UDP Custom reparte el UDP con DNAT: si se reinicia, sus reglas pueden quedar por delante de la nuestra
                p = state["fw_proc"]
                if p is not None and p.poll() is not None:
                    state["fw_proc"] = p = None
                if p is None and now - state["last_fw"] > FW_EVERY:
                    state["last_fw"] = now
                    try:
                        state["fw_proc"] = subprocess.Popen([fw_helper, "up"], stdout=subprocess.DEVNULL,
                                                            stderr=subprocess.DEVNULL)
                    except OSError:
                        fw_helper = ""
            if now - state["last_log"] > LOG_EVERY:
                state["last_log"] = now
                if stats["in"] or stats["out"] or stats["bad"]:
                    log("sesiones=%d nuevas=%d entrada=%d salida=%d no_veil=%d" % (
                        len(sessions), stats["new"], stats["in"], stats["out"], stats["bad"]))
                    if fallback is not None:
                        log("UDP Custom por la ventana: clientes=%d nuevos=%d entrada=%d salida=%d" % (
                            len(fb), stats["fb_new"], stats["fb_in"], stats["fb_out"]))
    except SystemExit:
        pass
    finally:
        p = state["fw_proc"]
        if p is not None and p.poll() is None:
            p.kill()
        for s in list(sessions.values()):
            s.up.close()
        for f in list(fb.values()):
            f.up.close()
        for s in bound:
            s.close()
    log("detenido")
    return 0


def probe(host, ports, key_hex, timeout):
    """Envia un saludo OpenVPN (14 bytes) disfrazado y comprueba que llega la respuesta (26 bytes, 0x40)."""
    lo, hi = parse_ports(ports)
    veil = Veil(bytes.fromhex(key_hex))
    addr = socket.gethostbyname(host)
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(0.5)
    sid = os.urandom(8)
    reset = b"\x38" + sid + b"\x00" + b"\x00\x00\x00\x00"
    cid = struct.unpack(">I", os.urandom(4))[0]
    deadline = time.monotonic() + timeout
    tries = 0
    ok = False
    seen = None
    while time.monotonic() < deadline and not ok:
        tries += 1
        s.sendto(veil.seal(cid, reset), (addr, random.randint(lo, hi)))
        t_end = min(deadline, time.monotonic() + 1.0)
        while time.monotonic() < t_end:
            try:
                data, frm = s.recvfrom(65535)
            except socket.timeout:
                continue
            if frm[0] != addr:
                continue
            r = veil.open(data)
            if r and r[0] == cid:
                seen = (frm[1], r[1])
                ok = len(r[1]) >= 14 and (r[1][0] >> 3) == 8 and r[1][1:9] != sid
                break
    s.close()
    if ok:
        print("PROBE OK: respuesta de OpenVPN a traves del veil (desde el puerto %d, %d bytes, intento %d)" % (seen[0], len(seen[1]), tries))
        return 0
    print("PROBE FALLO: sin respuesta valida en %.0f s (%d intentos)" % (timeout, tries))
    return 1


def main(argv):
    if "--genkey" in argv:
        print(os.urandom(16).hex())
        return 0
    if "--selftest" in argv:
        return selftest()
    if "--conf" in argv:
        return serve(argv[argv.index("--conf") + 1])
    if "--probe" in argv:
        def opt(name, default=None):
            return argv[argv.index(name) + 1] if name in argv else default
        return probe(opt("--probe"), opt("--ports", "6000-6063"), opt("--key"), float(opt("--timeout", "4")))
    sys.stderr.write(__doc__)
    return 64


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PYEOF
  tool_put "$t" /usr/local/bin/vps-veil.py && rc=0
  rm -f "$t"
  return $rc
}

veil_fw_tool() {   # vps-veil-fw: abre y cierra la ventana en iptables (lo llama la unidad y el propio rele)
  local t rc=1
  t=$(mktemp) || return 1
  cat > "$t" <<'EOF' || { rm -f "$t"; return 1; }
#!/bin/bash
# vps-veil-fw up|down: regla de iptables de la ventana de puertos UDP del rele VEIL
#   INPUT acepta la ventana; nat/PREROUTING la deja sin tocar (UDP Custom reparte casi todo el UDP con DNAT), y esa
#   regla va siempre la primera de la cadena: si UDP Custom se reinicia y pone las suyas delante, "up" la sube otra vez.
W=$(sed -n 's/^PORTS=//p' /etc/vpspanel/veil/veil.conf 2>/dev/null | head -n1)
[[ ${W:-} =~ ^([0-9]+)-([0-9]+)$ ]] || exit 0
R="${BASH_REMATCH[1]}:${BASH_REMATCH[2]}"
command -v iptables >/dev/null 2>&1 || exit 0
ipt() { iptables -w "$@"; }
rule=(-p udp -m udp --dport "$R" -m comment --comment tunelo-veil -j ACCEPT)
case ${1:-} in
  up)
    ipt -C INPUT "${rule[@]}" 2>/dev/null || ipt -I INPUT 1 "${rule[@]}" 2>/dev/null ||
      ipt -I INPUT 1 -p udp --dport "$R" -j ACCEPT 2>/dev/null
    if [[ $(ipt -t nat -S PREROUTING 2>/dev/null | sed -n 2p) != *"--comment tunelo-veil"* ]]; then
      while ipt -t nat -D PREROUTING "${rule[@]}" 2>/dev/null; do :; done
      ipt -t nat -I PREROUTING 1 "${rule[@]}" 2>/dev/null
    fi ;;
  down)
    while ipt -D INPUT "${rule[@]}" 2>/dev/null; do :; done
    while ipt -D INPUT -p udp --dport "$R" -j ACCEPT 2>/dev/null; do :; done
    while ipt -t nat -D PREROUTING "${rule[@]}" 2>/dev/null; do :; done ;;
esac
exit 0
EOF
  tool_put "$t" /usr/local/bin/vps-veil-fw && rc=0
  rm -f "$t"
  return $rc
}

veil_fw_open() {   # ventana -> la abre en ufw y firewalld si estan activos (iptables lo hace la unidad al iniciar)
  local r=${1/-/:}
  if command -v ufw >/dev/null 2>&1 && [[ $(ufw status 2>/dev/null) == *'Status: active'* ]]; then
    ufw allow "$r/udp" >/dev/null 2>&1
  fi
  if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
    firewall-cmd -q --add-port="$1/udp" 2>/dev/null
    firewall-cmd -q --permanent --add-port="$1/udp" 2>/dev/null
  fi
  return 0
}

veil_fw_close() {   # ventana -> la cierra en ufw y firewalld
  local r=${1/-/:}
  if command -v ufw >/dev/null 2>&1 && [[ $(ufw status 2>/dev/null) == *'Status: active'* ]]; then
    ufw delete allow "$r/udp" >/dev/null 2>&1
  fi
  if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
    firewall-cmd -q --remove-port="$1/udp" 2>/dev/null
    firewall-cmd -q --permanent --remove-port="$1/udp" 2>/dev/null
  fi
  return 0
}

veil_client() {   # archivo .ovpn con el disfraz: lo de OpenVPN UDP mas la clave y la ventana (solo Tunelo 1.5 o mas nuevo)
  local w
  w=$(veil_win)
  mkdir -p "$BASE/openvpn"
  {
    echo "# VPS PANEL - OpenVPN UDP con disfraz VEIL (Tunelo 1.5 o mas nuevo). Usuario y contrasena: los de tu cuenta SSH."
    echo "client"
    echo "dev tun"
    echo "proto udp"
    echo "remote $(get_host) ${w%-*}"
    echo "resolv-retry infinite"
    echo "nobind"
    echo "persist-key"
    echo "persist-tun"
    echo "remote-cert-tls server"
    echo "auth-user-pass"
    echo "auth SHA256"
    echo "cipher AES-128-CBC"
    echo "ignore-unknown-option data-ciphers"
    echo "data-ciphers AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC"
    echo "explicit-exit-notify 1"
    echo "ignore-unknown-option tunelo-veil"
    echo "tunelo-veil $(veil_get KEY) $w"
    echo "verb 3"
    echo "<ca>"
    cat "$OVPN_DIR/ca.crt"
    echo "</ca>"
  } > "$BASE/openvpn/cliente-udp-veil.ovpn"
}

veil_show() {
  veil_installed || { err "El disfraz VEIL no esta activado (OPENVPN UDP > ACTIVAR DISFRAZ VEIL)."; return 1; }
  veil_client
  info "Importalo en Tunelo 1.5 o mas nuevo (Protocolo > OpenVPN > Pegar). Usuario y contrasena = cuenta SSH:"
  line_dash
  cat "$BASE/openvpn/cliente-udp-veil.ovpn"
  line_dash
  info "Tambien esta en: $BASE/openvpn/cliente-udp-veil.ovpn"
}

veil_upstream_sync() {   # si cambio el puerto de OpenVPN UDP, el rele apunta al nuevo
  local up
  veil_installed || return 0
  up=127.0.0.1:$(ovpnudp_port)
  [[ $(veil_get UPSTREAM) == "$up" ]] && return 0
  sed -i "s/^UPSTREAM=.*/UPSTREAM=$up/" "$VEIL_DIR/veil.conf" && svc_restart "$VEIL_UNIT"
  return 0
}

veil_fb_value() {   # a donde pasa el rele lo que llega a la ventana y no es veil: UDP Custom, si esta instalado
  proto_installed udp && [[ $PORT_UDP =~ ^[0-9]{1,5}$ ]] && echo "127.0.0.1:$PORT_UDP"
  return 0
}

veil_fallback_sync() {   # UDP Custom instalado, con otro puerto o quitado: el rele sigue pasandole lo que no es veil
  local fb
  veil_installed || return 0
  fb=$(veil_fb_value)
  [[ $(veil_get FALLBACK) == "$fb" ]] && return 0
  sed -i '/^FALLBACK=/d' "$VEIL_DIR/veil.conf"
  if [[ -n $fb ]]; then echo "FALLBACK=$fb" >> "$VEIL_DIR/veil.conf"; fi
  svc_restart "$VEIL_UNIT"
  return 0
}

veil_check() {   # espera a que el rele quede activo y lo prueba de verdad: saludo de OpenVPN disfrazado -> respuesta
  local i out='' key w
  [[ -n ${NOSTART:-} ]] && return 0
  key=$(veil_get KEY); w=$(veil_win)
  for (( i = 0; i < 24; i++ )); do
    sleep 0.5
    systemctl is-active --quiet "$VEIL_UNIT" 2>/dev/null || { out="el servicio $VEIL_UNIT no esta activo"; continue; }
    if out=$(python3 /usr/local/bin/vps-veil.py --probe 127.0.0.1 --ports "$w" --key "$key" --timeout 4 2>&1); then
      ok "VEIL activo y respondiendo (${out#PROBE OK: })"
      logln "verificado: VEIL -> $out"
      return 0
    fi
  done
  logln "FALLO: VEIL -> $out"
  err "El disfraz VEIL no responde: ${out#PROBE FALLO: }"
  info "Revisa que OpenVPN UDP este activo y mira: journalctl -u $VEIL_UNIT -n 20"
  return 1
}

veil_unit() {   # el rele nativo (vps-motor veil) o, si no se puede, vps-veil.py: el mismo formato y el mismo veil.conf
  local cmd
  if motor_use veil; then cmd="$MOTOR veil --conf $VEIL_DIR/veil.conf"
  else cmd="$(command -v python3 || echo /usr/bin/python3) /usr/local/bin/vps-veil.py --conf $VEIL_DIR/veil.conf"; fi
  mkunit "$VEIL_UNIT" "VEIL - rele UDP cifrado para OpenVPN" "$cmd" \
    "ExecStartPre=-/usr/local/bin/vps-veil-fw up
ExecStopPost=-/usr/local/bin/vps-veil-fw down" \
    "After=vps-firewall.service ufw.service firewalld.service netfilter-persistent.service nftables.service"
}

inst_veil() {   # activa el disfraz VEIL (opcional); repetirlo conserva la clave y los perfiles ya entregados
  local w key up busy fb
  log_use veil "Activar disfraz VEIL"
  proto_installed ovpnudp || { err "El disfraz VEIL se apoya en OpenVPN UDP: instalalo primero."; return 1; }
  command -v python3 >/dev/null 2>&1 || { err "Falta python3 en este VPS."; return 1; }
  w=$(veil_win)
  veil_win_ok "$w" || { err "Ventana de puertos no valida: $w (ejemplo: 6000-6063)."; return 1; }
  if ! systemctl is-active --quiet "$VEIL_UNIT" 2>/dev/null; then
    busy=$(veil_busy "$w" | paste -sd, -)
    if [[ -n $busy ]]; then
      err "Puertos UDP de la ventana $w ya en uso: $busy"
      info "Libera esos puertos o usa otra ventana: VEIL_WIN=7000-7063 vpspanel"
      return 1
    fi
  fi
  mkdir -p "$VEIL_DIR" && chmod 700 "$VEIL_DIR"
  veil_tool || { err "No se pudo instalar el rele (disco lleno?)."; return 1; }
  veil_fw_tool || { err "No se pudo instalar vps-veil-fw (disco lleno?)."; return 1; }
  key=$(veil_get KEY)
  [[ $key =~ ^[0-9a-f]{32}$ ]] || key=$(python3 /usr/local/bin/vps-veil.py --genkey 2>/dev/null)
  [[ $key =~ ^[0-9a-f]{32}$ ]] || { err "No se pudo crear la clave del disfraz."; return 1; }
  up=127.0.0.1:$(ovpnudp_port)
  fb=$(veil_fb_value)
  (
    umask 077
    cat > "$VEIL_DIR/veil.conf" <<EOF
# VPS PANEL: rele VEIL de OpenVPN UDP. La clave es la del perfil del cliente: no la publiques.
KEY=$key
PORTS=$w
UPSTREAM=$up
BIND=0.0.0.0
FW_KEEP=1
FW_HELPER=/usr/local/bin/vps-veil-fw
EOF
    if [[ -n $fb ]]; then echo "FALLBACK=$fb" >> "$VEIL_DIR/veil.conf"; fi
  )
  veil_fw_open "$w"
  veil_client
  install_motor
  veil_unit
  if ! veil_check; then
    motor_use veil || return 1
    warn "El motor nativo no funciona en este VPS: se usa el rele en Python."
    touch "$BASE/motor.off.veil"
    veil_unit
    veil_check || return 1
  fi
  [[ -n ${NOSTART:-} ]] && return 0
  info "Archivo para Tunelo 1.5 o mas nuevo: $BASE/openvpn/cliente-udp-veil.ovpn (usuario y contrasena = cuenta SSH)"
  info "Si tu proveedor tiene firewall propio (Security List / Security Group), abre tambien $w/udp alli."
}

veil_remove() {   # quita el disfraz (servicio, programa, reglas y clave); OpenVPN UDP y lo demas no se tocan
  local w
  w=$(veil_win)
  systemctl disable --now "$VEIL_UNIT" >/dev/null 2>&1
  [[ -x /usr/local/bin/vps-veil-fw ]] && /usr/local/bin/vps-veil-fw down
  veil_fw_close "$w"
  rm -f "$VEIL_UNITFILE" /usr/local/bin/vps-veil.py /usr/local/bin/vps-veil-fw \
    "$BASE/openvpn/cliente-udp-veil.ovpn"
  rm -rf "$VEIL_DIR"
  systemctl daemon-reload
  return 0
}

veil_uninstall() {   # desde el administrador de OpenVPN UDP
  local c=''
  veil_installed || { err "El disfraz VEIL no esta activado."; return 1; }
  rd "QUITAR EL DISFRAZ VEIL? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  log_use veil "Quitar disfraz VEIL"
  veil_remove
  ok "Disfraz VEIL quitado (OpenVPN UDP sigue como estaba)"
}

veil_diag() {   # el disfraz VEIL dentro del diagnostico de OpenVPN UDP
  local st w key out fb
  veil_installed || return 0
  w=$(veil_win); key=$(veil_get KEY)
  st=$(systemctl show -p ActiveState,SubState --value "$VEIL_UNIT" 2>/dev/null | paste -sd/ -)
  field "VEIL:" "$VEIL_UNIT ($st), ventana $w/udp" "$( [[ $st == active/* ]] && echo "$GRN" || echo "$RED")"
  if out=$(python3 /usr/local/bin/vps-veil.py --probe 127.0.0.1 --ports "$w" --key "$key" --timeout 4 2>&1); then
    field "PRUEBA VEIL:" "OK: ${out#PROBE OK: }" "$GRN"
  else
    field "PRUEBA VEIL:" "FALLA: ${out#PROBE FALLO: }" "$RED"
  fi
  if [[ $(iptables -w -t nat -S PREROUTING 2>/dev/null | sed -n 2p) == *"--comment tunelo-veil"* ]]; then
    field "NAT:" "la ventana esta libre de UDP Custom (regla la primera)" "$GRN"
  else
    field "NAT:" "falta la regla de la ventana (el servicio la repone en 20 s)" "$YEL"
  fi
  fb=$(veil_get FALLBACK)
  if [[ -n $fb ]]; then
    field "UDP CUSTOM:" "se le pasa lo que llega a la ventana y no es veil ($fb)" "$GRN"
  elif proto_installed udp; then
    field "UDP CUSTOM:" "sus clientes pierden lo que cae en la ventana (repite ACTIVAR DISFRAZ VEIL)" "$YEL"
  fi
  printf ' %sULTIMOS MENSAJES (journalctl -u %s):%s\n' "$BLU" "$VEIL_UNIT" "$RST"
  journalctl -u "$VEIL_UNIT" -n 6 --no-pager -o cat 2>/dev/null | gray_lines 6
}

# ------------------------------ WireGuard -----------------------------
inst_wireguard() {
  log_use wireguard "Instalar WireGuard"
  ensure_base || return 1
  if [[ ! -f $WG_CONF && -s $BASE/wireguard/wg0.conf.bak ]]; then   # reinstalacion: recupera los clientes
    mkdir -p /etc/wireguard; cp "$BASE/wireguard/wg0.conf.bak" "$WG_CONF"; chmod 600 "$WG_CONF"
  fi
  [[ -f $WG_CONF ]] || need_port wireguard "$PORT_WG" udp || return 1
  info "Instalando WireGuard..."
  apt_i wireguard-tools iproute2 || return 1
  apt_i qrencode >/dev/null 2>&1 || warn "No se pudo instalar qrencode: los clientes se mostraran sin codigo QR."
  if ip link add vpswgtest type wireguard >> "$LOG" 2>&1; then
    ip link del vpswgtest >/dev/null 2>&1
  else
    # Kernel sin WireGuard (comun en OpenVZ/LXC): wireguard-go, la version oficial en espacio de
    # usuario. wg-quick la usa sola cuando el kernel no tiene el modulo.
    [[ -c /dev/net/tun ]] || { err "El kernel no soporta WireGuard y no hay /dev/net/tun (activa TUN en el panel del proveedor)."; return 1; }
    warn "El kernel de este VPS no trae WireGuard: se usara wireguard-go (espacio de usuario)."
    if [[ -n ${FORCE:-} ]] || ! /usr/local/bin/wireguard-go --version >/dev/null 2>&1; then
      apt_i git ca-certificates || return 1
      mem_check
      run "Descargando Go $GO_VERSION" go_install || return 1
      run "Compilando wireguard-go (1-2 minutos)" build_wggo || return 1
    fi
  fi
  mkdir -p /etc/wireguard "$BASE/wireguard"; chmod 700 /etc/wireguard "$BASE/wireguard"
  if [[ ! -s $WG_CONF ]]; then
    ( umask 077; printf '[Interface]\nAddress = %s.1/24\nListenPort = %s\nPrivateKey = %s\n' \
        "$WG_NET" "$PORT_WG" "$(wg genkey)" > "$WG_CONF" )
  fi
  wg_apply
  [[ -n ${NOSTART:-} ]] || info "Crea los clientes en WIREGUARD > AGREGAR CLIENTE."
}

build_wggo() (
  t=$(mktemp -d) || exit 1
  trap 'rm -rf "$t"' EXIT
  git clone "$WGGO_REPO" "$t/wg" || git clone https://github.com/WireGuard/wireguard-go "$t/wg" || exit 1
  cd "$t/wg" && git checkout -q "$WGGO_TAG" || exit 1
  export GOPATH=$t/gopath GOCACHE=$t/gocache GOFLAGS=-mod=mod CGO_ENABLED=0 GOTOOLCHAIN=local
  /usr/local/go/bin/go build -o /usr/local/bin/wireguard-go . || exit 1
  /usr/local/bin/wireguard-go --version
)

wg_apply() {   # puerto actual en wg0.conf y en los archivos de los clientes
  local f
  sed -i -E "s/^ListenPort *=.*/ListenPort = $PORT_WG/" "$WG_CONF"
  for f in "$BASE"/wireguard/*.conf; do
    [[ -f $f ]] && sed -i -E "s/^Endpoint *=.*/Endpoint = $(get_host):$PORT_WG/" "$f"
  done
  echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/99-vpspanel-forward.conf
  sysctl -qw net.ipv4.ip_forward=1
  svc_restart wg-quick@wg0
  fw_sync
  VERIFY_WAIT=10 verify wireguard WireGuard
}

wg_clients() { awk '/^### Client /{print $3}' "$WG_CONF" 2>/dev/null; }

wg_table() {   # clientes: nombre y direccion
  local n
  while read -r n; do
    printf ' %s%-16s%s %s\n' "$WHT" "$n" "$RST" \
      "$(awk -v n="$n" '/^### Client /{c = ($3 == n)} c && /^AllowedIPs/{print $3; exit}' "$WG_CONF")"
  done < <(wg_clients)
}

wg_add() {
  local n ip i used spub cpriv psk f
  [[ -f $WG_CONF ]] || { err "WireGuard no esta instalado."; return 1; }
  if wg_clients | grep -q .; then                 # los clientes que ya existen
    wg_table
    line_dash
  fi
  rd0 "NOMBRE DEL CLIENTE: " n || return 3
  [[ $n =~ ^[A-Za-z0-9_-]{1,15}$ ]] || { err "Nombre invalido (1-15 caracteres: letras, numeros, _ -)"; return 1; }
  wg_clients | grep -qx "$n" && { err "El cliente ya existe"; return 1; }
  used=$(grep -oE "AllowedIPs *= *${WG_NET//./\\.}\.[0-9]+" "$WG_CONF" | awk -F. '{print $NF}')
  ip=''
  for (( i = 2; i <= 254; i++ )); do grep -qx "$i" <<< "$used" || { ip=$i; break; }; done
  [[ -n $ip ]] || { err "No quedan direcciones libres"; return 1; }
  spub=$(sed -n 's/^PrivateKey *= *//p' "$WG_CONF" | head -1 | wg pubkey) || { err "No se pudo leer la llave del servidor en $WG_CONF"; return 1; }
  cpriv=$(wg genkey); psk=$(wg genpsk)
  printf '\n### Client %s\n[Peer]\nPublicKey = %s\nPresharedKey = %s\nAllowedIPs = %s.%s/32\n' \
    "$n" "$(wg pubkey <<< "$cpriv")" "$psk" "$WG_NET" "$ip" >> "$WG_CONF"
  f=$BASE/wireguard/$n.conf
  ( umask 077; cat > "$f" <<EOF
[Interface]
PrivateKey = $cpriv
Address = $WG_NET.$ip/32
DNS = 1.1.1.1, 8.8.8.8

[Peer]
PublicKey = $spub
PresharedKey = $psk
Endpoint = $(get_host):$(wg_port)
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF
  )
  wg syncconf wg0 <(wg-quick strip wg0) >> "$LOG" 2>&1 || systemctl restart wg-quick@wg0
  ok "Cliente $n creado ($WG_NET.$ip)"
  wg_print "$n"
}

wg_print() {   # nombre -> configuracion del cliente y codigo QR
  local f=$BASE/wireguard/$1.conf
  [[ -s $f ]] || { err "No esta guardada la configuracion de $1"; return 1; }
  line_dash
  cat "$f"
  line_dash
  command -v qrencode >/dev/null 2>&1 && qrencode -t ansiutf8 < "$f"
  info "Archivo: $f"
}

wg_del() {
  local n t
  [[ -f $WG_CONF ]] || { err "WireGuard no esta instalado."; return 1; }
  wg_clients | grep -q . || { warn "No hay clientes"; return 1; }
  printf ' %s%s%s\n' "$LYE" "$(wg_clients | paste -sd' ' -)" "$RST"
  rd0 "CLIENTE A ELIMINAR: " n || return 3
  [[ -n $n ]] && wg_clients | grep -qx "$n" || { err "Cliente no encontrado"; return 1; }
  t=$(mktemp)
  awk -v n="$n" '/^### Client /{skip = ($3 == n)} !skip' "$WG_CONF" > "$t" && cat "$t" > "$WG_CONF"
  rm -f "$t" "$BASE/wireguard/$n.conf"
  wg syncconf wg0 <(wg-quick strip wg0) >> "$LOG" 2>&1 || systemctl restart wg-quick@wg0
  ok "Cliente $n eliminado"
}

wg_list() {
  local sel
  [[ -f $WG_CONF ]] || { err "WireGuard no esta instalado."; return 1; }
  wg_clients | grep -q . || { warn "No hay clientes"; return 0; }
  wg_table
  rd "VER LA CONFIGURACION DE (ENTER = ninguno, 0 = volver): " sel
  [[ $sel == 0 ]] && return 3
  [[ -n $sel ]] && wg_print "$sel"
  return 0
}

# ------------------------------ Psiphon -------------------------------
psi_download() (
  t=$(mktemp) || exit 1
  trap 'rm -f "$t"' EXIT
  curl -fsSL --retry 3 --connect-timeout 15 --max-time 600 -o "$t" "$PSIPHON_URL" || exit 1
  got=$(sha256sum "$t" | awk '{print $1}')
  echo "SHA256 esperado: $PSIPHON_SHA256"
  echo "SHA256 obtenido: $got"
  [ "$got" = "$PSIPHON_SHA256" ] || { echo "La verificacion SHA256 de psiphond fallo"; exit 1; }
  install -m755 "$t" /usr/local/bin/psiphond
)

psi_generate() (   # configuracion y server entry nuevos para la IP y los puertos actuales
  mkdir -p "$PSI_DIR" && cd "$PSI_DIR" || exit 1
  rm -f psiphond.config psiphond-traffic-rules.config psiphond-osl.config psiphond-tactics.config server-entry.dat
  /usr/local/bin/psiphond -ipaddress "$IP" -web 0 \
    -protocol "OSSH:$PORT_PSIPHON" -protocol "UNFRONTED-MEEK-OSSH:$(( PORT_PSIPHON + 1 ))" generate || exit 1
  # escucha en todas las interfaces: en VPS con NAT (Oracle, AWS, GCP) la IP publica no esta en la interfaz
  jq --arg u "127.0.0.1:$PORT_BADVPN" '.ServerIPAddress = "0.0.0.0" | .UDPInterceptUdpgwServerAddress = $u' \
    psiphond.config > psiphond.config.tmp && mv psiphond.config.tmp psiphond.config || exit 1
  chmod 600 psiphond.config
  echo "$IP $PORT_PSIPHON" > generated.for
)

inst_psiphon() {
  log_use psiphon "Instalar Psiphon"
  ensure_base || return 1
  case $(uname -m) in x86_64|amd64) ;; *) err "Psiphon solo tiene binario para x86_64 (este servidor es $(uname -m))"; return 1 ;; esac
  need_port psiphon "$PORT_PSIPHON" || return 1
  need_port psiphon "$(( PORT_PSIPHON + 1 ))" || return 1
  info "Instalando Psiphon..."
  if [[ -n ${FORCE:-} || ! -x /usr/local/bin/psiphond ]]; then
    run "Descargando psiphond (40 MB)" psi_download || return 1
  fi
  psi_apply
}

psi_apply() {   # regenera la configuracion si cambiaron la IP o el puerto (nuevo server entry)
  if [[ ! -s $PSI_DIR/psiphond.config || $(cat "$PSI_DIR/generated.for" 2>/dev/null) != "$IP $PORT_PSIPHON" ]]; then
    run "Generando la configuracion de Psiphon" psi_generate || return 1
    warn "Server entry nuevo: vuelve a copiarlo en las apps (PSIPHON > VER SERVER ENTRY)."
  fi
  mkunit vps-psiphon "Psiphon (psiphond)" "/usr/local/bin/psiphond -config $PSI_DIR/psiphond.config run" \
    "WorkingDirectory=$PSI_DIR
$(go_env 30)"
  fw_sync
  VERIFY_WAIT=30 verify psiphon Psiphon
}

psi_show() {
  [[ -s $PSI_DIR/server-entry.dat ]] || { err "Psiphon no esta instalado."; return 1; }
  info "Server entry (copialo completo en la app):"
  line_dash
  cat "$PSI_DIR/server-entry.dat"; echo
  line_dash
  info "Tambien esta en: $PSI_DIR/server-entry.dat"
}

# ------------------------------ HCR Tunnel ----------------------------
# El servidor oficial de HTTP Custom (ver HCR_BIN_SHA256), sin modificar. El movil hace muchas peticiones cortas, cada una en
# su conexion TCP o TLS, y el servidor las une en una conexion SSH normal: se entra con las cuentas SSH del panel.
hcr_arch() { [[ $(uname -m) =~ ^(x86_64|amd64)$ ]]; }

hcr_val() {   # modo|trama|espera valor  ->  lo deja en su variable si sirve; si no, el motivo en MSG
  local v=${2,,}; v=${v//[[:space:]]/}
  case $1 in
    modo)   [[ $v =~ ^(auto|tls|plain)$ ]] || { MSG="Modo invalido: escribe auto, tls o plain."; return 1; }
            HCR_MODO=$v ;;
    trama)  [[ $v =~ ^[0-9]{1,6}$ ]] && (( 10#$v >= 1024 && 10#$v <= 262140 )) || { MSG="Valor invalido (1024-262140)."; return 1; }
            HCR_TRAMA=$(( 10#$v )) ;;
    espera) v=${v%s}
            [[ $v =~ ^[0-9]{1,2}$ ]] && (( 10#$v >= 1 && 10#$v <= 30 )) || { MSG="Tiempo invalido (1s-30s)."; return 1; }
            HCR_ESPERA=$(( 10#$v ))s ;;
  esac
  return 0
}

hcr_load() {   # ajustes guardados; los de fabrica son los del instalador oficial
  local k x
  HCR_MODO=auto HCR_TRAMA=16384 HCR_ESPERA=8s
  [[ -f $HCR_CONF ]] || return 0
  while IFS='=' read -r k x || [[ -n $k ]]; do
    case $k in MODO|TRAMA|ESPERA) hcr_val "${k,,}" "$x" ;; esac
  done < "$HCR_CONF"
  return 0
}
hcr_save() { printf 'MODO=%s\nTRAMA=%s\nESPERA=%s\n' "$HCR_MODO" "$HCR_TRAMA" "$HCR_ESPERA" > "$HCR_CONF"; }
hcr_aviso() { (( HCR_TRAMA <= 16384 )) || warn "Con mas de 16384 todos los moviles necesitan la ultima version de HTTP Custom."; }

hcr_ask() {   # preguntas de la instalacion: ENTER deja el valor que se muestra; 0 = volver (3)
  local n='' np=''
  sub_header "INSTALAR HCR TUNNEL"
  menu_end1
  while :; do
    rd_def0 "PUERTO PARA HCR [$PORT_HCR]:" n "$PORT_HCR" || return 3
    if ! port_check hcr "$n"; then warn "$MSG"; continue; fi
    port_busy "$PCHK" && ! is_on hcr || break
    warn "El puerto $PCHK ya esta en uso por $(port_owner "$PCHK")."
  done
  np=$PCHK
  while :; do
    rd_def0 "MODO DE TRANSPORTE (auto, tls, plain) [$HCR_MODO]:" n "$HCR_MODO" || return 3
    hcr_val modo "$n" && break; warn "$MSG"
  done
  while :; do
    rd_def0 "MAX DOWNLOAD FRAME (EN BYTES) [$HCR_TRAMA]:" n "$HCR_TRAMA" || return 3
    hcr_val trama "$n" && break; warn "$MSG"
  done
  hcr_aviso
  while :; do
    rd_def0 "DOWNLOAD POLL TIMEOUT [$HCR_ESPERA]:" n "$HCR_ESPERA" || return 3
    hcr_val espera "$n" && break; warn "$MSG"
  done
  port_set hcr "$np"
  hcr_save
}

hcr_baja() {   # archivo  ->  el hcr-server oficial, suelto o dentro del .tar.gz: vale la primera copia cuyo SHA256 coincide
  local u d f
  local -a l=("${HCR_BIN_URLS[@]}")
  [[ -n $HCR_URL ]] && l=("$HCR_URL")
  d=$(mktemp -d) || return 1
  for u in "${l[@]}"; do
    echo "$u"
    curl -fsSL --retry 2 --retry-delay 2 --connect-timeout 15 --max-time 180 -o "$d/a" "$u" || continue
    f=$d/a
    if [[ $(head -c2 "$f" | od -An -tx1 | tr -d ' \n') == 1f8b ]]; then      # del paquete solo se saca el programa
      tar -xzOf "$f" --no-anchored hcr-server > "$d/b" && f=$d/b || continue
    fi
    if [[ $(head -c4 "$f" | od -An -tx1 | tr -d ' \n') != 7f454c46 ]]; then echo "no es un programa de Linux"; continue; fi
    if [[ -n $HCR_URL || $(sha256sum < "$f") == "$HCR_BIN_SHA256 "* ]]; then mv -f "$f" "$1"; rm -rf "$d"; return 0; fi
    echo "no es el archivo oficial: SHA256 $(sha256sum < "$f")"
  done
  rm -rf "$d"
  return 1
}

inst_hcr() {
  log_use hcr "Instalar HCR Tunnel"
  ensure_base || return 1
  local tmp
  hcr_arch || { err "HCR solo tiene programa oficial para x86_64 (este servidor es $(uname -m))"; return 1; }
  hcr_load
  if [[ -z ${FORCE:-}${INSTALL_AUTO:-}${HCR_AUTO:-} && -t 0 ]]; then hcr_ask || return 3; echo; fi
  need_port hcr "$PORT_HCR" || return 1
  if [[ -n ${FORCE:-}$HCR_URL || ! -x $HCR_BIN || $(sha256sum < "$HCR_BIN") != "$HCR_BIN_SHA256 "* ]]; then
    tmp=$(mktemp) || return 1
    if ! run "Descargando hcr-server" hcr_baja "$tmp"; then
      err "No se pudo descargar HCR. Revisa la conexion del VPS."
      rm -f "$tmp"; return 1
    fi
    if [[ -z $HCR_URL ]]; then ok "Programa oficial verificado (SHA256)"
    else warn "Se usa una URL personalizada: el programa no se pudo verificar"; fi
    install -m 755 "$tmp" "$HCR_BIN.new" && mv -f "$HCR_BIN.new" "$HCR_BIN" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
  fi
  [[ -f $HCR_CONF ]] || hcr_save
  install_motor
  conf_hcr || return 1
  [[ -n ${NOSTART:-} ]] || hcr_show
}

hcr_cert() {   # certificado para el TLS de HCR: el del dominio (GEN DOMI/CERT-SSL) o, sin dominio, uno propio
  local o=$CERT f t
  [[ $HCR_MODO == plain ]] && return 0
  install -d -m 750 -o root -g vpshcr "$HCR_DIR" || return 1
  if [[ ! -s $DOMAIN_F || ! -s $o ]]; then
    o=$HCR_DIR/propio.pem
    # clave ECDSA: cada peticion es una conexion TLS nueva, y firmarla con RSA cuesta 28 veces mas CPU
    [[ -s $o ]] || ( umask 077; openssl req -x509 -nodes -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -days 3650 \
      -subj "/CN=${IP:-localhost}" -keyout "$o.k" -out "$o.c" 2>> "$LOG" && cat "$o.c" "$o.k" > "$o"; rm -f "$o.c" "$o.k" )
  fi
  for f in "fullchain.pem CERTIFICATE" "privkey.pem PRIVATE KEY"; do
    t=$(sed -n "/-BEGIN .*${f#* }-/,/-END .*${f#* }-/p" "$o")
    [[ -n $t ]] || { logln "hcr: $o no tiene ${f#* }"; return 1; }
    f=$HCR_DIR/${f%% *}
    [[ -f $f && $(< "$f") == "$t" ]] && continue
    install -m 640 -o root -g vpshcr /dev/null "$f.tmp" && printf '%s\n' "$t" > "$f.tmp" && mv -f "$f.tmp" "$f" || return 1
  done
  return 0
}

hcr_hook() {   # en cada renovacion de Let's Encrypt HCR toma el certificado nuevo (y deja libre el 80 si es su puerto)
  local f=/etc/letsencrypt/renewal-hooks/pre/vpspanel.sh
  [[ -f $f ]] && ! grep -q 'vps-hcr' "$f" && sed -i 's/ vps-psiphon; do$/ vps-psiphon vps-hcr; do/' "$f"
  [[ -s $DOMAIN_F && $HCR_MODO != plain ]] || { rm -f /etc/letsencrypt/renewal-hooks/deploy/vpspanel-hcr.sh; return 0; }
  mkdir -p /etc/letsencrypt/renewal-hooks/deploy
  cat > /etc/letsencrypt/renewal-hooks/deploy/vpspanel-hcr.sh <<EOF
#!/bin/sh
[ -f "$HCR_DIR/fullchain.pem" ] || exit 0
l=/etc/letsencrypt/live/\$(cat "$DOMAIN_F" 2>/dev/null)
[ -z "\$RENEWED_LINEAGE" ] || [ "\$RENEWED_LINEAGE" = "\$l" ] || exit 0
[ -s "\$l/fullchain.pem" ] && [ -s "\$l/privkey.pem" ] || exit 0
install -m 640 -o root -g vpshcr "\$l/fullchain.pem" "$HCR_DIR/fullchain.pem" || exit 0
install -m 640 -o root -g vpshcr "\$l/privkey.pem" "$HCR_DIR/privkey.pem" || exit 0
systemctl try-restart vps-hcr 2>/dev/null
exit 0
EOF
  chmod 755 /etc/letsencrypt/renewal-hooks/deploy/vpspanel-hcr.sh
}

hcr_red_list() {   # miles de conexiones cortas: que las ya cerradas no llenen las tablas del kernel
  printf '%s\n' 'net.ipv4.tcp_max_tw_buckets|32768|max' 'net.netfilter.nf_conntrack_tcp_timeout_time_wait|10|min'
}

hcr_red() {   # con la optimizacion de red activada: esos ajustes y la ventana inicial (vps-netopt iw)
  local k v m cur tgt
  netopt_on || return 0
  grep -q '^ventana()' /usr/local/bin/vps-netopt 2>/dev/null || install_netopt      # el de una version anterior
  while IFS='|' read -r k v m; do
    cur=$(sysv "$k"); tgt=$(netopt_target "$cur" "$v" "$m")
    [[ -n $cur && $tgt != "$cur" ]] || continue
    grep -q "^${k//./\\.}=" "$NETOPT_ORIG" 2>/dev/null || echo "$k=$cur" >> "$NETOPT_ORIG"
    sysctl -qw "$k=$tgt" >> "$LOG" 2>&1 && [[ $(sysv "$k") == "$tgt" ]] || continue
    sed -i "/^${k//./\\.} = /d" "$NETOPT_CONF" 2>/dev/null
    echo "$k = $tgt" >> "$NETOPT_CONF"
  done < <(hcr_red_list)
  return 0
}

# Entrada interna: HCR entrega cada sesion al motor nativo, que la saca del vivero (un sshd ya cargado) en vez de arrancar un
# sshd entero: un tercio menos de RAM por usuario. Si el motor no sirve en este VPS, HCR va directamente a SSH.
hcr_ssh_unit() {   # deja en HCR_DEST el destino de HCR
  local u=vps-hcrssh f=/etc/systemd/system/vps-hcrssh.service txt MOTOR_UNIT=vps-hcrssh p=${HCR_SSH##*:}
  if ! motor_use hcr || { listening "$p" && [[ $(port_owner "$p") != vps-motor ]]; }; then
    [[ -f $f ]] && { systemctl stop $u >/dev/null 2>&1; rm -f "$f"; systemctl daemon-reload; }
    HCR_DEST=127.0.0.1:$SSH_PORT
    return 0
  fi
  HCR_DEST=$HCR_SSH
  txt="[Unit]
Description=HCR: entrada interna a SSH
PartOf=vps-hcr.service
StartLimitIntervalSec=0

[Service]
Type=simple
KillMode=process
ExecStart=$(motor_exec "$HCR_SSH" "$SSH_PORT" 101 --directo)
Restart=always
RestartSec=2
LimitNOFILE=$(unit_nofile)
TasksMax=infinity
OOMScoreAdjust=-250"
  [[ -f $f && $(< "$f") == "$txt" ]] || { printf '%s\n' "$txt" > "$f"; systemctl daemon-reload; }
  [[ -n ${NOSTART:-} ]] && return 0
  f=$RUN_DIR/stamp.$u
  [[ -z ${FORCE:-}${FORCE_RESTART:-} && -s $f ]] && svc_running $u && [[ $(< "$f") == "$(svc_stamp $u)" ]] && return 0
  systemctl restart $u >> "$LOG" 2>&1
  run_dir && svc_stamp $u > "$f" 2>/dev/null
  return 0
}

hcr_unit() {   # el servicio, con los ajustes guardados
  local r n=16384 m=4096 seg tls='' w=''
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  (( r < 1900 )) && n=8192 m=2048
  (( r < 900 )) && n=4096 m=1024
  seg='User=vpshcr
NoNewPrivileges=true
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX AF_NETLINK
'
  # si asi no arranca en este VPS (nucleo antiguo): como lo instala ePro, y con unos limites ya probados
  [[ -f $BASE/motor.off.hcr-usuario ]] && seg='' n=4096 m=1024
  [[ $HCR_MODO == plain ]] || tls=" --tls-cert $HCR_DIR/fullchain.pem --tls-key $HCR_DIR/privkey.pem"
  [[ -f /etc/systemd/system/vps-hcrssh.service ]] && w="Wants=vps-hcrssh.service
After=vps-hcrssh.service"
  mkunit vps-hcr "HCR Tunnel (hcr-server oficial de HTTP Custom)" \
    "$HCR_BIN --listen :$PORT_HCR --target $HCR_DEST --transport $HCR_MODO$tls --max-download-frame $HCR_TRAMA --download-poll-timeout $HCR_ESPERA --max-connections $n --max-sessions $m --max-sessions-per-ip $m" \
    "$seg$(go_env 35)
ExecStartPre=-+/usr/local/bin/vps-netopt iw" "$w"
}

hcr_vivo() {   # hasta 8 s: 0 si ya lleva SSH de verdad
  local i
  for i in 0.2 0.3 0.5 1 1 1 2 2; do sleep "$i"; check_proto hcr >/dev/null && return 0; done
  return 1
}

conf_hcr() {   # aplica los ajustes guardados y comprueba que de verdad lleve el SSH
  hcr_load
  [[ -n ${FORCE:-} ]] && rm -f "$BASE"/motor.off.hcr*        # REPARAR: se vuelve a probar todo
  id -u vpshcr >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin vpshcr >> "$LOG" 2>&1
  hcr_cert || { err "No se pudo preparar el certificado de HCR"; return 1; }
  hcr_hook
  hcr_red
  hcr_ssh_unit
  hcr_unit
  fw_sync
  if [[ -z ${NOSTART:-} ]] && ! hcr_vivo; then
    if motor_use hcr && probe hcrping "$PORT_HCR" "$HCR_MODO" >/dev/null; then
      logln "hcr: responde, pero no llega a SSH por la entrada interna: va directo a SSH"
      touch "$BASE/motor.off.hcr"
    elif [[ ! -f $BASE/motor.off.hcr-usuario ]]; then
      logln "hcr: no arranca con su propio usuario: se prueba como lo instala ePro"
      journalctl -u vps-hcr -n 8 --no-pager -o cat >> "$LOG" 2>&1
      touch "$BASE/motor.off.hcr-usuario"
    fi
    FORCE='' hcr_ssh_unit
    FORCE='' hcr_unit
  fi
  verify hcr "HCR Tunnel"
}

hcr_tls_sync() { proto_installed hcr || return 0; hcr_load; [[ $HCR_MODO == plain ]] || apply_proto hcr; }   # cambio el certificado

hcr_set() {   # modo|trama|espera  ->  cambia ese ajuste y lo aplica (HCR se reinicia: los conectados vuelven a entrar solos)
  local n='' t cur
  hcr_load
  case $1 in
    modo)   t="Nuevo modo de transporte: auto, tls o plain"; cur=$HCR_MODO ;;
    trama)  t="Nuevo MAX DOWNLOAD FRAME (1024-262140)"; cur=$HCR_TRAMA ;;
    espera) t="Nuevo DOWNLOAD POLL TIMEOUT (1s-30s)"; cur=$HCR_ESPERA ;;
  esac
  rd0 "$t [$cur]: " n || return 3
  [[ -z $n ]] && { info "Sin cambios"; return 0; }
  hcr_val "$1" "$n" || { err "$MSG"; return 1; }
  hcr_save
  [[ $1 == trama ]] && hcr_aviso
  apply_proto hcr
}

hcr_show() {   # como se rellena la app
  local FW=20 h; h=$(get_host)
  hcr_load
  info "En HTTP Custom, en los datos de SSH:"
  field "TRANSPORTE:" "HCR" "$GRN"
  field "HOST:PUERTO:" "$h:$PORT_HCR" "$GRN"
  field "USUARIO Y CLAVE:" "los de una cuenta SSH del panel"
  case $HCR_MODO in
    plain) field "ACTIVAR TLS:" "NO" ;;
    tls)   field "ACTIVAR TLS:" "SI" ;;
    *)     field "ACTIVAR TLS:" "SI o NO (valen los dos)" ;;
  esac
  if [[ $HCR_MODO != plain ]]; then
    if [[ -s $DOMAIN_F ]]; then field "PERMITIR INSEGURO:" "NO (certificado de dominio)"
    else field "PERMITIR INSEGURO:" "SI, cuando actives TLS"; fi
  fi
  info "Hace falta HTTP Custom 7.10.12 o mas nueva."
}

hcr_quita() {   # programa, entrada interna, certificado y usuario
  systemctl stop vps-hcrssh >/dev/null 2>&1
  rm -f /etc/systemd/system/vps-hcrssh.service "$HCR_BIN" /etc/letsencrypt/renewal-hooks/deploy/vpspanel-hcr.sh "$BASE"/motor.off.hcr*
  rm -rf "$HCR_DIR"
  [[ -x /usr/local/bin/vps-netopt ]] && /usr/local/bin/vps-netopt iw off
  userdel vpshcr >/dev/null 2>&1
  return 0
}

# ------------------------- Cuentas SSH (originales) -------------------
ssh_create() {
  local u p d l exp
  sub_header "CREAR USUARIOS"
  acct_table "$USERDB"
  menu_end VOLVER "$BTN_REDW"
  rd "NUEVO USUARIO: " u || return 3
  [[ -n $u && $u != 0 ]] || return 3
  valid_name "$u" || { err "Usuario invalido (3-31 caracteres: a-z 0-9 _ -)"; return 1; }
  if id "$u" >/dev/null 2>&1; then err "El usuario ya existe"; return 1; fi
  rd_pass0 "CONTRASENA:" p || return 3
  [[ $p != *"|"* && -n $p ]] || { err "La contrasena no puede contener '|'"; return 1; }
  rd_def0 "DIAS DE VALIDEZ [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  rd_def0 "LIMITE DE CONEXIONES [1] (999 = SIN LIMITE):" l 1 || return 3
  [[ $l =~ ^[0-9]+$ ]] || { err "Limite invalido"; return 1; }
  exp=$(date -d "+$d days" +%F)
  useradd -M -s /bin/false -e "$exp" "$u" || { err "No se pudo crear el usuario"; return 1; }
  set_pass "$u" "$p"
  px_del "$u"                                     # una cuenta normal no tiene hora exacta de vencimiento
  leg_has "$u" && leg_forget "$u"                 # ni es legendaria, aunque lo fuera otra con su nombre borrada por fuera del panel
  if ! db_add "$USERDB" "$u|$p|$exp|$l"; then
    userdel -f "$u" 2>/dev/null
    err "No se pudo guardar $u en la base del panel; no se creo."; return 1
  fi
  show_ssh_info "$u" "$p" "$exp" "$l"
}

# Atajos "1.1" (user1, user2...) y "1.2" (prueba1, prueba2...): crean al instante la siguiente
# cuenta de su secuencia. El ultimo numero usado queda en su archivo .seq, asi la secuencia sigue
# igual despues de cerrar el panel o reiniciar el VPS, y un numero no se reutiliza aunque su cuenta
# se borre o venza (vps-cleanup borra las vencidas, por eso el numero no se calcula mirando
# users.db): nadie entra con una cuenta de prueba vieja que se volvio a crear con su mismo nombre.
# Si el nombre ya existe (por ejemplo un user5 creado a mano) se salta al siguiente libre:
# nunca se duplica una cuenta. Solo se avanza el contador cuando la cuenta quedo creada.
seq_make() {   # prefijo clave limite archivo.seq fecha [hasta]  (con el candado tomado; imprime el usuario)
  local pre=$1 pass=$2 lim=$3 sf=$4 exp=$5 until=${6:-} last=0 n u
  [[ -s $sf ]] && read -r last < "$sf"
  [[ $last =~ ^[0-9]+$ ]] || last=0
  n=$(( 10#$last + 1 ))
  while :; do
    u=$pre$n
    grep -q "^${u}|" "$USERDB" || id "$u" >/dev/null 2>&1 || break
    n=$(( n + 1 ))
  done
  useradd -M -s /bin/false -e "$exp" "$u" || { err "No se pudo crear el usuario $u"; return 1; }
  if ! set_pass "$u" "$pass"; then
    userdel -f "$u" 2>/dev/null
    err "No se pudo asignar la contrasena de $u"; return 1
  fi
  # la hora exacta va antes que la cuenta: vps-cleanup nunca ve una cuenta de prueba sin ella
  if [[ -n $until ]]; then px_set "$u" "$until"; else px_del "$u"; fi ||
    { userdel -f "$u" 2>/dev/null; err "No se pudo guardar el vencimiento de $u; no se creo."; return 1; }
  if ! db_add "$USERDB" "$u|$pass|$exp|$lim"; then
    userdel -f "$u" 2>/dev/null; px_del "$u"
    err "No se pudo guardar $u en la base del panel; no se creo."; return 1
  fi
  if printf '%s\n' "$n" > "$sf.tmp"; then       # escritura atomica: el contador nunca queda a medias
    sync "$sf.tmp" 2>/dev/null
    mv -f "$sf.tmp" "$sf"
  fi
  printf '%s\n' "$u"
}

seq_user() {   # prefijo clave limite archivo.seq fecha [hasta]  ->  crea la cuenta; deja el nombre en SEQ_U
  local out rc
  SEQ_U=''
  ensure_base
  out=$( { flock -w 10 9 || { err "Otra sesion del panel esta creando un usuario. Intenta de nuevo"; exit 2; }
           seq_make "$@"; } 9>"$QUICK_LOCK" )
  rc=$?
  out=${out##*$'\n'}
  (( rc == 0 )) && [[ $out =~ ^[a-z_][a-z0-9_-]*$ ]] || return 1
  SEQ_U=$out
}

quick_user() {   # 1.1: user1, user2... (QUICK_PASS, QUICK_DAYS dias, QUICK_LIMIT conexiones)
  local exp
  exp=$(date -d "+$QUICK_DAYS days" +%F)
  seq_user "$QUICK_PREFIX" "$QUICK_PASS" "$QUICK_LIMIT" "$SEQ_F" "$exp" || return 1
  show_ssh_info "$SEQ_U" "$QUICK_PASS" "$exp" "$QUICK_LIMIT"
}

dur_txt() {   # horas -> "1 dia", "2 dias", "12 horas"
  local h=$1
  if (( h % 24 == 0 )); then (( h == 24 )) && echo "1 dia" || echo "$(( h / 24 )) dias"
  else echo "$h horas"; fi
}

# 1.2: prueba1, prueba2... (TEST_PASS, TEST_LIMIT conexiones) que vencen TEST_HOURS horas despues de
# crearlas, a la hora exacta. users.db lleva como fecha el dia siguiente a esa hora (asi ni la fecha
# ni el sistema la cortan antes) y vps-cleanup la vence a la hora exacta guardada en users.exp.
test_user() {
  local until exp
  until=$(( $(date +%s) + TEST_HOURS * 3600 ))
  exp=$(date -u -d "@$(( until + 86400 ))" +%F)
  seq_user "$TEST_PREFIX" "$TEST_PASS" "$TEST_LIMIT" "$TEST_SEQ_F" "$exp" "$until" || return 1
  show_ssh_info "$SEQ_U" "$TEST_PASS" "$exp" "$TEST_LIMIT" \
    "$(date -d "@$until" '+%d/%m/%Y %H:%M') ($(dur_txt "$TEST_HOURS"))" "USUARIO DE PRUEBA CREADO!"
}

# Dias que faltan para una fecha AAAA-MM-DD: desde ahora hasta las 00:00 UTC de esa fecha
# (cuando la cuenta vence), redondeado hacia abajo. Negativo si ya vencio.
days_left() {   # fecha ahora_en_segundos  ->  DL = dias que faltan (hacia abajo); calculo sin lanzar date
  local s r y m d e yoe
  DL=0
  [[ $1 == *[0-9]* ]] || return 0
  if [[ $1 =~ ^([0-9]{4})-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$ ]]; then
    y=${BASH_REMATCH[1]}; m=$(( 10#${BASH_REMATCH[2]} )); d=$(( 10#${BASH_REMATCH[3]} ))
    y=$(( 10#$y )); r=31
    case $m in 4|6|9|11) r=30 ;; 2) r=$(( (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28 )) ;; esac
    (( d <= r )) || return 0
    (( m <= 2 )) && y=$(( y - 1 ))                           # dias desde 1970 (calendario gregoriano)
    e=$(( y / 400 )); yoe=$(( y - e * 400 ))
    s=$(( (e * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1 - 719468) * 86400 ))
  else
    s=$(date -u -d "$1" +%s 2>/dev/null) || return 0
  fi
  r=$(( s - $2 ))
  if (( r < 0 && r % 86400 != 0 )); then DL=$(( r / 86400 - 1 )); else DL=$(( r / 86400 )); fi
}

fdate() {   # AAAA-MM-DD -> FD="May10/27" (mes en ingles, como la referencia)
  if [[ $1 =~ ^[0-9]{4}-(0[1-9]|1[0-2])-[0-9]{2}$ ]]; then
    FD="${MON[10#${BASH_REMATCH[1]} - 1]}${1:8:2}/${1:2:2}"
  else
    FD='--------'
  fi
}

# Tabla de cuentas: N, nombre, clave, fecha, dias que faltan, limite y estado (ULK = sin
# bloquear, LOK = bloqueada). Deja los nombres en ACCT[].
# El archivo puede ser users.db (SSH: con clave y limite) o v2ray.db (V2Ray).
acct_table() {   # archivo [ssh]
  local db=$1 kind=${2:-v2} n p e l d c now sta num t r
  local -A LK=() PXT=() LG=()
  [[ $db == "$USERDB" ]] && kind=ssh
  if [[ -s $LEG_DB ]]; then while IFS= read -r n; do [[ -n $n ]] && LG[$n]=1; done < "$LEG_DB"; fi
  ACCT=()
  printf -v now '%(%s)T' -1
  num=$'N\xc2\xb0'
  if [[ $kind == ssh ]]; then
    if [[ -r /etc/shadow ]]; then
      while IFS=: read -r n p _; do [[ $p == '!'* ]] && LK[$n]=1; done < /etc/shadow
    fi
    if [[ -s $PX_DB ]]; then        # cuentas de prueba: vencen a una hora exacta (columna Dia en horas)
      while IFS='|' read -r n t; do [[ -n $n && $t =~ ^[0-9]+$ ]] && PXT[$n]=$t; done < "$PX_DB"
    fi
    printf '%s  %s %-14s%-14s%-9s%-4s%-4s%s%s\n' "$LYE" "$num" Usuario Contrasena Fecha Dia Lim Sta "$RST"
  else
    printf '%s  %s %-28s%-9s%s%s\n' "$LYE" "$num" Cuenta Fecha Dia "$RST"
  fi
  line_dash
  while IFS='|' read -r n p e l || [[ -n $n ]]; do
    [[ -n $n ]] || continue
    [[ $kind == v2 ]] && e=${e%$'\r'}
    ACCT+=("$n")
    if [[ -n ${PXT[$n]:-} ]]; then   # prueba: fecha de su hora de vencimiento y horas que faltan (24h, 5h...)
      r=$(( PXT[$n] - now ))
      printf -v t '%(%F)T' "${PXT[$n]}"; fdate "$t"
      if (( r > 0 )); then d="$(( (r + 3599) / 3600 ))h"; c=$GRN; else d=0; c=$RED; fi
    else
      days_left "$e" "$now"; d=$DL; fdate "$e"
      if (( d < 0 )); then c=$RED; else c=$GRN; fi
      [[ $e == *[0-9]* ]] || d='-'               # cuenta sin vencimiento conocido (creada fuera del panel)
      [[ $e == "$NUNCA" || ( $e == - && -n ${LG[$n]:-} ) ]] && FD=NUNCA d='-' c=$GRN      # SIN LIMITE
    fi
    [[ $kind == ssh && $l == 0 ]] && l=S/L       # sin limite de conexiones
    if [[ $kind == ssh ]]; then
      if [[ -n ${LK[$n]:-} ]]; then sta="${RED}LOK"; else sta="${GRN}ULK"; fi
      printf '%s%3d)%s-%s%-14.14s%-14.14s%s%-9s%s%-4s%s%-4s%s%s\n' \
        "$GRN" "${#ACCT[@]}" "$RED" "$WHT" "$n" "$p" "$RED" "$FD" "$c" "$d" "$LYE" "${l:--}" "$sta" "$RST"
    else
      printf '%s%3d)%s-%s%-28.28s%s%-9s%s%-4s%s\n' \
        "$GRN" "${#ACCT[@]}" "$RED" "$WHT" "$n" "$RED" "$FD" "$c" "$d" "$RST"
    fi
  done < "$db"
}

# Muestra la tabla y deja la cuenta elegida en PICK (por numero o por nombre).
# Devuelve 3 si se cancela (el menu no pide ENTER en ese caso).
pick_account() {   # archivo
  PICK=
  grep -q '^[^|]' "$1" 2>/dev/null || { warn "No hay cuentas creadas"; return 1; }
  acct_table "$1"
  pick_ask
}
pick_ask() {   # pregunta cual de las cuentas de la tabla que se acaba de mostrar (ACCT)
  local sel n
  PICK=
  menu_end VOLVER "$BTN_REDW"
  rd "NUMERO O NOMBRE: " sel || return 3
  sel=${sel//[[:space:]]/}
  [[ -n $sel && $sel != 0 ]] || return 3
  if [[ $sel =~ ^[0-9]+$ ]]; then
    sel=$(( 10#$sel ))
    (( sel == 0 )) && return 3
    (( sel <= ${#ACCT[@]} )) || { err "El numero $sel no esta en la lista"; return 1; }
    PICK=${ACCT[sel-1]}
  else
    for n in "${ACCT[@]}"; do [[ $n == "$sel" ]] && { PICK=$n; break; }; done
    [[ -n $PICK ]] || { err "Cuenta no encontrada"; return 1; }
  fi
  return 0
}

# ---- Eliminar cuentas SSH: advertencia con espera obligatoria antes de borrar -----------
# Cuenta regresiva que no se puede saltar: da tiempo a leer la advertencia. Lo que se teclee
# mientras tanto se descarta, para que un ENTER suelto no llegue a confirmar nada.
warn_wait() {   # segundos
  local s=$1 w
  if [[ -t 1 ]]; then
    printf '\e[?25l'
    while (( s > 0 )); do
      w=segundos; (( s == 1 )) && w=segundo
      printf '\r\e[K %sPodras continuar en %d %s...%s' "$YEL" "$s" "$w" "$RST"
      sleep 1; s=$(( s - 1 ))
    done
    printf '\r\e[K\e[?25h'
  else
    info "Espera $s segundos para continuar..."; sleep "$s"
  fi
  if [[ -t 0 ]]; then while read -r -s -n 1 -t 0.05 _; do :; done; fi
}

# Nombres en 3 columnas (hasta $1); si son mas, resume el resto para que la pantalla no se desborde
names_grid() {   # max nombre...
  local max=$1 total n=0 u row=''
  shift; total=$#
  for u in "$@"; do
    (( n < max )) || break
    printf -v u '%s%-17.17s%s' "$WHT" "$u" "$RST"; row+=$u
    n=$(( n + 1 ))
    if (( n % 3 == 0 )); then printf ' %s\n' "$row"; row=''; fi
  done
  [[ -z $row ]] || printf ' %s\n' "$row"
  (( total <= max )) || printf ' %s... y %d mas%s\n' "$GRY" $(( total - max )) "$RST"
}

# Advertencia + espera (DEL_WAIT_SEL segundos en la opcion 2, DEL_WAIT en la 8) + confirmacion.
# Devuelve 3 si se cancela.
ssh_confirm_delete() {   # all|sel  nombres...
  local mode=$1 c n head secs=$DEL_WAIT_SEL
  shift; n=$#
  [[ $mode == all ]] && secs=$DEL_WAIT
  cls
  title "ADVERTENCIA" "$YEL"
  if [[ $mode == all ]]; then
    printf ' %sSe van a ELIMINAR TODAS las cuentas SSH (%d).%s\n\n' "$RED" "$n" "$RST"
  else
    if (( n == 1 )); then head="Se va a ELIMINAR 1 cuenta SSH:"; else head="Se van a ELIMINAR $n cuentas SSH:"; fi
    printf ' %s%s%s\n\n' "$RED" "$head" "$RST"
    names_grid 15 "$@"
    echo
  fi
  warn "Se borran del servidor y del panel."
  warn "Se cierran sus conexiones activas."
  warn "Esta accion NO se puede deshacer."
  echo
  warn_wait "$secs"
  menu_end VOLVER "$BTN_REDW"
  if [[ $mode == all ]]; then
    rd "ESCRIBE SI PARA ELIMINAR TODAS LAS CUENTAS: " c || return 3
    [[ $c == SI ]] || return 3
  else
    rd "CONFIRMAR LA ELIMINACION? (s/N): " c || return 3
    [[ $c == [sS]* ]] || return 3
  fi
}

# Borra las cuentas indicadas: cierra sus conexiones, las quita del sistema y de users.db.
# Una cuenta solo sale de users.db si de verdad dejo de existir en el sistema; si no se pudo
# borrar, queda en la lista para poder reintentarlo.
ssh_remove() {   # nombres...
  local u list ses
  local -a gone=() failed=() legs=()
  for u in "$@"; do leg_has "$u" && usermod -L "$u" >/dev/null 2>&1; done      # cientos de moviles vuelven a entrar al instante: antes se cierra
  ses=$(/usr/local/bin/vps-sessions 2>/dev/null)             # las sesiones de Dropbear corren como root: pkill no las ve
  (( $# > 20 )) && info "Eliminando $# cuentas..."
  for u in "$@"; do
    valid_name "$u" || { failed+=("$u"); continue; }
    if id "$u" >/dev/null 2>&1 && ! panel_uid "$u"; then      # root o cuenta del sistema: nunca se borra
      warn "$u es del sistema: solo se quita de la lista."
      gone+=("$u"); continue
    fi
    pkill -KILL -u "$u" 2>/dev/null
    awk -v u="$u" '$1 == u {print $2}' <<< "$ses" | xargs -r kill -9 2>/dev/null
    userdel -f "$u" 2>/dev/null
    if id "$u" >/dev/null 2>&1; then failed+=("$u"); else gone+=("$u"); fi
  done
  if (( ${#gone[@]} )); then
    list=$(IFS='|'; printf '%s' "${gone[*]}")
    db_filter "$USERDB" awk -F'|' -v list="|$list|" 'index(list, "|" $1 "|") == 0' \
      || err "No se pudo actualizar la lista del panel."
    [[ -s $PX_DB ]] && db_filter "$PX_DB" awk -F'|' -v list="|$list|" 'index(list, "|" $1 "|") == 0'
  fi
  for u in "${gone[@]}"; do                                  # legendarios: tambien su cuenta V2Ray y todos los que lo usaban
    leg_has "$u" || continue
    legs+=("$u"); leg_forget "$u"
    [[ -z $(leg_v2_id "$u") ]] || /usr/local/bin/vps-v2user borra "$u" >> "$LOG" 2>&1
  done
  (( ${#legs[@]} )) && spin "Desconectando a los que lo usaban" leg_cut "${legs[@]}"
  if (( ${#gone[@]} == 1 )); then ok "Usuario ${gone[0]} eliminado"
  elif (( ${#gone[@]} > 1 )); then ok "${#gone[@]} usuarios eliminados"; fi
  if (( ${#failed[@]} )); then err "No se pudo eliminar: ${failed[*]}"; return 1; fi
  return 0
}

# Opcion 2: una o varias cuentas, por numero o por nombre, separadas por comas (1,5,6,9).
# Si algun dato no esta en la lista no se elimina nada. Hasta 3 cuentas (DEL_NOWARN) se borran
# directo, sin advertencia; con mas de 3 sale la advertencia con espera de DEL_WAIT_SEL segundos.
ssh_delete() {
  local sel tok idx u n
  local -a toks=() del=() bad=()
  local -A seen=()
  grep -q '^[^|]' "$USERDB" 2>/dev/null || { warn "No hay cuentas creadas"; return 1; }
  acct_table "$USERDB"
  menu_end VOLVER "$BTN_REDW"
  rd "NUMEROS O NOMBRES (EJ: 1,5,6,9): " sel || return 3
  read -ra toks <<< "${sel//,/ }"
  (( ${#toks[@]} )) || return 3
  [[ ${toks[*]} == 0 ]] && return 3
  for tok in "${toks[@]}"; do
    u=
    if [[ $tok =~ ^[0-9]{1,6}$ ]]; then
      idx=$(( 10#$tok ))
      (( idx >= 1 && idx <= ${#ACCT[@]} )) && u=${ACCT[idx-1]}
    else
      for n in "${ACCT[@]}"; do [[ $n == "$tok" ]] && { u=$n; break; }; done
    fi
    if [[ -z $u ]]; then bad+=("$tok"); continue; fi
    [[ -n ${seen[$u]:-} ]] && continue
    seen[$u]=1; del+=("$u")
  done
  if (( ${#bad[@]} )); then
    err "No esta en la lista: ${bad[*]}"
    info "Usa numeros separados por comas: 1,5,6,9"
    return 1
  fi
  if (( ${#del[@]} > DEL_NOWARN )); then
    ssh_confirm_delete sel "${del[@]}" || return $?
  fi
  ssh_remove "${del[@]}"
}

# Opcion 8: todas las cuentas SSH. Pide escribir SI despues de la advertencia.
ssh_delete_all() {
  local u
  local -a all=()
  while IFS='|' read -r u _ || [[ -n $u ]]; do [[ -n $u ]] && all+=("$u"); done < "$USERDB"
  (( ${#all[@]} )) || { warn "No hay cuentas creadas"; return 1; }
  ssh_confirm_delete all "${all[@]}" || return $?
  ssh_remove "${all[@]}"
}

acct_renew() {   # usuario fecha (AAAA-MM-DD o NUNCA)  ->  cambia su vencimiento en todas partes
  local e=$2
  [[ $e == "$NUNCA" ]] && e=''
  # al renovar, una cuenta de prueba pasa a ser normal (vence por fecha, ya no a una hora exacta)
  usermod -e "$e" "$1" && db_set "$1" 3 "$2" && px_del "$1" || return 1
  if grep -qsxF -- "$1" "$LOCKED_F"; then         # vps-cleanup la bloqueo al vencer: vuelve a entrar
    usermod -U "$1" >/dev/null 2>&1
    db_filter "$LOCKED_F" awk -v u="$1" '$0 != u'
  fi
  leg_has "$1" && leg_v2_fecha "$1" "$2"
  return 0
}

ssh_renew() {
  local u d exp
  pick_account "$USERDB" || return $?
  u=$PICK
  valid_name "$u" && grep -q "^${u}|" "$USERDB" || { err "Usuario no encontrado"; return 1; }
  rd_def0 "DIAS DESDE HOY PARA $u [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  exp=$(date -d "+$d days" +%F)
  acct_renew "$u" "$exp" && ok "$u vence el $exp"
}

ssh_passwd() {
  local u p
  menu_end1 VOLVER "$BTN_REDW"
  rd0 "USUARIO: " u || return 3
  [[ -n $u ]] || return 3
  valid_name "$u" && grep -q "^${u}|" "$USERDB" || { err "Usuario no encontrado"; return 1; }
  rd_pass0 "NUEVA CONTRASENA:" p || return 3
  [[ $p != *"|"* && -n $p ]] || { err "La contrasena no puede contener '|'"; return 1; }
  set_pass "$u" "$p" && db_set "$u" 2 "$p" && ok "Nueva contrasena de $u: $p"
}

# ------------------------- Cuentas V2Ray (originales) -----------------
v2_edit() {
  local t; t=$(mktemp)
  if jq "$@" "$V2CFG" > "$t" && [[ -s $t ]]; then cat "$t" > "$V2CFG"; rm -f "$t"
  else rm -f "$t"; err "No se pudo editar $V2CFG"; return 1; fi
}

# Las cuentas de V2Ray estan en dos sitios: v2ray.db (nombre|uuid|vencimiento, lo que muestra el panel) y config.json (lo
# que V2Ray acepta de verdad). El panel solo miraba v2ray.db: las cuentas creadas por otra via (una web, un bot, otro script,
# una edicion a mano) funcionaban sin aparecer en la lista. v2_sync se ejecuta antes de mostrar, crear, renovar o eliminar, y
# vps-cleanup lo hace cada minuto:
#   - esta en V2Ray y no en el panel  ->  entra en la lista (sin fecha, porque no se conoce: no vence hasta que la renueves)
#   - vencida                         ->  V2Ray deja de aceptarla, aunque la eliminacion automatica este apagada
# Nunca da de alta por su cuenta algo que se quito de V2Ray. No hace nada (ni lanza un solo programa) si ninguno de los dos
# archivos cambio desde la ultima vez.
v2_sync() {
  local m=$RUN_DIR/v2.sync
  [[ -f $V2CFG && -x /usr/local/bin/vps-v2user ]] || return 0
  [[ -f $m && ! $V2CFG -nt $m && ! $V2DB -nt $m ]] && return 0
  /usr/local/bin/vps-v2user iguala >> "$LOG" 2>&1
}

v2_links() {   # lineas "nombre|uuid" por la entrada  ->  un enlace por linea (un solo jq para todas)
  local h tls='' sni=''
  h=$(get_host)
  v2_tls_active && { tls=tls; sni=$h; }            # con TLS: host y SNI = el dominio del certificado
  jq -rR --arg add "$h" --arg port "$PORT_V2RAY" --arg path "$V2PATH" --arg tls "$tls" --arg sni "$sni" \
    'split("|") as $c | {v:"2",ps:$c[0],add:$add,port:$port,id:$c[1],aid:"0",net:"ws",type:"none",host:$sni,path:$path,tls:$tls}
     + (if $tls == "tls" then {sni:$sni} else {} end) | "vmess://" + (tojson | @base64)'
}
v2_link() { v2_links <<< "$1|$2"; }   # nombre uuid

v2_need() { [[ -f $V2CFG ]] || { err "V2Ray no esta instalado (Protocolos > V2RAY)."; return 1; }; }

# ---- TLS en V2Ray (certificado Let's Encrypt del dominio guardado en GEN DOMI/CERT-SSL) ----
v2_tls_certs() {   # copia el certificado del dominio a $V2TLS_DIR: V2Ray corre como "nobody" y no lee /etc/letsencrypt
  local d g l
  d=$(cat "$DOMAIN_F" 2>/dev/null)
  l=/etc/letsencrypt/live/$d
  [[ -n $d && -s $l/fullchain.pem && -s $l/privkey.pem ]] || return 1
  g=$(id -gn nobody 2>/dev/null); g=${g:-nogroup}
  install -d -m 755 "$V2TLS_DIR" &&
  install -m 644 -o root -g "$g" "$l/fullchain.pem" "$V2TLS_DIR/fullchain.pem" &&
  install -m 640 -o root -g "$g" "$l/privkey.pem" "$V2TLS_DIR/privkey.pem"
}

v2_tls_hook() {   # en cada renovacion de Let's Encrypt V2Ray toma el certificado nuevo
  mkdir -p /etc/letsencrypt/renewal-hooks/deploy
  cat > /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh <<EOF
#!/bin/sh
[ -f "$V2TLS_ON" ] || exit 0
d=\$(cat "$DOMAIN_F" 2>/dev/null)
[ -n "\$d" ] || exit 0
[ -z "\$RENEWED_LINEAGE" ] || [ "\$RENEWED_LINEAGE" = "/etc/letsencrypt/live/\$d" ] || exit 0
[ -s "/etc/letsencrypt/live/\$d/fullchain.pem" ] && [ -s "/etc/letsencrypt/live/\$d/privkey.pem" ] || exit 0
g=\$(id -gn nobody 2>/dev/null); g=\${g:-nogroup}
install -m 644 -o root -g "\$g" "/etc/letsencrypt/live/\$d/fullchain.pem" "$V2TLS_DIR/fullchain.pem" || exit 0
install -m 640 -o root -g "\$g" "/etc/letsencrypt/live/\$d/privkey.pem" "$V2TLS_DIR/privkey.pem" || exit 0
systemctl restart v2ray 2>/dev/null
exit 0
EOF
  chmod 755 /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
}

v2_tls_apply() {   # reescribe la config segun el estado de TLS y reinicia V2Ray solo si cambio algo
  v2_sync
  v2_write_config
  v2_test || return 1
  svc_restart v2ray
  fw_sync
  v2_verify
}

v2_tls_enable() {
  v2_tls_certs || { err "No hay certificado de dominio. Usa antes PREPARACION DEL SISTEMA > GEN DOMI/CERT-SSL (opcion 21)."; return 1; }
  install_tools || return 1            # vps-probe con la prueba TLS de V2Ray
  v2_tls_hook
  : > "$V2TLS_ON"
  if ! v2_tls_apply; then
    warn "V2Ray no arranco con TLS: se vuelve a la configuracion sin TLS."
    rm -f "$V2TLS_ON" /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
    v2_tls_apply >/dev/null 2>&1
    return 1
  fi
}

v2_tls_disable() {
  rm -f "$V2TLS_ON" /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
  rm -rf "$V2TLS_DIR"
  v2_tls_apply
}

v2_tls_sync() {   # cambio de dominio o de certificado (GEN DOMI/CERT-SSL): V2Ray toma el nuevo o vuelve a quedar sin TLS
  v2_tls_on && [[ -f $V2CFG ]] || return 0
  if ! v2_tls_certs; then
    warn "V2Ray: ya no hay certificado de dominio, vuelve a funcionar sin TLS (los enlaces cambian)."
    rm -f "$V2TLS_ON" /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
    rm -rf "$V2TLS_DIR"
  fi
  v2_tls_apply
}

v2_tls_menu() {
  v2_need || return 1
  local c d
  d=$(cat "$DOMAIN_F" 2>/dev/null)
  if v2_tls_on; then
    field "TLS:" "ACTIVADO" "$GRN"
    field "DOMINIO:" "${d:-ninguno}"
    field "PUERTO:" "$PORT_V2RAY"
    line_eq
    info "Si lo desactivas, V2Ray queda sin TLS y los enlaces cambian."
    menu_end
    rd0 "ENTER PARA DESACTIVAR: " c || return 3
    v2_tls_disable || return 1
    ok "TLS desactivado en V2Ray. Usa los enlaces nuevos:"
  else
    field "TLS:" "DESACTIVADO" "$RED"
    field "DOMINIO:" "${d:-ninguno}"
    field "PUERTO:" "$PORT_V2RAY"
    line_eq
    if [[ -z $d ]]; then
      warn "Primero guarda tu dominio con su certificado: PREPARACION DEL SISTEMA > GEN DOMI/CERT-SSL (opcion 21)."
      return 1
    fi
    info "Se usa el certificado de $d (Let's Encrypt, valido: en la app deja Insecure apagado)."
    info "En la app: TLS activado, y host y SNI = $d"
    menu_end
    rd0 "ENTER PARA ACTIVAR: " c || return 3
    v2_tls_enable || return 1
    ok "TLS activado en V2Ray. Importa los enlaces nuevos:"
  fi
  echo
  v2_list
}


v2_delete() {
  v2_need || return 1
  local n c
  v2_sync
  pick_account "$V2DB" || return $?
  n=$PICK
  grep -qF "$n|" "$V2DB" || { err "Cuenta no encontrada"; return 1; }
  rd "ELIMINAR LA CUENTA $n? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  # base, configuracion y V2Ray en marcha en un solo paso (con el candado de las cuentas): ninguna queda a medias
  /usr/local/bin/vps-v2user borra "$n" >> "$LOG" 2>&1 || { err "No se pudo actualizar v2ray.db"; return 1; }
  ok "Cuenta $n eliminada"
  if leg_has "$n"; then                            # la usan cientos de personas: tambien se corta a los que ya estan dentro
    systemctl try-restart v2ray >> "$LOG" 2>&1
    info "El usuario legendario $n sigue en los demas protocolos."
  fi
}

v2_renew() {
  local n d exp
  v2_sync
  pick_account "$V2DB" || return $?
  n=$PICK
  grep -qF "$n|" "$V2DB" || { err "Cuenta no encontrada"; return 1; }
  rd_def0 "DIAS DESDE HOY PARA $n [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  exp=$(date -d "+$d days" +%F)
  /usr/local/bin/vps-v2user renueva "$n" "$exp" >> "$LOG" 2>&1 || { err "No se pudo actualizar v2ray.db"; return 1; }
  leg_has "$n" && acct_renew "$n" "$exp"           # un usuario legendario vence el mismo dia en todas partes
  ok "$n vence el $exp"
}

# ------------------------- Protocolos / Herramientas ------------------
proto_label() {   # clave -> nombre que se muestra
  local i
  for i in "${!PROTO_KEYS[@]}"; do [[ ${PROTO_KEYS[i]} == "$1" ]] && { echo "${PROTO_NAMES[i]}"; return; }; done
  echo "${1^^}"
}

proto_action() {   # no instalado: lo instala; instalado: lo inicia o lo detiene
  local k=$1 u nm
  nm=$(proto_label "$k")
  if ! proto_installed "$k"; then
    "${INST[$k]}"
    return
  fi
  u=$(svc_unit "$k")
  if is_on "$k"; then
    systemctl disable --now "$u" >/dev/null 2>&1
    svc_cut "$u"
    ok "${k^^} detenido"
  else
    log_use "$k" "Iniciar $nm"
    systemctl reset-failed "$u" >/dev/null 2>&1
    systemctl enable --now "$u" >> "$LOG" 2>&1
    fw_sync
    verify "$k" "$nm"
  fi
}

proto_repair() {   # clave -> reinstala y reconfigura (conserva cuentas, llaves y clientes)
  local k=$1 nm
  nm=$(proto_label "$k")
  info "Reinstalando $nm desde cero (se conservan cuentas, llaves y clientes)..."
  FORCE=1 "${INST[$k]}"
}

proto_uninstall() {   # clave -> quita el servicio, el programa y su puerto del firewall
  local k=$1 nm c u
  nm=$(proto_label "$k")
  rd "DESINSTALAR $nm? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  log_use "$k" "Desinstalar $nm"
  u=$(svc_unit "$k")
  systemctl disable --now "$u" >> "$LOG" 2>&1
  svc_cut "$u"
  [[ $k == ovpnudp ]] && veil_installed && veil_remove      # el disfraz VEIL no sirve sin OpenVPN UDP
  case $k in
    ssl)       systemctl stop vps-sslws >/dev/null 2>&1
               rm -f /etc/systemd/system/vps-sslws.service "$BASE/stunnel.conf" ;;
    badvpn)    rm -f /usr/local/bin/badvpn-udpgw ;;
    squid)     run "Quitando squid" apt-get purge -y squid
               rm -f /etc/systemd/system/squid.service.d/vpspanel.conf ;;
    v2ray)     rm -f /usr/local/bin/v2ray "$V2CFG" /etc/systemd/system/v2ray.service       # las cuentas quedan en v2ray.db
               rm -f "${V2BIN7:?}" "${BASE:?}/motor.off.v2ray" "${V2VLESS:?}"
               rm -rf "$V2TLS_DIR"; rm -f "$V2TLS_ON" /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
               rm -rf /usr/local/share/v2ray /etc/systemd/system/v2ray.service.d ;;
    udp)       /usr/local/bin/vps-fw udpclean "$PORT_UDP"; rm -rf /etc/udp-custom
               rm -f "$UDP_ACEL" "$UDP_ACEL_SRC" "$BASE/motor.off.udp" ;;
    slowdns)   rm -f /usr/local/bin/dnstt-server ;;                                        # las llaves quedan en $BASE/slowdns
    openvpn)   rm -f "$OVPN_DIR/server.conf"                                               # la CA queda: el .ovpn sigue valido
               [[ -f $OVPN_DIR/server-udp.conf ]] || rm -f /etc/pam.d/openvpn-vpspanel ;;  # la regla de PAM la sigue usando OpenVPN UDP
    ovpnudp)   rm -f "$OVPN_DIR/server-udp.conf"                                           # la CA queda: el .ovpn sigue valido
               [[ -f $OVPN_DIR/server.conf ]] || rm -f /etc/pam.d/openvpn-vpspanel ;;      # la regla de PAM la sigue usando OpenVPN TCP
    wireguard) mkdir -p "$BASE/wireguard"; mv -f "$WG_CONF" "$BASE/wireguard/wg0.conf.bak" 2>/dev/null ;;
    psiphon)   rm -f /usr/local/bin/psiphond ;;                                            # las llaves quedan en $PSI_DIR
    hcr)       hcr_quita ;;                                                                # los ajustes quedan en $HCR_CONF
  esac
  [[ $u == vps-* || $u == udp-custom ]] && rm -f "/etc/systemd/system/$u.service"
  systemctl daemon-reload
  case $k in
    dropbear)          apply_proto wsepro ;;          # WS-ePro vuelve a apuntar a SSH
    openvpn|ovpnudp|wireguard) apply_proto udp ;;
  esac
  [[ $k == udp ]] && veil_fallback_sync              # el rele VEIL ya no tiene a quien pasarle lo que no es veil
  fw_sync
  ok "$nm desinstalado"
}

proto_diag() {   # clave -> estado, puerto, firewall, prueba real y registros
  local k=$1 nm u st p pr why l
  nm=$(proto_label "$k")
  log_use diagnostico "Diagnostico $nm"
  u=$(svc_unit "$k")
  p=$(svc_port "$k"); pr=tcp
  case $k in udp|slowdns|wireguard|ovpnudp) pr=udp ;; openvpn) pr=$(ovpn_proto) ;; esac
  st=$(systemctl show -p ActiveState,SubState --value "$u" 2>/dev/null | paste -sd/ -)
  field "SERVICIO:" "$u ($st)" "$( [[ $st == active/* ]] && echo "$GRN" || echo "$RED")"
  if listening "$p" "$pr"; then field "PUERTO:" "$p/$pr escuchando ($(port_owner "$p" "$pr"))" "$GRN"
  else field "PUERTO:" "$p/$pr sin escuchar" "$RED"; fi
  if [[ $k == badvpn ]]; then field "FIREWALL:" "no hace falta (solo 127.0.0.1)" "$GRN"
  elif fw_rule "$p" "$pr"; then field "FIREWALL:" "abierto en iptables (regla del panel)" "$GRN"
  else field "FIREWALL:" "sin regla del panel (REPARAR la crea)" "$YEL"; fi
  if why=$(check_proto "$k"); then field "PRUEBA:" "OK: $why" "$GRN"
  else field "PRUEBA:" "FALLA: $why" "$RED"; fi
  if [[ $pr == tcp && $k != badvpn && -n $IP ]]; then
    if timeout 4 bash -c "exec 3<>/dev/tcp/$IP/$p" 2>/dev/null; then
      field "IP PUBLICA:" "$IP:$p responde" "$GRN"
    else
      field "IP PUBLICA:" "$IP:$p sin respuesta" "$YEL"
      echo " Si la prueba local pasa pero la IP publica no responde, abre el puerto en el"
      echo " firewall del proveedor (Security List / Security Group / Firewall de la nube)."
    fi
  fi
  [[ $k == ovpnudp ]] && veil_diag
  svc_report "$k"
  if grep -qF " $u " "$LOG_DIR/watchdog.log" 2>/dev/null; then
    printf ' %sREPARACION AUTOMATICA (%s):%s\n' "$BLU" "$LOG_DIR/watchdog.log" "$RST"
    grep -F " $u " "$LOG_DIR/watchdog.log" | tail -n 5 | gray_lines 5
  fi
  l=$LOG_DIR/$k.log
  if [[ -s $l ]]; then
    printf ' %sULTIMAS LINEAS DEL REGISTRO DE INSTALACION:%s\n' "$BLU" "$RST"
    grep -v '^$' "$l" | tail -n 12 | gray_lines 12
  fi
}

# El banner SSH viene DESACTIVADO: solo existe si el archivo $BANNER tiene contenido.
banner_on()   { [[ -s $BANNER ]]; }
banner_path() { if banner_on; then printf '%s' "$BANNER"; else printf 'none'; fi; }
banner_opt()  { banner_on && printf -- '-b %s' "$BANNER"; return 0; }

banner_apply() {   # aplica el estado actual a OpenSSH y a Dropbear
  local k
  cfg_ssh
  apply_proto dropbear
  motor_ok && for k in ws socks wsepro ssl hcr; do apply_proto "$k" >/dev/null 2>&1; done
  return 0
}

banner_migrate() {   # versiones anteriores creaban un banner con el nombre del VPS
  [[ -s $BANNER && ! -f $BASE/.banner-off ]] || { [[ -f $BASE/.banner-off ]] || touch "$BASE/.banner-off"; return 0; }
  local b; b=$(<"$BANNER"); b=${b%$'\n'}
  if [[ $b == "VPS PANEL" || $b == "$(vps_name)" ]]; then
    rm -f "$BANNER"
    [[ -f $BASE/.prep ]] && banner_apply >/dev/null 2>&1
  fi
  touch "$BASE/.banner-off"
}

cfg_banner() {
  ensure_base
  local o l txt
  if banner_on; then
    info "Banner ${GRN}ACTIVADO${RST}. Contenido actual:"; sed 's/^/        /' "$BANNER"
  else
    info "Banner ${RED}DESACTIVADO${RST}"
  fi
  echo
  item 1 "ESCRIBIR O CAMBIAR EL BANNER (LO ACTIVA)"
  item 2 "DESACTIVAR EL BANNER"
  menu_end
  ask o || return 3
  case $o in
    1) echo " Escribe el banner (HTML permitido). Linea vacia para terminar (0 = volver):"
       txt=""
       while IFS= read -r l; do
         [[ -z $l ]] && break
         [[ -z $txt && $l == 0 ]] && return 3
         txt+="$l"$'\n'
       done
       [[ -n $txt ]] || { err "Banner vacio"; return 1; }
       printf '%s' "$txt" > "$BANNER"
       banner_apply
       ok "Banner activado" ;;
    2) rm -f "$BANNER"
       banner_apply
       ok "Banner desactivado" ;;
    *) return 3 ;;
  esac
}

# ------------------------------ Optimizacion de red -------------------
# Cuellos de botella reales de un VPS de tuneles, sobre todo con UDP Custom (QUIC, basado en
# Hysteria v1) y con UDP por SSH (BadVPN-UDPGW):
#  1. Buffer UDP del kernel: 208 KB como maximo. UDP Custom pide varios MB; sin ellos, a alta
#     velocidad el kernel descarta paquetes (RcvbufErrors) y QUIC lo toma como perdida y frena.
#     Hysteria recomienda 16 MB.
#  2. Cola de entrada de la red (netdev_max_backlog = 1000): se desborda con rafagas UDP.
#  3. Conntrack: UDP Custom redirige (DNAT) todos los puertos UDP y cada conexion de los usuarios
#     ocupa una entrada. Con la tabla llena el kernel descarta conexiones nuevas, y las TCP de
#     clientes moviles que desaparecen quedan 5 dias ocupando lugar.
#  4. Con varios nucleos y tarjeta de una sola cola (lo normal en KVM), un solo nucleo procesa
#     todos los paquetes: RPS los reparte entre todos.
#  5. BadVPN: las conexiones UDP no expiran; solo se liberan al llegar al tope por usuario (20),
#     y Chrome y YouTube (QUIC) abren mas: se les cortan flujos activos. Cada conexion reserva
#     buffers del tamano del datagrama maximo (65520): medido, hasta ~222 KB por conexion. Con
#     datagramas de hasta 16384 bytes (sobra para TUN de 1500 o 9000) el peor caso baja a ~78 KB,
#     asi el tope sube a 64 (40 con menos de 1 GB) con casi la misma memoria maxima que antes, y
#     un tope de memoria impide que BadVPN deje sin RAM al VPS.
#  6. Dropbear: ventana de 64 KB por conexion; la subida queda en ventana / latencia (~5 Mbps por
#     conexion con 100 ms). Se sube segun la RAM (cada conexion activa reserva su ventana).
#  7. TCP (modos SSH y conexiones del VPS a internet, tambien las de UDP Custom): BBR, buffers de
#     16 MB, sin arranque lento tras una pausa, MTU probing (redes moviles que bloquean ICMP),
#     menos datos esperando en el socket (menos latencia) y keepalive de 5 minutos (mantiene las
#     conexiones a traves del NAT de las operadoras y libera las muertas).
#  8. Archivos abiertos: 65535 por servicio; con muchos usuarios UDP Custom y BadVPN se quedan cortos.
#  9. Puertos de salida: cada conversacion UDP de BadVPN ocupa uno de los 28232 que el kernel reparte; al acabarse, nadie
#     abre ninguna mas. Pasan a ser 48617. Los puertos del panel quedan apartados (udp_reserve).
# 10. Conexiones cuyo cliente desaparecio (movil sin cobertura): el kernel insistia 15 minutos, reservando memoria; ahora
#     algo menos de 2, lo mismo que tarda SSH en dar por muerta la sesion.
# Nunca baja un valor que ya este mas alto, guarda los originales y se puede deshacer.
ram_mb()    { awk '/^MemTotal:/ {print int($2 / 1024); exit}' /proc/meminfo 2>/dev/null; }
net_dev()   { awk 'NR > 1 && $2 == "00000000" && $8 == "00000000" {print $1; exit}' /proc/net/route 2>/dev/null; }
netopt_on() { [[ -s $BASE/.netopt ]]; }
sysv()      { sysctl -n "$1" 2>/dev/null | tr -s ' \t' ' '; }    # valor actual de un ajuste del kernel
hsize()     { awk -v b="${1:-0}" 'BEGIN { if (b >= 1048576) printf "%.0f MB", b / 1048576; else printf "%.0f KB", b / 1024 }'; }

unit_nofile() {   # archivos abiertos por servicio: alto con la optimizacion (sin pasar fs.nr_open)
  local m
  netopt_on || { echo 65535; return; }
  m=$(cat /proc/sys/fs/nr_open 2>/dev/null)
  [[ $m =~ ^[0-9]+$ ]] || m=1048576
  (( m > 1048576 )) && m=1048576
  echo "$m"
}

badvpn_opts() {   # con la optimizacion: 64 conexiones por usuario (40 con poca RAM), datagramas de hasta 16 KB
  local r c=$BADVPN_CONNS
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] && (( r < 900 && c > 40 )) && c=40
  if netopt_on; then echo "--max-connections-for-client $c --udp-mtu $BADVPN_MTU"
  else echo "--max-connections-for-client 20"; fi
}

badvpn_flows() {   # conversaciones UDP por usuario en el motor nativo: cada una ocupa unos 5 KB, no 78
  local r; r=$(ram_mb)
  if [[ $r =~ ^[0-9]+$ ]] && (( r < 900 )); then echo 128; else echo 256; fi
}

badvpn_mem() {   # tope de memoria de BadVPN (40% de la RAM): si lo pasa, se reinicia solo BadVPN
  local r
  netopt_on || return 0
  r=$(ram_mb)
  [[ $r =~ ^[0-9]+$ ]] && (( r >= 256 )) && echo "MemoryMax=$(( r * 40 / 100 ))M"
  return 0
}

dropbear_win() {   # ventana de recepcion por conexion de Dropbear (limita la subida)
  local r
  netopt_on || { echo 65536; return; }
  r=$(ram_mb)
  if [[ $r =~ ^[0-9]+$ ]] && (( r >= 900 )); then echo 262144; else echo 131072; fi
}

netopt_list() {   # clave|valor|modo   max: solo sube  min: solo baja  set: fija  top: sube el maximo (3 numeros)
                  # puertos: amplia el rango de salida si es el de fabrica  tres: sube los tres numeros
  local ct r d=1048576 cola=4096 syn=8192 cm=65536
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  (( r < 900 )) && d=524288                        # buffer inicial de los sockets UDP (rafagas sin perdidas)
  leg_on && cola=32768 syn=32768 cm=262144          # cientos de personas que vuelven a entrar a la vez, con varias conexiones cada una
  printf '%s\n' \
    'net.core.rmem_max|16777216|max' 'net.core.wmem_max|16777216|max' \
    "net.core.rmem_default|$d|max" "net.core.wmem_default|$d|max" \
    'net.ipv4.udp_rmem_min|16384|max' 'net.ipv4.udp_wmem_min|16384|max' \
    'net.core.netdev_budget|600|max' \
    "net.ipv4.tcp_max_syn_backlog|$syn|max" \
    'net.ipv4.tcp_fin_timeout|30|min' \
    'net.core.netdev_max_backlog|16384|max' \
    "net.core.somaxconn|$cola|max" \
    'net.core.default_qdisc|fq|set' \
    'net.ipv4.tcp_rmem|16777216|top' 'net.ipv4.tcp_wmem|16777216|top' \
    'net.ipv4.tcp_mtu_probing|1|set' 'net.ipv4.tcp_slow_start_after_idle|0|set' \
    'net.ipv4.tcp_notsent_lowat|131072|min' 'net.ipv4.tcp_tw_reuse|1|set' \
    'net.ipv4.tcp_keepalive_time|300|min' 'net.ipv4.tcp_keepalive_intvl|30|min' \
    'net.ipv4.tcp_keepalive_probes|5|min' 'net.ipv4.tcp_retries2|8|min' \
    'net.ipv4.ip_local_port_range|16384 65000|puertos'
  leg_on && leg_tcp_mem
  modprobe tcp_bbr 2>/dev/null
  grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null &&
    echo 'net.ipv4.tcp_congestion_control|bbr|set'
  if [[ -e /proc/sys/net/netfilter/nf_conntrack_max ]]; then   # solo si hay NAT (UDP Custom, OpenVPN...)
    ct=$(( r * 128 )); (( ct < cm )) && ct=$cm; (( ct > 1048576 )) && ct=1048576
    printf '%s\n' "net.netfilter.nf_conntrack_max|$ct|max" \
      'net.netfilter.nf_conntrack_tcp_timeout_established|7440|min' \
      'net.netfilter.nf_conntrack_tcp_timeout_time_wait|30|min' \
      'net.netfilter.nf_conntrack_udp_timeout_stream|180|max'
  fi
  proto_installed hcr && hcr_red_list
  return 0
}

netopt_target() {   # actual valor modo  ->  valor final (nunca empeora lo que ya esta mejor)
  local cur=$1 val=$2 a='' b='' c=''
  case $3 in
    max) [[ $cur =~ ^[0-9]+$ ]] && (( cur >= val )) && { echo "$cur"; return; } ;;
    min) [[ $cur =~ ^[0-9]+$ ]] && (( cur <= val )) && { echo "$cur"; return; } ;;
    top) read -r a b c <<< "$cur"
         [[ $c =~ ^[0-9]+$ ]] && (( c >= val )) && { echo "$cur"; return; }
         echo "${a:-4096} ${b:-131072} $val"; return ;;
    puertos) [[ $cur == '32768 60999' ]] || { echo "$cur"; return; } ;;   # solo si es el de fabrica
    tres) read -r a b c <<< "$cur"                                        # los tres numeros a la vez
         [[ $c =~ ^[0-9]+$ ]] && (( c >= ${val##* } )) && { echo "$cur"; return; } ;;
  esac
  echo "$val"
}

install_netopt() {   # vps-netopt: reparte la red entre los nucleos (RPS) en cada arranque
  cat > /usr/local/bin/vps-netopt <<'EOF'
#!/bin/bash
# vps-netopt: en VPS con varios nucleos y tarjeta de red de una sola cola (lo normal en KVM)
# reparte el procesamiento de los paquetes entre todos los nucleos (RPS/RFS). Sin esto un solo
# nucleo atiende toda la red y limita los Mbps con muchos usuarios (sobre todo UDP Custom).
#   vps-netopt        lo aplica (vps-netopt.service lo ejecuta en cada arranque)
#   vps-netopt off    lo quita
#   vps-netopt iw     HCR abre una conexion por peticion y cada una arranca con 10 paquetes: con 24 llega antes a la
#                     velocidad de la linea (con mas, las lineas lentas pierden paquetes). "iw off" la deja como estaba
ventana() {   # 24 | ''  ->  ventana inicial de la ruta de salida (se cambia de una vez; una puesta por el administrador no se toca)
  local r n
  while read -r r; do
    [[ $r == default* && ! $r =~ nexthop|nhid ]] || continue
    r=${r/ linkdown/}                              # al arrancar, el cable puede no estar listo todavia
    n=${r/ initcwnd 24/}
    [[ $n == *initcwnd* ]] && continue
    [[ -n $1 ]] && n+=" initcwnd $1"
    # shellcheck disable=SC2086
    [[ ${n// /} == "${r// /}" ]] || ip -4 route change $n 2>/dev/null
  done < <(ip -4 route show default 2>/dev/null)
}
[[ ${1:-} == iw ]] && { if [[ ${2:-} == off ]]; then ventana ''; else ventana 24; fi; exit 0; }
[[ ${1:-} == off ]] && ventana ''
dev=$(awk 'NR > 1 && $2 == "00000000" && $8 == "00000000" {print $1; exit}' /proc/net/route 2>/dev/null)
[[ -n $dev && -d /sys/class/net/$dev/queues ]] || exit 0
q=( /sys/class/net/"$dev"/queues/rx-* )
n=$(nproc 2>/dev/null || echo 1)
if [[ ${1:-} == off ]]; then
  for d in "${q[@]}"; do { echo 0 > "$d/rps_cpus"; echo 0 > "$d/rps_flow_cnt"; } 2>/dev/null; done
  sysctl -qw net.core.rps_sock_flow_entries=0 2>/dev/null
  exit 0
fi
# solo con una cola y de 2 a 32 nucleos (con varias colas la tarjeta ya reparte sola)
(( ${#q[@]} == 1 && n >= 2 && n <= 32 )) || exit 0
{ echo "$(printf '%x' $(( (1 << n) - 1 )))" > "${q[0]}/rps_cpus" && echo 32768 > "${q[0]}/rps_flow_cnt"; } 2>/dev/null || exit 0
sysctl -qw net.core.rps_sock_flow_entries=32768 2>/dev/null
exit 0
EOF
  chmod 755 /usr/local/bin/vps-netopt
  cat > /etc/systemd/system/vps-netopt.service <<'EOF'
[Unit]
Description=VPS Panel - reparte la red entre todos los nucleos (RPS)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/vps-netopt

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload >/dev/null 2>&1
  systemctl enable vps-netopt >/dev/null 2>&1
  return 0
}

rps_state() {   # si | no | na (no hace falta: un nucleo o tarjeta con varias colas)
  local dev n
  local -a q
  dev=$(net_dev); [[ -n $dev ]] || { echo na; return; }
  q=( /sys/class/net/"$dev"/queues/rx-* ); n=$(nproc 2>/dev/null || echo 1)
  [[ -e ${q[0]} ]] && (( ${#q[@]} == 1 && n >= 2 )) || { echo na; return; }
  if [[ -n $(tr -d ',0\n' < "${q[0]}/rps_cpus" 2>/dev/null) ]]; then echo si; else echo no; fi
}

# Aplica los ajustes del kernel, RPS y los nuevos limites de UDP Custom, BadVPN y Dropbear.
# Cada ajuste se comprueba leyendolo de nuevo: en VPS OpenVZ/LXC el proveedor no deja cambiar
# varios y se informa cuales. Deja en NETOPT_OK y NETOPT_BAD la cantidad aplicada y no aplicada.
netopt_apply() {   # [quiet]
  local quiet=${1:-} k v m cur tgt hs b
  local -a conf=() badk=()
  panel_lock
  NETOPT_BUF=''                    # cambiaron los buffers UDP: UDP Custom se reinicia para usarlos
  log_use red "Optimizacion de red"
  NETOPT_OK=0; NETOPT_BAD=0
  touch "$NETOPT_ORIG"; chmod 600 "$NETOPT_ORIG"
  mkdir -p "${NETOPT_CONF%/*}" "${NETOPT_MODS%/*}" "${NETOPT_HASH%/*}"
  # la opcion BBR anterior queda dentro de esta (se guarda para poder deshacer)
  [[ -f /etc/sysctl.d/99-vpspanel.conf && ! -f $BASE/netopt.99 ]] && cp /etc/sysctl.d/99-vpspanel.conf "$BASE/netopt.99"
  [[ -z $quiet ]] && info "Ajustando el kernel (UDP, TCP y conntrack)..."
  udp_reserve                      # antes de ampliar el rango de puertos de salida
  while IFS='|' read -r k v m; do
    cur=$(sysv "$k")
    if [[ -z $cur ]]; then badk+=("$k"); continue; fi             # no existe en este kernel
    grep -q "^${k//./\\.}=" "$NETOPT_ORIG" || echo "$k=$cur" >> "$NETOPT_ORIG"
    tgt=$(netopt_target "$cur" "$v" "$m")
    if [[ $tgt != "$cur" ]]; then
      sysctl -qw "$k=$tgt" >> "$LOG" 2>&1
      [[ $k == net.core.?mem_* ]] && NETOPT_BUF=1
    fi
    if [[ $(sysv "$k") != "$tgt" ]]; then badk+=("$k"); continue; fi   # el proveedor no lo deja cambiar
    conf+=("$k = $tgt")
  done < <(netopt_list)
  {
    echo "# VPS PANEL: optimizacion de red (UDP Custom, BadVPN y TCP)."
    echo "# Para deshacerla: PREPARACION DEL SISTEMA > OPTIMIZAR RED > VOLVER A LOS VALORES ORIGINALES"
    printf '%s\n' "${conf[@]}"
  } > "$NETOPT_CONF"
  rm -f /etc/sysctl.d/99-vpspanel.conf
  # modulos que deben estar cargados al arrancar para que los ajustes se apliquen
  {
    printf '%s\n' "${conf[@]}" | grep -q 'tcp_congestion_control = bbr' && echo tcp_bbr
    printf '%s\n' "${conf[@]}" | grep -q 'nf_conntrack_max' && echo nf_conntrack
  } > "$NETOPT_MODS"
  [[ -s $NETOPT_MODS ]] || rm -f "$NETOPT_MODS"
  # tabla de conntrack: un cubo cada 4 entradas (busquedas rapidas con la tabla grande)
  b=$(sysv net.netfilter.nf_conntrack_buckets); hs=$(sysv net.netfilter.nf_conntrack_max)
  if [[ $b =~ ^[0-9]+$ && $hs =~ ^[0-9]+$ ]] && (( hs / 4 > b )); then
    hs=$(( hs / 4 ))
    grep -q '^hashsize=' "$NETOPT_ORIG" || echo "hashsize=$b" >> "$NETOPT_ORIG"
    sysctl -qw "net.netfilter.nf_conntrack_buckets=$hs" 2>/dev/null ||
      { echo "$hs" > /sys/module/nf_conntrack/parameters/hashsize; } 2>/dev/null
    hs=$(sysv net.netfilter.nf_conntrack_buckets)           # el kernel lo redondea: se guarda el aplicado
    [[ $hs =~ ^[0-9]+$ ]] && (( hs > b )) && echo "options nf_conntrack hashsize=$hs" > "$NETOPT_HASH"
  fi
  install_netopt
  /usr/local/bin/vps-netopt >> "$LOG" 2>&1
  echo "$NETOPT_V" > "$BASE/.netopt"
  echo "$(net_drops) $(date +%s)" > "$BASE/.netopt.base"   # para medir las perdidas nuevas
  rm -f "$BASE/netopt.off"
  NETOPT_OK=${#conf[@]}; NETOPT_BAD=${#badk[@]}
  logln "aplicados: ${conf[*]}"
  logln "no aplicados: ${badk[*]:-ninguno}"
  if [[ -z $quiet ]]; then
    ok "Kernel: $NETOPT_OK ajustes activos"
    (( NETOPT_BAD )) && warn "$NETOPT_BAD ajustes no se pueden cambiar en este VPS (kernel o proveedor)"
    [[ $(rps_state) == si ]] && ok "RPS: la red se procesa en los $(nproc) nucleos"
  fi
  netopt_services "$quiet"
  # si aun falta uvloop (apt estaba ocupado), se instala y los proxies activos lo toman
  if proxy_python && ! uvloop_ok && uvloop_install; then
    systemctl try-restart vps-ws vps-socks vps-wsepro vps-stunnel >> "$LOG" 2>&1
  fi
  # las perdidas se cuentan desde aqui: sin los paquetes caidos mientras se reiniciaban los servicios
  echo "$(net_drops) $(date +%s)" > "$BASE/.netopt.base"
  panel_unlock
  return 0
}

netopt_services() {   # [quiet]  ->  UDP Custom, BadVPN y Dropbear toman los limites actuales
  local k f quiet=${1:-}
  for k in udp badvpn dropbear; do   # solo lo instalado; lo detenido sigue detenido
    proto_installed "$k" || continue
    f=''; [[ $k == udp ]] && f=${NETOPT_BUF:-}
    if [[ -n $quiet ]]; then FORCE_RESTART=$f apply_proto "$k" >/dev/null 2>&1; else FORCE_RESTART=$f apply_proto "$k"; fi
  done
  return 0
}

netopt_revert() {   # vuelve a los valores que tenia el sistema antes de la optimizacion
  local k v
  log_use red "Volver a los valores originales"
  if [[ -s $NETOPT_ORIG ]]; then
    while IFS='=' read -r k v; do
      [[ -n $v ]] || continue
      case $k in
        hashsize) sysctl -qw "net.netfilter.nf_conntrack_buckets=$v" 2>/dev/null ||
                    { echo "$v" > /sys/module/nf_conntrack/parameters/hashsize; } 2>/dev/null ;;
        *.*)      sysctl -qw "$k=$v" >> "$LOG" 2>&1 ;;
      esac
    done < "$NETOPT_ORIG"
  fi
  [[ -x /usr/local/bin/vps-netopt ]] && /usr/local/bin/vps-netopt off >> "$LOG" 2>&1
  systemctl disable vps-netopt >/dev/null 2>&1
  rm -f /etc/systemd/system/vps-netopt.service /usr/local/bin/vps-netopt
  rm -f "$NETOPT_CONF" "$NETOPT_MODS" "$NETOPT_HASH" "$NETOPT_ORIG" "$BASE/.netopt" "$BASE/.netopt.base"
  [[ -f $BASE/netopt.99 ]] && mv -f "$BASE/netopt.99" /etc/sysctl.d/99-vpspanel.conf
  systemctl daemon-reload >/dev/null 2>&1
  return 0
}

netopt_due() {   # 0 si falta aplicarla (primera vez o version nueva) y el administrador no la deshizo
  [[ ! -f $BASE/netopt.off && $(cat "$BASE/.netopt" 2>/dev/null) != "$NETOPT_V" ]]
}

netopt_update() {   # [quiet]  ->  la aplica sola la primera vez o cuando cambia su version
  local -a act=()
  netopt_due || return 0
  panel_lock
  netopt_due || { panel_unlock; return 0; }                   # la aplico otra sesion mientras se esperaba
  if [[ -n ${1:-} || ! -t 0 || ! -t 1 ]]; then netopt_apply quiet; panel_unlock; return 0; fi
  is_on udp && act+=("UDP Custom"); is_on badvpn && act+=("BadVPN")
  cls
  title "OPTIMIZACION DE RED" "$GRN"
  echo " Se aplican ajustes de velocidad y latencia para UDP Custom,"
  echo " BadVPN y TCP. Se puede deshacer en PREPARACION DEL SISTEMA >"
  echo " OPTIMIZAR RED."
  case ${#act[@]} in
    1) echo " ${act[0]} se reinicia: sus usuarios se reconectan solos." ;;
    2) echo " ${act[0]} y ${act[1]} se reinician: sus usuarios se reconectan solos." ;;
  esac
  echo
  netopt_apply
  panel_unlock                                                # la pausa no hace esperar a otras sesiones
  echo
  netopt_diag
  pause
}

udp_skmem() {   # puerto  ->  "buffer descartes" del socket UDP que escucha en ese puerto (ss -m)
  local s
  s=$(ss -Huamn "sport = :$1" 2>/dev/null | tr -s ' \t\n' ' ' | sed -n 's/.*skmem:(\([^)]*\)).*/\1/p' | head -1)
  [[ -n $s ]] || return 1
  printf '%s %s\n' "$(sed -n 's/.*rb\([0-9]*\).*/\1/p' <<< "$s")" "$(sed -n 's/.*,d\([0-9]*\).*/\1/p' <<< "$s")"
}

cpu_top() {   # total irq antes despues (/proc/N/stat)  ->  "programa 40%, programa 20%" (desde el 5%)
  { printf '%s\n' "$3"; echo ::; printf '%s\n' "$4"; } | awk -v t="$1" -v irq="$2" '
    $0 == "::" { fin = 1; next }
    !match($0, /^[0-9]+ \(.*\)/) { next }
    { s = substr($0, 1, RLENGTH); i = index(s, "("); n = substr(s, i + 1, length(s) - i - 1)
      split(substr($0, RLENGTH + 2), f, " "); j = f[12] + f[13]
      if (!fin) a[$1] = j; else { d = j - a[$1]; if (d > 0 && d <= t) c[n] += d } }
    END { if (irq > 0) c["red (kernel)"] += irq       # interrupciones: casi todo es mover paquetes
          for (q = 0; q < 2; q++) {
            m = ""; for (n in c) if (c[n] * 100 >= t * 5 && (m == "" || c[n] > c[m])) m = n
            if (m == "") break
            v = m; gsub(/[^A-Za-z0-9_.:\/() +-]/, "?", v)
            out = out (q ? ", " : "") v " " int(c[m] * 100 / t) "%"; delete c[m] }
          print out }'
}

cpu_sample() {   # -> "uso% robado% programas" medidos durante 1 segundo (los que mas CPU usan)
  local -a x y
  local i t=0 idle st p1 p2
  p1=$(cat /proc/[0-9]*/stat 2>/dev/null)
  read -ra x < /proc/stat; sleep 1; read -ra y < /proc/stat
  p2=$(cat /proc/[0-9]*/stat 2>/dev/null)
  for i in 1 2 3 4 5 6 7 8; do t=$(( t + ${y[i]:-0} - ${x[i]:-0} )); done
  idle=$(( ${y[4]:-0} - ${x[4]:-0} + ${y[5]:-0} - ${x[5]:-0} ))   # inactivo + espera de disco
  st=$(( ${y[8]:-0} - ${x[8]:-0} ))                               # tiempo que el proveedor no le dio al VPS
  (( t > 0 )) || t=1
  i=$(( ${y[6]:-0} - ${x[6]:-0} + ${y[7]:-0} - ${x[7]:-0} ))     # interrupciones (red)
  echo "$(( (t - idle - st) * 100 / t )) $(( st * 100 / t )) $(cpu_top "$t" "$i" "$p1" "$p2")"
}

net_drops() {   # -> "udp cola": paquetes UDP descartados por buffer lleno y por cola de entrada llena
  local u d=0 x
  u=$(awk '$1 == "Udp:" { if (!h) { for (i = 2; i <= NF; i++) n[i] = $i; h = 1 }
            else { for (i = 2; i <= NF; i++) if (n[i] == "RcvbufErrors") print $i; exit } }' /proc/net/snmp 2>/dev/null)
  while read -r _ x _; do [[ $x =~ ^[0-9a-fA-F]{1,15}$ ]] && d=$(( d + 16#$x )); done < /proc/net/softnet_stat
  [[ $u =~ ^[0-9]+$ ]] || u=0
  echo "$u $d"
}

nline() {   # etiqueta valor ok|warn|bad|na  ->  fila del diagnostico
  local s c
  case $3 in
    ok)   s=OK;        c=$GRN ;;
    warn) s=MEJORABLE; c=$YEL ;;
    bad)  s=LIMITA;    c=$RED ;;
    *)    s='-';       c=$GRY ;;
  esac
  printf ' %s%-13s%s %s%-26.26s%s %s%s%s\n' "$BLU" "$1" "$RST" "$WHT" "$2" "$RST" "$c" "$s" "$RST"
}

# Diagnostico de cada VPS: que esta limitando la velocidad, con datos medidos (no supuestos).
netopt_diag() {
  local dev n r q virt aes cpu st top v x s rb d cnt max pct w st2 bx bd since FW=13
  dev=$(net_dev); n=$(nproc 2>/dev/null || echo 1); r=$(ram_mb)
  q=$(ls -d /sys/class/net/"${dev:-none}"/queues/rx-* 2>/dev/null | wc -l)
  virt=$(systemd-detect-virt 2>/dev/null); virt=${virt:-desconocido}
  if grep -qw aes /proc/cpuinfo 2>/dev/null; then aes=si; else aes=no; fi
  read -r cpu st top <<< "$(cpu_sample)"
  field "VPS:" "${virt^^}, $n CPU, $(fmt_mb "${r:-0}") RAM, kernel $(uname -r | cut -d- -f1)"
  s=$GRN; (( st >= 10 || cpu >= 85 )) && s=$YEL
  field "CPU:" "uso ${cpu}%, robado ${st}%, AES-NI $aes" "$s"
  (( cpu >= 85 )) && [[ -n $top ]] && field "MAS CPU:" "${top:0:38}" "$YEL"
  case $(rps_state) in
    si) x="RPS activo" ;; no) x="RPS apagado: 1 nucleo" ;; *) x="sin RPS (no hace falta)" ;;
  esac
  field "RED:" "${dev:--}, $q cola(s), $x"
  section "UDP (UDP CUSTOM Y BADVPN)"
  v=$(sysv net.core.rmem_max)
  if [[ $v =~ ^[0-9]+$ ]]; then
    if (( v >= 8388608 )); then st2=ok; else st2=bad; fi
    nline "BUFFER UDP:" "$(hsize "$v") como maximo" "$st2"
  else nline "BUFFER UDP:" "no disponible" na; fi
  if is_on udp && read -r rb d < <(udp_skmem "$PORT_UDP"); then
    if [[ $rb =~ ^[0-9]+$ ]] && (( rb >= 2097152 )); then st2=ok; else st2=bad; fi
    [[ $st2 == ok && ${d:-0} != 0 ]] && st2=warn
    nline "UDP CUSTOM:" "buffer $(hsize "$rb"), ${d:-0} descartes" "$st2"
  elif is_on udp; then nline "UDP CUSTOM:" "activo (sin ss para medir)" na
  else nline "UDP CUSTOM:" "no esta activo" na; fi
  # perdidas: desde que se optimizo (si se reinicio el VPS, desde el arranque)
  read -r x d <<< "$(net_drops)"
  bx=''; bd=''
  [[ -r $BASE/.netopt.base ]] && read -r bx bd _ < "$BASE/.netopt.base"
  if netopt_on && [[ $bx =~ ^[0-9]+$ && $bd =~ ^[0-9]+$ ]]; then
    (( x >= bx )) && x=$(( x - bx )); (( d >= bd )) && d=$(( d - bd )); since="desde la optimizacion"
  else since="desde el arranque"; fi
  if (( x == 0 )); then st2=ok; else st2=warn; fi
  nline "PERDIDAS UDP:" "$x $since" "$st2"
  v=$(sysv net.core.netdev_max_backlog)
  if [[ $v =~ ^[0-9]+$ ]] && (( v >= 8192 )); then st2=ok; else st2=warn; fi
  (( d > 0 )) && [[ $st2 == ok ]] && st2=warn
  nline "COLA ENTRADA:" "${v:--}, $d descartes" "$st2"
  cnt=$(sysv net.netfilter.nf_conntrack_count); max=$(sysv net.netfilter.nf_conntrack_max)
  if [[ $cnt =~ ^[0-9]+$ && $max =~ ^[0-9]+$ ]] && (( max > 0 )); then
    pct=$(( cnt * 100 / max ))
    if (( pct >= 90 )); then st2=bad; elif (( pct >= 70 || max < 65536 )); then st2=warn; else st2=ok; fi
    nline "CONNTRACK:" "$cnt de $max ($pct%)" "$st2"
  else nline "CONNTRACK:" "sin NAT (no hace falta)" na; fi
  if proto_installed badvpn; then
    w=$(sed -n 's/^ExecStart=.*--\(flujos\|max-connections-for-client\) \([0-9]*\).*/\2/p' /etc/systemd/system/vps-badvpn.service 2>/dev/null | head -1)
    if (( ${w:-0} >= 40 )); then st2=ok; else st2=warn; fi
    nline "BADVPN:" "${w:--} conexiones UDP/usuario" "$st2"
  else nline "BADVPN:" "no instalado" na; fi
  section "TCP (SSH, WEBSOCKET Y SALIDA)"
  v=$(sysv net.ipv4.tcp_congestion_control)
  if [[ $v == bbr ]]; then st2=ok; else st2=warn; fi
  nline "CONGESTION:" "${v:--} + $(sysv net.core.default_qdisc)" "$st2"
  v=$(sysv net.ipv4.tcp_rmem); v=${v##* }
  if [[ $v =~ ^[0-9]+$ ]] && (( v >= 16777216 )); then st2=ok; else st2=warn; fi
  nline "BUFFER TCP:" "$(hsize "${v:-0}") como maximo" "$st2"
  if [[ $(sysv net.ipv4.tcp_mtu_probing) =~ ^[12]$ ]]; then nline "MTU PROBING:" "activo (redes moviles)" ok
  else nline "MTU PROBING:" "apagado" warn; fi
  if [[ $(sysv net.ipv4.tcp_slow_start_after_idle) == 0 ]]; then nline "TRAS PAUSAS:" "sigue a toda velocidad" ok
  else nline "TRAS PAUSAS:" "vuelve a arranque lento" warn; fi
  if proto_installed dropbear; then
    w=$(sed -n 's/^ExecStart=.*-W[ ,]\([0-9]*\).*/\1/p' /etc/systemd/system/vps-dropbear.service 2>/dev/null | head -1)
    if (( ${w:-0} >= 131072 )); then st2=ok; else st2=warn; fi
    nline "DROPBEAR:" "ventana $(hsize "${w:-0}")" "$st2"
  fi
  line_eq
  if netopt_on; then field "OPTIMIZACION:" "ACTIVA (version $(cat "$BASE/.netopt"))" "$GRN"
  else field "OPTIMIZACION:" "DESACTIVADA" "$RED"; fi
}

_speed_get() {   # archivo modo  ->  bytes por segundo (Cloudflare) en el archivo
  local f=$2 t
  if [[ $1 == down ]]; then
    curl -s -o /dev/null --max-time 25 -w '%{speed_download}' 'https://speed.cloudflare.com/__down?bytes=25000000' > "$f"
  else
    t=$(mktemp); head -c 10000000 /dev/urandom > "$t"
    curl -s -o /dev/null --max-time 25 -w '%{speed_upload}' -H 'Content-Type: application/octet-stream' \
      --data-binary @"$t" 'https://speed.cloudflare.com/__up' > "$f"
    rm -f "$t"
  fi
  return 0
}

net_speed() {   # velocidad del propio VPS: el maximo que puede repartir entre todos los usuarios
  local f d u
  f=$(mktemp)
  echo " Prueba desde el VPS hasta Cloudflare (bajada 25 MB, subida 10 MB)."
  echo
  spin "Midiendo la bajada" _speed_get down "$f"; d=$(cat "$f" 2>/dev/null)
  spin "Midiendo la subida" _speed_get up "$f"; u=$(cat "$f" 2>/dev/null)
  rm -f "$f"; NET_DOWN=${d:-0}
  field "BAJADA:" "$(awk -v b="${d:-0}" 'BEGIN { if (b + 0 > 0) printf "%.0f Mbps", b * 8 / 1000000; else print "no disponible" }')"
  field "SUBIDA:" "$(awk -v b="${u:-0}" 'BEGIN { if (b + 0 > 0) printf "%.0f Mbps", b * 8 / 1000000; else print "no disponible" }')"
  echo
  echo " Es lo maximo que este VPS puede dar a todos los usuarios juntos."
  echo " Si es bajo, el limite esta en el plan o en el proveedor, no en el panel."
}

menu_netopt() {   # PREPARACION DEL SISTEMA > OPTIMIZAR RED
  local o c=''
  while :; do
    sub_header "OPTIMIZACION DE RED"
    netopt_diag
    line_eq
    item 1 "APLICAR OPTIMIZACION (UDP, TCP Y BADVPN)" "$GRN"
    item 2 "MEDIR VELOCIDAD DEL VPS (USA ~35 MB)"
    netopt_on && item 3 "VOLVER A LOS VALORES ORIGINALES" "$RED"
    menu_end
    ask o || return
    case $o in
      1) sub_header "OPTIMIZACION DE RED"
         if is_on udp || is_on badvpn; then
           info "Si cambian sus ajustes, UDP Custom y BadVPN se reinician (los usuarios se reconectan solos)."
           menu_end
           rd "APLICAR AHORA? (S/n): " c
           [[ $c == [nN0]* ]] && continue
         fi
         netopt_apply ;;
      2) sub_header "VELOCIDAD DEL VPS"; net_speed ;;
      3) netopt_on || continue
         sub_header "VALORES ORIGINALES"
         leg_on && warn "Con el usuario legendario ($LEG_N personas) hace falta."
         menu_end1
         rd "QUITAR LA OPTIMIZACION Y VOLVER A LOS VALORES DEL SISTEMA? (s/N): " c
         [[ $c == [sS]* ]] || continue
         netopt_revert
         touch "$BASE/netopt.off"                 # no se vuelve a aplicar sola
         netopt_services
         ok "Valores originales restaurados (no se aplica de nuevo sola)" ;;
      0) return ;;
      *) continue ;;
    esac
    pause
  done
}

cfg_swap() {
  local s
  menu_end1
  rd_def0 "Tamano de swap en MB [1024]:" s 1024 || return 3
  [[ $s =~ ^[0-9]+$ ]] || { err "Tamano invalido"; return 1; }
  swapoff /swapfile 2>/dev/null; rm -f /swapfile
  fallocate -l "${s}M" /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count="$s" status=none
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null && swapon /swapfile || { err "No se pudo activar el swap"; return 1; }
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
  sysctl -w vm.swappiness=10 >/dev/null
  echo 'vm.swappiness=10' > /etc/sysctl.d/98-vpspanel-swap.conf
  ok "Swap de ${s}MB activo"
}

cfg_cache() {
  sync
  echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
  apt-get clean >/dev/null 2>&1
  journalctl --vacuum-size=50M >/dev/null 2>&1
  ok "Cache y registros limpiados"
}

cfg_dns() {
  local d1 d2
  menu_end1
  rd_def0 "DNS primario [1.1.1.1]:" d1 1.1.1.1 || return 3
  rd_def0 "DNS secundario [8.8.8.8]:" d2 8.8.8.8 || return 3
  if systemctl is-active --quiet systemd-resolved; then
    mkdir -p /etc/systemd/resolved.conf.d
    printf '[Resolve]\nDNS=%s %s\n' "$d1" "$d2" > /etc/systemd/resolved.conf.d/vpspanel.conf
    systemctl restart systemd-resolved
  else
    chattr -i /etc/resolv.conf 2>/dev/null
    printf 'nameserver %s\nnameserver %s\n' "$d1" "$d2" > /etc/resolv.conf
  fi
  ok "DNS configurados: $d1 $d2"
}

cfg_domain() {
  ensure_base || return 1
  log_use dominio "Dominio y certificado"
  local d rc
  local -a kt=()
  menu_end1
  rd0 "Dominio (vacio = certificado autofirmado con la IP): " d || return 3
  if [[ -z $d ]]; then
    rm -f "$DOMAIN_F"
    mk_selfsigned "$IP"
    ok "Certificado autofirmado generado"
    v2_tls_sync
    hcr_tls_sync
    return 0
  fi
  [[ $d =~ ^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || { err "Dominio invalido"; return 1; }
  apt_i certbot || return 1

  # certbot --standalone necesita el puerto 80: se detiene lo del panel que lo use y se
  # vuelve a iniciar al terminar (tambien en cada renovacion automatica)
  mkdir -p /etc/letsencrypt/renewal-hooks/{pre,post,deploy}
  cat > /etc/letsencrypt/renewal-hooks/pre/vpspanel.sh <<'EOF'
#!/bin/sh
: > /run/vpspanel-80.stopped
for u in vps-ws vps-socks vps-wsepro v2ray squid vps-psiphon vps-hcr; do
  pid=$(systemctl show -p MainPID --value "$u" 2>/dev/null)
  [ -n "$pid" ] && [ "$pid" != 0 ] || continue
  if ss -Hltnp 'sport = :80' 2>/dev/null | grep -q "pid=$pid,"; then
    systemctl stop "$u" && echo "$u" >> /run/vpspanel-80.stopped
  fi
done
iptables -w -I INPUT -p tcp --dport 80 -m comment --comment vpspanel-certbot -j ACCEPT 2>/dev/null
exit 0
EOF
  cat > /etc/letsencrypt/renewal-hooks/post/vpspanel.sh <<'EOF'
#!/bin/sh
iptables -w -D INPUT -p tcp --dport 80 -m comment --comment vpspanel-certbot -j ACCEPT 2>/dev/null
if [ -f /run/vpspanel-80.stopped ]; then
  while read -r u; do systemctl start "$u"; done < /run/vpspanel-80.stopped
  rm -f /run/vpspanel-80.stopped
fi
exit 0
EOF
  cat > /etc/letsencrypt/renewal-hooks/deploy/vpspanel.sh <<EOF
#!/bin/sh
cat /etc/letsencrypt/live/$d/fullchain.pem /etc/letsencrypt/live/$d/privkey.pem > $CERT
chmod 600 $CERT
systemctl restart vps-stunnel 2>/dev/null
exit 0
EOF
  chmod 755 /etc/letsencrypt/renewal-hooks/{pre,post,deploy}/vpspanel.sh

  /etc/letsencrypt/renewal-hooks/pre/vpspanel.sh
  # clave ECDSA: firmar cada conexion TLS nueva cuesta 28 veces menos CPU que con RSA (certbot anterior a la 1.10 no la ofrece)
  certbot --help all 2>/dev/null | grep -q -- '--key-type' && kt=(--key-type ecdsa)
  certbot certonly --standalone -d "$d" "${kt[@]}" --non-interactive --agree-tos --register-unsafely-without-email 2>&1 | tee -a "$LOG"
  rc=${PIPESTATUS[0]}
  /etc/letsencrypt/renewal-hooks/post/vpspanel.sh
  (( rc == 0 )) || { err "certbot fallo: verifica que $d apunte a $IP y que el puerto 80 este abierto en el proveedor."; return 1; }

  echo "$d" > "$DOMAIN_F"
  /etc/letsencrypt/renewal-hooks/deploy/vpspanel.sh
  ok "Certificado Let's Encrypt instalado para $d"
  v2_tls_sync
  hcr_tls_sync
  return 0
}

cfg_root() {
  local c
  info "Se activa el acceso root por contrasena y se cambia su clave."
  menu_end
  rd0 "ENTER PARA CONTINUAR: " c || return 3
  cat > /etc/ssh/sshd_config.d/01-vpspanel-root.conf <<EOF
PermitRootLogin yes
EOF
  if passwd root; then
    cfg_ssh
    ok "Acceso root por contrasena activado"
  fi
}

restart_services() {   # reinicia lo que esta activo (todo a la vez) y comprueba que de verdad responda
  local k
  local -a ks=() us=()
  log_use servicios "Reiniciar servicios"
  is_on ssh && ssh_restart && echo "  reiniciado: ssh"
  for k in "${PROTO_KEYS[@]}"; do
    is_on "$k" && { ks+=("$k"); us+=("$(svc_unit "$k")"); }
  done
  (( ${#us[@]} )) && systemctl restart "${us[@]}" >> "$LOG" 2>&1
  for k in "${ks[@]}"; do VERIFY_WAIT=30 verify "$k" "$(proto_label "$k")"; done
  fw_sync
  ok "Servicios reiniciados"
}

autostart_on() { [[ -r /root/.bashrc && $(< /root/.bashrc) == *vpspanel-autostart* ]]; }

autostart_enable() {
  autostart_on || echo '[[ $- == *i* && -z "${VPSPANEL_ACTIVE:-}" ]] && vpspanel # vpspanel-autostart' >> /root/.bashrc
}

toggle_autostart() {
  if autostart_on; then
    sed -i '/vpspanel-autostart/d' /root/.bashrc
    ok "Auto-inicio desactivado"
  else
    autostart_enable
    ok "Auto-inicio activado"
  fi
}

autostart_default() {   # primera ejecucion: el auto-inicio queda ACTIVADO
  [[ -f $BASE/.autostart.init ]] && return 0
  if [[ -s $NAME_F ]]; then touch "$BASE/.autostart.init"; return 0; fi   # panel ya en uso: se respeta tu ajuste
  if [[ -x /usr/local/bin/vpspanel ]]; then
    autostart_enable
    touch "$BASE/.autostart.init"
  fi
}

panel_cmd() {   # texto con el que se abre el panel
  if [[ -x /usr/local/bin/vpspanel ]]; then echo vpspanel
  else echo "bash $(readlink -f "$0" 2>/dev/null || echo vps-panel.sh)"; fi
}

show_access() {   # pantalla posterior al primer registro
  local c; c=$(panel_cmd)
  sub_header "REGISTRO COMPLETO"
  if autostart_on; then
    field "AUTO-INICIO:" "ACTIVADO" "$GRN"
    echo " El panel se abre solo al entrar por SSH."
    echo " Si lo desactivas, abrelo con este comando:"
  else
    field "AUTO-INICIO:" "DESACTIVADO" "$RED"
    echo " El panel no se abre solo. Para abrirlo escribe:"
  fi
  echo
  printf ' %s%s%s\n\n' "$YEL" "$c" "$RST"
  echo " Para cambiarlo: Herramientas > Auto-inicio"
  pause
}

# ------------------------------ Desinstalar ---------------------------
uninstall_all() {
  local c='' s u p keep=''
  warn "Se eliminaran el panel y sus servicios."
  warn "Tambien se borraran las cuentas SSH."
  menu_end
  rd "ESCRIBE SI PARA CONTINUAR: " c
  [[ $c == SI ]] || return 3
  # copia final: si se conservan las copias, al instalar el panel otra vez los usuarios vuelven solos
  if bk_snap antes-de-desinstalar; then [[ -n $BK_LAST ]] && ok "Copia de seguridad final: $BK_LAST"
  else warn "No se pudo crear la copia final (quedan las anteriores)."; fi
  echo
  info "Con las copias, al instalar de nuevo el panel"
  info "vuelven solos los usuarios y la configuracion."
  menu_end
  rd0 "CONSERVAR LAS COPIAS DE SEGURIDAD? (S/n): " keep || return 3
  NO_AUTOBK=1                                    # desde aqui no se crean mas copias automaticas
  rm -f "${LEG_ON:?}"; leg_pesos off; v2_leg; v2_leg_unit      # V2Ray queda instalado: con su programa y su configuracion normales
  netopt_on && netopt_revert >/dev/null 2>&1     # el kernel y la red vuelven a los valores que tenian
  while IFS='|' read -r u p _ || [[ -n $u ]]; do
    [[ -n $u ]] || continue
    if id "$u" >/dev/null 2>&1 && ! panel_uid "$u"; then continue; fi   # nunca root ni cuentas del sistema
    pkill -KILL -u "$u" 2>/dev/null; userdel -f "$u" 2>/dev/null
  done < "$USERDB"
  for s in vps-dropbear vps-stunnel vps-sslws vps-badvpn vps-ws vps-socks vps-wsepro vps-slowdns \
           udp-custom vps-psiphon vps-hcr vps-hcrssh vps-firewall vps-netopt; do
    systemctl disable --now "$s" >/dev/null 2>&1
    svc_cut "$s"
    rm -f "/etc/systemd/system/$s.service"
  done
  systemctl disable --now squid v2ray >/dev/null 2>&1
  veil_installed && veil_remove                    # disfraz VEIL (si estaba activado)
  if [[ -f $OVPN_DIR/server-udp.conf ]]; then      # OpenVPN UDP del panel (la CA y la regla de PAM se quitan con las del TCP o aqui si no hay TCP)
    systemctl disable --now openvpn-server@server-udp >/dev/null 2>&1
    rm -f "$OVPN_DIR/server-udp.conf"
    [[ -f $OVPN_DIR/server.conf ]] || rm -f "$OVPN_DIR"/{ca.crt,ca.key,ca.srl,server.crt,server.key} /etc/pam.d/openvpn-vpspanel
  fi
  if [[ -f $OVPN_DIR/server.conf ]]; then          # OpenVPN del panel
    systemctl disable --now openvpn-server@server >/dev/null 2>&1
    rm -f "$OVPN_DIR"/{server.conf,ca.crt,ca.key,ca.srl,server.crt,server.key} /etc/pam.d/openvpn-vpspanel
  fi
  if [[ -f $WG_CONF ]] && ! grep -q '^PostUp' "$WG_CONF"; then   # WireGuard del panel (sin PostUp)
    systemctl disable --now wg-quick@wg0 >/dev/null 2>&1
    rm -f "$WG_CONF"
  fi
  [[ -x /usr/local/bin/vps-fw ]] && { /usr/local/bin/vps-fw udpclean "$PORT_UDP"; /usr/local/bin/vps-fw clear; }
  systemctl daemon-reload
  rm -rf /etc/udp-custom
  rm -f /usr/local/bin/{vps-ws.py,vps-proxy.py,vps-probe,vps-fw,vps-sessions,vps-limiter,vps-cleanup,vps-cortar,vps-rollback,vps-netopt,badvpn-udpgw,dnstt-server,psiphond,wireguard-go}
  rm -f /etc/systemd/system/vps-netopt.service "$NETOPT_CONF" "$NETOPT_MODS" "$NETOPT_HASH" "$UDP_RESERVA"
  rm -f /etc/systemd/system/squid.service.d/vpspanel.conf
  rm -f /etc/cron.d/vpspanel /etc/sysctl.d/99-vpspanel.conf /etc/sysctl.d/99-vpspanel-forward.conf
  rm -f /etc/ssh/sshd_config.d/00-vpspanel.conf /etc/ssh/sshd_config.d/01-vpspanel-root.conf
  sed -i '/# vpspanel$/d' /etc/pam.d/sshd 2>/dev/null
  rm -rf /etc/systemd/system/ssh.service.d/vpspanel.conf "${MOTOR%/*}" "$MOTOR_OLD" "${MOTOR_SRC%/*}" /usr/local/bin/vps-v2user
  hcr_quita
  userdel vpsmotor >/dev/null 2>&1; systemctl daemon-reload
  rm -f /etc/letsencrypt/renewal-hooks/{pre,post,deploy}/vpspanel.sh /etc/letsencrypt/renewal-hooks/deploy/vpspanel-v2ray.sh
  rm -rf "$V2TLS_DIR"
  systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null
  autostart_on && sed -i '/vpspanel-autostart/d' /root/.bashrc
  rm -rf "$BASE" "$LOG_DIR" "$UPD_DIR" "$RUN_DIR"
  rm -f "$PANEL_BIN"
  if [[ $keep == [nN]* ]]; then
    rm -rf "$BK_DIR"
    ok "Copias de seguridad borradas."
  else
    ok "Copias de seguridad conservadas en $BK_DIR"
    info "Al instalar el panel otra vez, todo se recupera solo."
  fi
  ok "Panel desinstalado (squid y v2ray quedan instalados pero detenidos)."
  exit 0
}


# Instala este archivo como "vpspanel". Si habia otra version instalada (actualizacion a mano con
# el instalador nuevo), antes guarda esa version (vps-rollback) y una copia de los datos.
self_install() {
  local me; me=$(readlink -f "$0" 2>/dev/null)
  [[ -f $me && $me != "$PANEL_BIN" ]] || return 0
  cmp -s "$me" "$PANEL_BIN" 2>/dev/null && return 0
  if [[ -s $PANEL_BIN ]]; then
    script_save "$PANEL_BIN" && install_rollback 2>/dev/null
    bk_snap antes-de-actualizar >/dev/null 2>&1
  fi
  install -m 755 "$me" "$PANEL_BIN.new" && mv -f "$PANEL_BIN.new" "$PANEL_BIN"
}


# ------------------------------ Copias de seguridad -------------------
# Todo lo necesario para recuperar el panel se guarda en $BK_DIR, fuera de $BASE: usuarios con su
# contrasena (texto y hash del sistema), vencimiento y limite; cuentas V2Ray y de prueba; puertos,
# nombre, banner, dominio y certificado; llaves de SlowDNS y Psiphon; CA y llaves de OpenVPN;
# WireGuard con sus clientes. Cada copia es un .tar.gz autocontenido con un MANIFEST (formato,
# version, fecha, cuentas y protocolos): sirve tambien en otro VPS.
#   automatica: al volver al menu principal y al salir, solo si algo cambio; y una diaria (cron)
#   por evento: antes de actualizar, restaurar o desinstalar, y a mano (COPIAS DE SEGURIDAD)
# Restaurar UNE las cuentas (las de la copia + las actuales que no estan en ella): no borra ninguna.
# Lo que nunca se copia ni se restaura (temporales, candados y marcas propias de este servidor):
BK_SKIP='^(\.prep|\.helpers|\.ram|\.netopt(\.base)?|netopt\.(orig|99)|[^/]*\.lock|fw\.(ports|nat)|health\.list|motor\.off.*|.*\.tmp|(.*/)?\.tmp-.*)$'
BK_DBS='^(users\.db|v2ray\.db|users\.exp|legendario\.db|vencidas|quick\.seq|test\.seq)$'   # se unen aparte al restaurar

bk_files() { ls -1 "$BK_DIR"/vpspanel-*.tar.gz 2>/dev/null | LC_ALL=C sort -r; }   # la mas reciente primero

mf_get() {   # clave MANIFEST  ->  valor (solo caracteres seguros: la copia puede venir de otro VPS)
  sed -n "s/^$1=//p" "$2" 2>/dev/null | head -1 | tr -cd 'A-Za-z0-9 ._:/@+,-' | cut -c1-60
}

bk_fingerprint() {   # huella rapida (nombres, tamanos, fechas): si no cambio, no hace falta copiar
  {                    # sin candados ni temporales (el cron abre cleanup.lock cada minuto)
    find "$BASE" -type f ! -name '*.lock' ! -name '*.tmp' ! -name '.tmp-*' ! -name 'fw.ports' ! -name 'fw.nat' \
      ! -name 'health.list' ! -name 'motor.off*' ! -name '.ram' ! -name '.prep' ! -name '.helpers' ! -name '.netopt*' -printf '%P %s %T@\n' 2>/dev/null
    stat -c '%n %s %Y' "$OVPN_DIR/ca.crt" "$OVPN_DIR/server.key" "$WG_CONF" /etc/shadow 2>/dev/null
  } | LC_ALL=C sort | sha256sum | cut -d' ' -f1
}

bk_collect() {   # carpeta  ->  arma ahi vpspanel-backup/ con los datos actuales del panel
  local d=$1/vpspanel-backup f list=$1/.list
  mkdir -p "$d/base" "$d/extra" || return 1
  ( cd "$BASE" && find . -type f -size -5M -print0 2>/dev/null ) |
    while IFS= read -r -d '' f; do f=${f#./}; [[ $f =~ $BK_SKIP ]] || printf '%s\0' "$f"; done > "$list"
  tar -C "$BASE" --null -T "$list" -cf - 2>/dev/null | tar -C "$d/base" -xpf - || return 1
  for f in ca.crt ca.key ca.srl server.crt server.key; do
    [[ -f $OVPN_DIR/$f ]] || continue
    mkdir -p "$d/extra/openvpn" && cp -p -- "$OVPN_DIR/$f" "$d/extra/openvpn/$f" || return 1
  done
  if [[ -f $WG_CONF ]]; then
    mkdir -p "$d/extra/wireguard" && cp -p -- "$WG_CONF" "$d/extra/wireguard/wg0.conf" || return 1
  fi
  # contrasena de cada cuenta tal como la tiene el sistema (hash): al restaurar queda identica
  awk -F'|' 'FILENAME == ARGV[1] { if ($1 != "") u[$1]; next }
             { split($0, a, ":"); if (a[1] in u) print a[1] ":" a[2] }' "$USERDB" /etc/shadow > "$d/extra/shadow" 2>/dev/null
  touch "$d/base/users.db" "$d/base/v2ray.db" "$d/base/users.exp"
  rm -f "$list"
  chmod -R go-rwx "$d"
  return 0
}

bk_datahash() {   # carpeta  ->  hash del contenido (sin MANIFEST): dos copias con los mismos datos coinciden
  ( cd "$1/vpspanel-backup" && find . -type f ! -name MANIFEST -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum ) |
    sha256sum | cut -d' ' -f1
}

bk_manifest() {   # carpeta motivo hash
  local d=$1/vpspanel-backup k pl='' ns nv
  for k in "${PROTO_KEYS[@]}"; do proto_installed "$k" && pl+="$k "; done
  ns=$(grep -c '^[^|]' "$d/base/users.db" 2>/dev/null); nv=$(grep -c '^[^|]' "$d/base/v2ray.db" 2>/dev/null)
  {
    echo "format=$BK_FORMAT"
    echo "panel_version=$VERSION"
    echo "created=$(date +%s)"
    echo "reason=$2"
    echo "host=$(hostname 2>/dev/null)"
    echo "ip=${IP:-$(hostname -I 2>/dev/null | awk '{print $1}')}"
    echo "name=$(vps_name)"
    echo "ssh_users=${ns:-0}"
    echo "v2_users=${nv:-0}"
    echo "protocols=${pl% }"
    echo "data_hash=$3"
  } > "$d/MANIFEST"
  chmod 600 "$d/MANIFEST"
}

_bk_snap() {   # motivo  ->  (con el candado de las copias) imprime la ruta de la copia; 3 = sin cambios
  local why=$1 fp h tmp name='' free i
  : > "$BK_DIR/.t0"                              # hora de esta revision: lo que cambie desde ya se vuelve a mirar
  fp=$(bk_fingerprint)
  [[ $why == auto && $fp == "$(cat "$BK_DIR/.fp" 2>/dev/null)" ]] && { touch -r "$BK_DIR/.t0" "$BK_DIR/.fp"; return 3; }
  free=$(df -Pk "$BK_DIR" 2>/dev/null | awk 'NR == 2 {print $4}')
  if [[ $free =~ ^[0-9]+$ ]] && (( free < 10240 )); then
    err "Disco casi lleno (menos de 10 MB): no se crea la copia."; return 1
  fi
  tmp=$(mktemp -d "$BK_DIR/.stage-XXXXXX") || return 1
  if ! bk_collect "$tmp"; then rm -rf "$tmp"; err "No se pudieron reunir los datos para la copia."; return 1; fi
  h=$(bk_datahash "$tmp")
  if [[ $why == auto && $h == "$(cat "$BK_DIR/.hash" 2>/dev/null)" ]]; then   # solo cambiaron fechas
    echo "$fp" > "$BK_DIR/.fp"; touch -r "$BK_DIR/.t0" "$BK_DIR/.fp"; rm -rf "$tmp"; return 3
  fi
  bk_manifest "$tmp" "$why" "$h"
  for i in 1 2 3; do
    name=$BK_DIR/vpspanel-$(date +%Y%m%d-%H%M%S)-$why.tar.gz
    [[ -e $name ]] || break
    sleep 1
  done
  # se escribe aparte, se comprueba que se pueda leer y recien ahi toma su nombre definitivo
  if tar -czf "$name.part" -C "$tmp" vpspanel-backup 2>/dev/null && tar -tzf "$name.part" >/dev/null 2>&1; then
    chmod 600 "$name.part"
    sync "$name.part" 2>/dev/null
    mv -f "$name.part" "$name"
  else
    rm -f "$name.part"; rm -rf "$tmp"; err "No se pudo escribir la copia (disco lleno?)."; return 1
  fi
  rm -rf "$tmp"
  echo "$h" > "$BK_DIR/.hash"; echo "$fp" > "$BK_DIR/.fp"; touch -r "$BK_DIR/.t0" "$BK_DIR/.fp"
  bk_prune
  printf '%s\n' "$name"
}

bk_snap() {   # [motivo]  ->  crea una copia ("auto": solo si algo cambio). Deja la ruta en BK_LAST
  local why=${1:-manual} out rc
  BK_LAST=''
  [[ $why =~ ^[a-z-]{1,24}$ ]] || why=manual
  [[ -s $NAME_F || -s $USERDB || -s $V2DB ]] || return 0       # panel sin datos: nada que guardar
  mkdir -p "$BK_DIR" && chmod 700 "$BK_DIR" || { err "No se pudo crear $BK_DIR"; return 1; }
  out=$( ( flock -w 30 7 || exit 1; _bk_snap "$why" ) 7>"$BK_DIR/.lock" )
  rc=$?
  (( rc == 3 )) && return 0
  (( rc == 0 )) || return 1
  BK_LAST=${out##*$'\n'}
  logln "copia de seguridad ($why): $BK_LAST"
  return 0
}

bk_prune() {   # quedan las BK_KEEP automaticas y las BK_KEEP_EV de otros motivos mas recientes
  local f na=0 ne=0
  while IFS= read -r f; do
    if [[ $f == *-auto.tar.gz ]]; then na=$(( na + 1 )); (( na > BK_KEEP )) && rm -f -- "$f"
    else ne=$(( ne + 1 )); (( ne > BK_KEEP_EV )) && rm -f -- "$f"; fi
  done < <(bk_files)
  find "$BK_DIR" -maxdepth 1 \( -name '*.part' -o -name '.stage-*' -o -name '.restore-*' \) -mmin +60 \
    -exec rm -rf {} + 2>/dev/null
  return 0
}

bk_changed() {   # 0 si algun dato del panel cambio despues de la ultima revision (.fp): un solo find, sin leer nada
  local f
  local -a x=()
  [[ -s $BK_DIR/.fp ]] || return 0
  for f in "$OVPN_DIR/ca.crt" "$OVPN_DIR/server.key" "$WG_CONF" /etc/shadow; do [[ -e $f ]] && x+=("$f"); done
  # -cnewer: tambien ve lo que se movio, se restauro con su fecha antigua o se borro (cambia su carpeta)
  [[ -n $(find "$BASE" "${x[@]}" ! -name '*.lock' ! -name 'fw.ports' ! -name 'fw.nat' ! -name 'health.list' \
            ! -name 'motor.off*' ! -name '.ram' ! -name '.prep' ! -name '.helpers' ! -name '.netopt*' -cnewer "$BK_DIR/.fp" -print -quit 2>/dev/null) ]]
}
bk_auto() {   # copia automatica silenciosa (solo si algo cambio)
  [[ -z ${NO_AUTOBK:-} && $EUID -eq 0 && -d $BASE ]] || return 0
  bk_changed || return 0
  bk_snap auto >/dev/null 2>&1
  return 0
}

bk_valid() {   # archivo  ->  0 si es una copia valida (formato conocido, rutas seguras); el motivo en MSG
  local f=$1 n sz list re='^vpspanel-backup(/[A-Za-z0-9._@+=,-]+)*/?$'
  MSG=''
  [[ -f $f && -r $f ]] || { MSG="No existe el archivo: $f"; return 1; }
  sz=$(stat -c %s "$f" 2>/dev/null)
  [[ $sz =~ ^[0-9]+$ ]] && (( sz > 0 && sz < 52428800 )) || { MSG="El archivo esta vacio o es demasiado grande."; return 1; }
  list=$(tar -tzf "$f" 2>/dev/null) || { MSG="No es una copia del panel (.tar.gz danado o de otro tipo)."; return 1; }
  while IFS= read -r n; do
    [[ $n =~ $re && $n != *..* ]] || { MSG="La copia tiene rutas no permitidas."; return 1; }
  done <<< "$list"
  # solo archivos normales y carpetas (sin enlaces ni dispositivos) y hasta 100 MB descomprimida
  tar -tvzf "$f" 2>/dev/null | awk '{ t = substr($1, 1, 1); if (t != "-" && t != "d") bad = 1; s += $3 }
                                    END { exit (bad || s > 104857600) }' \
    || { MSG="La copia tiene enlaces, archivos especiales o es demasiado grande."; return 1; }
  grep -qx 'vpspanel-backup/MANIFEST' <<< "$list" || { MSG="La copia no tiene MANIFEST."; return 1; }
  tar -xzOf "$f" vpspanel-backup/MANIFEST 2>/dev/null | grep -qx "format=$BK_FORMAT" \
    || { MSG="El formato de la copia no es compatible con esta version del panel."; return 1; }
  return 0
}

bk_extract() {   # archivo (ya validado)  ->  lo extrae en una carpeta temporal privada: BK_TMP
  local d
  BK_TMP=''
  mkdir -p "$BK_DIR" && chmod 700 "$BK_DIR" || return 1
  BK_TMP=$(mktemp -d "$BK_DIR/.restore-XXXXXX") || return 1
  if tar -xzf "$1" -C "$BK_TMP" --no-same-owner 2>/dev/null && [[ -f $BK_TMP/vpspanel-backup/MANIFEST ]]; then
    d=$BK_TMP/vpspanel-backup/base
    mkdir -p "$d" && touch "$d/users.db" "$d/v2ray.db" "$d/users.exp"
    return 0
  fi
  rm -rf "$BK_TMP"; BK_TMP=''; MSG="No se pudo extraer la copia."
  return 1
}

bk_show() {   # MANIFEST  ->  resumen de la copia
  local m=$1 t k pl='' first=1 l
  t=$(mf_get created "$m"); [[ $t =~ ^[0-9]+$ ]] || t=0
  field "FECHA:" "$(date -d "@$t" '+%d/%m/%Y %H:%M')"
  field "MOTIVO:" "$(mf_get reason "$m")"
  field "VPS:" "$(mf_get name "$m")  $(mf_get ip "$m")"
  field "VERSION:" "$(mf_get panel_version "$m")"
  field "CUENTAS:" "SSH $(mf_get ssh_users "$m")   V2RAY $(mf_get v2_users "$m")"
  for k in $(sed -n 's/^protocols=//p' "$m" | head -1 | tr -cd 'a-z0-9 '); do
    [[ -n ${INST[$k]:-} ]] && pl+="$(proto_label "$k") "
  done
  [[ -n $pl ]] || pl='ninguno'
  while IFS= read -r l; do
    if (( first )); then field "PROTOCOLOS:" "$l"; first=0; else printf ' %*s %s%s%s\n' "$FW" '' "$WHT" "$l" "$RST"; fi
  done < <(fold -s -w 38 <<< "$pl")
}

bk_cfg_fp() {   # huella de la configuracion (sin las bases de cuentas): si cambia al restaurar, se aplica
  local f
  {
    while IFS= read -r -d '' f; do
      f=${f#./}
      [[ $f =~ $BK_SKIP || $f =~ $BK_DBS ]] && continue
      printf '%s %s\n' "$f" "$(cat "$BASE/$f" 2>/dev/null | sha256sum | cut -c1-16)"
    done < <(cd "$BASE" && find . -type f -print0 2>/dev/null | LC_ALL=C sort -z)
    cat "$OVPN_DIR/ca.crt" "$OVPN_DIR/server.key" "$WG_CONF" 2>/dev/null | sha256sum
  } | sha256sum | cut -d' ' -f1
}

# Aplica una copia extraida. Configuracion: la de la copia. Cuentas: las de la copia (se crean las
# que faltan, con su contrasena, vencimiento y limite) + las actuales que no estan en ella. Nunca
# toca cuentas del sistema ni root. Luego aplica puertos, llaves y cuentas a lo que este instalado.
bk_apply() {   # carpeta_extraida  ->  RST_N (cuentas SSH restauradas) y RST_BAD (no restauradas)
  local w=$1 s=$1/vpspanel-backup f u p e l h a b k fp0 fp1 ban0 ban1 vw='' leg0
  local -A BH=()
  RST_N=0; RST_BAD=0
  fp0=$(bk_cfg_fp); ban0=$(cat "$BANNER" 2>/dev/null | sha256sum); leg0=$(leg_on && echo si)
  if veil_installed; then                        # la copia trae otra ventana VEIL: se cierra la de ahora
    vw=$(veil_win); a=$(sed -n 's/^PORTS=//p' "$s/base/veil/veil.conf" 2>/dev/null | head -n1)
    if [[ -n $a && $a != "$vw" ]]; then /usr/local/bin/vps-veil-fw down; veil_fw_close "$vw"; fi
  fi
  # 1) configuracion de $BASE (las bases de cuentas y las secuencias se unen despues)
  while IFS= read -r -d '' f; do
    f=${f#./}
    [[ $f =~ $BK_SKIP || $f =~ $BK_DBS ]] && continue
    [[ $f == */* ]] && mkdir -p "$BASE/${f%/*}"
    cp -p -- "$s/base/$f" "$BASE/$f.tmp" && mv -f -- "$BASE/$f.tmp" "$BASE/$f"
  done < <(cd "$s/base" && find . -type f -print0 2>/dev/null)
  [[ -d $BASE/wireguard ]] && chmod 700 "$BASE/wireguard"
  # 2) cuentas SSH de la copia
  if [[ -s $s/extra/shadow ]]; then
    while IFS=: read -r u h; do [[ $u =~ ^[a-z_][a-z0-9_-]*$ && -n $h ]] && BH[$u]=$h; done < "$s/extra/shadow"
  fi
  : > "$w/acc.ssh"
  while IFS='|' read -r u p e l || [[ -n $u ]]; do
    [[ -n $u ]] || continue
    if ! [[ $u =~ ^[a-z_][a-z0-9_-]{0,31}$ && $e =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && ${l:-1} =~ ^[0-9]+$ ]]; then
      RST_BAD=$(( RST_BAD + 1 )); continue
    fi
    acct_make "$u" "$p" "$e" "${BH[$u]:-}"
    case $? in
      0) printf '%s|%s|%s|%s\n' "$u" "$p" "$e" "${l:-1}" >> "$w/acc.ssh"; RST_N=$(( RST_N + 1 )) ;;
      2) warn "$u existe y no es una cuenta del panel: no se toca."; RST_BAD=$(( RST_BAD + 1 )) ;;
      *) warn "No se pudo crear la cuenta $u."; RST_BAD=$(( RST_BAD + 1 )) ;;
    esac
  done < "$s/base/users.db"
  v2_sync                                        # cuentas V2Ray creadas fuera del panel: tambien son "las actuales"
  # 3) bases de cuentas: las de la copia + las actuales que no estan en ella
  db_filter "$USERDB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$w/acc.ssh" - \
    || { err "No se pudo escribir users.db"; return 1; }
  awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } ($1 in a) && $2 ~ /^[0-9]+$/' "$w/acc.ssh" "$s/base/users.exp" > "$w/acc.px"
  db_filter "$PX_DB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } FILENAME == ARGV[2] { print; next } !($1 in a)' \
    "$w/acc.ssh" "$w/acc.px" -
  awk -F'|' 'NF >= 3 && $1 ~ /^[a-z_][a-z0-9_-]*$/ && $2 ~ /^[0-9a-fA-F-]+$/ && $3 ~ /^([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]|-)$/' \
    "$s/base/v2ray.db" > "$w/acc.v2"
  db_filter "$V2DB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$w/acc.v2" - \
    || { err "No se pudo escribir v2ray.db"; return 1; }
  for f in legendario.db vencidas; do           # nombres sueltos: los de la copia + los de ahora, si la cuenta existe
    cat "$s/base/$f" "$BASE/$f" 2>/dev/null |
      awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } ($0 in a) && !v[$0]++' "$USERDB" - > "$w/nombres"
    if [[ -s $w/nombres ]]; then install -m 600 "$w/nombres" "$BASE/$f"; fi
  done
  for f in quick.seq test.seq; do               # las secuencias nunca retroceden (no se repiten nombres)
    a=$(cat "$BASE/$f" 2>/dev/null); b=$(cat "$s/base/$f" 2>/dev/null)
    [[ $a =~ ^[0-9]+$ ]] || a=0; [[ $b =~ ^[0-9]+$ ]] || b=0
    (( 10#$b > 10#$a )) && printf '%s\n' "$(( 10#$b ))" > "$BASE/$f"
  done
  # 4) llaves de OpenVPN y WireGuard: los archivos que ya tienen los clientes siguen sirviendo
  if [[ -s $s/extra/openvpn/ca.crt && -s $s/extra/openvpn/server.key ]]; then
    mkdir -p "$OVPN_DIR" && chmod 700 "$OVPN_DIR"
    for f in ca.crt ca.key ca.srl server.crt server.key; do
      [[ -f $s/extra/openvpn/$f ]] && install -m 600 "$s/extra/openvpn/$f" "$OVPN_DIR/$f"
    done
    chmod 644 "$OVPN_DIR/ca.crt" "$OVPN_DIR/server.crt" 2>/dev/null
  fi
  if [[ -s $s/extra/wireguard/wg0.conf ]]; then
    if [[ -f $WG_CONF ]]; then
      install -m 600 "$s/extra/wireguard/wg0.conf" "$WG_CONF.tmp" && mv -f "$WG_CONF.tmp" "$WG_CONF"
    else                                        # WireGuard sin instalar: lo recupera al instalarlo
      mkdir -p "$BASE/wireguard" && chmod 700 "$BASE/wireguard"
      install -m 600 "$s/extra/wireguard/wg0.conf" "$BASE/wireguard/wg0.conf.bak"
    fi
  fi
  # 5) lo instalado toma los puertos, banner, llaves y cuentas restaurados (sin arrancar lo detenido)
  load_ports
  fp1=$(bk_cfg_fp); ban1=$(cat "$BANNER" 2>/dev/null | sha256sum)
  if [[ -f $BASE/.prep ]]; then
    [[ -f $V2CFG ]] && v2_write_config
    if [[ $fp0 != "$fp1" ]]; then
      info "Aplicando la configuracion a los servicios..."
      [[ $ban0 != "$ban1" ]] && cfg_ssh
      if [[ -z $leg0 ]] && leg_on; then netopt_apply quiet; cfg_ssh; fi      # la copia trae el VPS preparado para el usuario legendario
      for k in dropbear ws socks wsepro squid ssl v2ray badvpn openvpn ovpnudp wireguard slowdns udp psiphon hcr; do apply_proto "$k"; done
      if veil_installed; then                    # el disfraz VEIL toma la clave y la ventana de la copia
        [[ $(veil_win) == "$vw" ]] || veil_fw_open "$(veil_win)"
        veil_fallback_sync; veil_client; svc_restart "$VEIL_UNIT"
      fi
    elif [[ -f $V2CFG ]] && v2_test; then
      systemctl try-restart v2ray >/dev/null 2>&1
    fi
    fw_sync
  fi
  return 0
}

bk_restore() {   # archivo [si]  ->  restaura una copia (pide confirmacion salvo "si"); 3 = cancelado
  local f=$1 yes=${2:-} c='' rc
  bk_valid "$f" || { err "$MSG"; return 1; }
  bk_extract "$f" || { err "$MSG"; return 1; }
  bk_show "$BK_TMP/vpspanel-backup/MANIFEST"
  line_dash
  info "Vuelven las cuentas de la copia (clave, vencimiento"
  info "y limite); las actuales que no esten se conservan."
  info "Antes se guarda el estado actual para deshacerlo."
  if [[ $yes != si ]]; then
    menu_end
    rd "ESCRIBE SI PARA RESTAURAR: " c
    [[ $c == SI ]] || { rm -rf "$BK_TMP"; return 3; }
  fi
  log_use copias "Restaurar ${f##*/}"
  if ! bk_snap antes-de-restaurar; then
    rm -rf "$BK_TMP"; err "No se pudo guardar el estado actual: no se restauro nada."; return 1
  fi
  [[ -n $BK_LAST ]] && ok "Estado actual guardado en ${BK_LAST##*/}"
  bk_apply "$BK_TMP"; rc=$?
  rm -rf "$BK_TMP"
  if (( rc != 0 )); then err "La restauracion no termino."; info "Estado anterior: ${BK_LAST:-$BK_DIR}"; return 1; fi
  ok "Copia restaurada: $RST_N cuentas SSH recuperadas."
  info "Total en el panel: $(grep -c '^[^|]' "$USERDB") SSH y $(grep -c '^[^|]' "$V2DB") V2Ray."
  (( RST_BAD )) && warn "$RST_BAD cuentas no se restauraron (detalle arriba)."
  bk_auto
  return 0
}

bk_pick() {   # lista las copias guardadas y deja la elegida en PICK; 3 = volver
  local f t i=0 sel m num=$'N\xc2\xb0'
  local -a L=()
  PICK=''
  mapfile -t L < <(bk_files | head -n 20)
  (( ${#L[@]} )) || { warn "Todavia no hay copias guardadas."; return 1; }
  m=$(mktemp)
  printf '%s  %s %-17s%-21s%5s%5s%s\n' "$LYE" "$num" FECHA MOTIVO SSH V2R "$RST"
  line_dash
  for f in "${L[@]}"; do
    i=$(( i + 1 ))
    tar -xzOf "$f" vpspanel-backup/MANIFEST > "$m" 2>/dev/null
    t=$(mf_get created "$m"); [[ $t =~ ^[0-9]+$ ]] || t=0
    printf '%s%3d)%s %s%-17s%s%-21s%s%5s%5s%s\n' "$GRN" "$i" "$RST" "$WHT" "$(date -d "@$t" '+%d/%m/%Y %H:%M')" \
      "$GRY" "$(mf_get reason "$m" | cut -c1-20)" "$GRN" "$(mf_get ssh_users "$m")" "$(mf_get v2_users "$m")" "$RST"
  done
  rm -f "$m"
  menu_end
  rd "NUMERO DE LA COPIA: " sel || return 3
  sel=${sel//[[:space:]]/}
  [[ $sel =~ ^[0-9]+$ ]] || return 3
  sel=$(( 10#$sel ))
  (( sel >= 1 && sel <= ${#L[@]} )) || return 3
  PICK=${L[sel-1]}
}

bk_summary() {   # cabecera de COPIAS DE SEGURIDAD
  local f n m t
  n=$(bk_files | wc -l)
  field "CARPETA:" "$BK_DIR"
  field "COPIAS:" "$n guardadas (se crean solas cuando algo cambia)"
  f=$(bk_files | head -1)
  if [[ -n $f ]]; then
    m=$(mktemp); tar -xzOf "$f" vpspanel-backup/MANIFEST > "$m" 2>/dev/null
    t=$(mf_get created "$m"); [[ $t =~ ^[0-9]+$ ]] || t=0
    field "ULTIMA:" "$(date -d "@$t" '+%d/%m/%Y %H:%M')  SSH $(mf_get ssh_users "$m")  V2RAY $(mf_get v2_users "$m")"
    rm -f "$m"
  fi
}

menu_backup() {
  local o path='' rc
  while :; do
    sub_header "COPIAS DE SEGURIDAD"
    bk_summary
    line_eq
    item 1 "CREAR UNA COPIA AHORA"
    item 2 "RESTAURAR UNA COPIA GUARDADA" "$GRN"
    item 3 "RESTAURAR DESDE UN ARCHIVO (OTRO VPS)"
    line_dash
    item 4 "VOLVER A LA VERSION ANTERIOR DEL PANEL"
    menu_end
    ask o || return
    case $o in
      1) sub_header "CREAR UNA COPIA"
         if bk_snap manual && [[ -n $BK_LAST ]]; then
           ok "Copia creada: $BK_LAST"
           info "Descargala por SFTP para guardarla fuera del VPS."
         else
           err "No se pudo crear la copia."
         fi ;;
      2) sub_header "RESTAURAR UNA COPIA"
         bk_pick || { rc=$?; (( rc == 3 )) && continue; pause; continue; }
         sub_header "RESTAURAR UNA COPIA"
         bk_restore "$PICK"; [[ $? == 3 ]] && continue ;;
      3) sub_header "RESTAURAR DESDE UN ARCHIVO"
         echo " Sube el archivo .tar.gz al VPS (SFTP) y escribe su ruta,"
         echo " por ejemplo: /root/vpspanel-20261114-031500-manual.tar.gz"
         menu_end
         rd "RUTA DEL ARCHIVO: " path || continue
         [[ -n $path && $path != 0 ]] || continue
         sub_header "RESTAURAR DESDE UN ARCHIVO"
         bk_restore "$path"; [[ $? == 3 ]] && continue ;;
      4) sub_header "VERSION ANTERIOR DEL PANEL"
         panel_rollback; rc=$?
         (( rc == 3 )) && continue
         if (( rc == 0 )); then pause; exec "$PANEL_BIN"; fi ;;
      0) return ;;
      *) continue ;;
    esac
    pause
  done
}

# ---- Al abrir el panel: recuperacion tras reinstalar y revision de la base de cuentas ------
data_recover() {   # panel sin datos (instalado de nuevo) y con copias: recupera la ultima valida
  local f=''
  REC_MAN=''
  [[ -s $NAME_F || -s $USERDB || -s $V2DB ]] && return 1          # el panel ya tiene datos
  [[ -d $BK_DIR ]] || return 1
  while IFS= read -r f; do bk_valid "$f" && break; f=''; done < <(bk_files)
  [[ -n $f ]] || return 1
  bk_extract "$f" || return 1
  log_use copias "Recuperacion automatica desde ${f##*/}"
  info "Copia de seguridad encontrada: recuperando datos..."
  if ! bk_apply "$BK_TMP"; then
    rm -rf "$BK_TMP"; err "No se pudo recuperar ${f##*/}"; return 1
  fi
  REC_MAN=$(mktemp)
  cp "$BK_TMP/vpspanel-backup/MANIFEST" "$REC_MAN"
  rm -rf "$BK_TMP"
  ok "Recuperadas $RST_N cuentas SSH y $(grep -c '^[^|]' "$V2DB") V2Ray."
  info "Copia: ${f##*/}"
  logln "recuperacion automatica: ${f##*/} ($RST_N cuentas SSH)"
  return 0
}

reinstall_protos() {   # claves...  ->  instala esos protocolos con los puertos y llaves recuperados
  local k n=0 HCR_AUTO=1
  local -a bad=()
  ensure_base || return 1
  [[ -s $BASE/slowdns/ns ]] && SLOWDNS_NS=$(head -n1 "$BASE/slowdns/ns")   # sin volver a preguntar el NS
  for k in dropbear ssl badvpn ws socks wsepro squid v2ray udp slowdns openvpn ovpnudp wireguard psiphon hcr; do
    [[ " $* " == *" $k "* ]] || continue
    n=$(( n + 1 ))
    printf '\n %s[%d/%d]%s %s%s%s\n' "$YEL" "$n" "$#" "$RST" "$WHT" "$(proto_label "$k")" "$RST"
    "${INST[$k]}" || bad+=("$(proto_label "$k")")
  done
  fw_sync
  echo
  if (( ${#bad[@]} )); then warn "Con fallos: ${bad[*]}"; info "Reparalos en PREPARACION DEL SISTEMA."
  else ok "Protocolos instalados con la configuracion recuperada"; fi
}

bk_last_valid() {   # imprime la copia mas reciente si es valida
  local f; f=$(bk_files | head -1)
  [[ -n $f ]] && bk_valid "$f" && echo "$f"
}
data_check() {   # base de cuentas y cuentas del sistema en orden; si no, ofrece repararlo
  local f='' u p e l t c='' now today tmp
  local -a lost=() gone=() glines=()
  local -A SYS=() PXT=() BH=()
  printf -v now '%(%s)T' -1; today=$(TZ=UTC0 printf '%(%F)T' -1)
  while IFS=: read -r u _; do SYS[$u]=1; done < <(getent passwd)
  # a) users.db quedo vacia, pero siguen en el servidor cuentas del panel que estan en la ultima copia
  if ! grep -q '^[^|]' "$USERDB" 2>/dev/null && f=$(bk_last_valid); then
    while IFS='|' read -r u p e l; do
      [[ $u =~ ^[a-z_][a-z0-9_-]{0,31}$ && -n ${SYS[$u]:-} ]] && panel_acct "$u" && lost+=("$u")
    done < <(tar -xzOf "$f" vpspanel-backup/base/users.db 2>/dev/null)
  fi
  # b) cuentas vigentes de users.db que no existen en el sistema (sistema reinstalado o borradas a mano)
  if [[ -s $PX_DB ]]; then while IFS='|' read -r u t; do PXT[$u]=$t; done < "$PX_DB"; fi
  while IFS='|' read -r u p e l || [[ -n $u ]]; do
    [[ $u =~ ^[a-z_][a-z0-9_-]{0,31}$ && $e =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && -z ${SYS[$u]:-} ]] || continue
    [[ $e > $today ]] || continue                                  # vencida: vps-cleanup la quita sola
    t=${PXT[$u]:-}; [[ $t =~ ^[0-9]+$ ]] && (( t <= now )) && continue   # prueba ya vencida
    gone+=("$u"); glines+=("$u|$p|$e")
  done < "$USERDB"
  (( ${#lost[@]} + ${#gone[@]} )) || return 0
  cls
  title "REVISION DE CUENTAS" "$YEL"
  if (( ${#lost[@]} )); then
    warn "La lista de cuentas del panel esta vacia, pero"
    warn "${#lost[@]} cuentas siguen en el servidor. Se pueden"
    warn "recuperar desde la ultima copia:"
    names_grid 9 "${lost[@]}"
    echo " Con 0 se omite: se vuelve a preguntar al abrir el panel."
    menu_end OMITIR
    rd "RECUPERAR LA LISTA DESDE LA COPIA? (S/n): " c
    if [[ $c != [nN0]* ]]; then
      tmp=$(mktemp)
      tar -xzOf "$f" vpspanel-backup/base/users.db 2>/dev/null |
        awk -F'|' -v list="|$(IFS='|'; printf '%s' "${lost[*]}")|" 'index(list, "|" $1 "|") > 0' > "$tmp"
      db_filter "$USERDB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$tmp" -
      tar -xzOf "$f" vpspanel-backup/base/users.exp 2>/dev/null |
        awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } ($1 in a)' "$tmp" - > "$tmp.px"
      db_filter "$PX_DB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$tmp.px" -
      rm -f "$tmp" "$tmp.px"
      ok "Lista recuperada: $(grep -c '^[^|]' "$USERDB") cuentas"
    fi
    echo
  fi
  if (( ${#gone[@]} )); then
    warn "${#gone[@]} cuentas del panel no existen en el servidor"
    warn "(sistema reinstalado o borradas fuera del panel):"
    names_grid 9 "${gone[@]}"
    echo " S = volver a crearlas (misma contrasena, vencimiento y limite)"
    echo " N = quitarlas de la lista del panel"
    echo " Con 0 se omite: se vuelve a preguntar al abrir el panel."
    menu_end OMITIR
    rd "VOLVER A CREARLAS? (S/n): " c
    if [[ $c == 0 ]]; then
      :                                              # omitir: no se cambia nada
    elif [[ $c == [nN]* ]]; then
      t=$(IFS='|'; printf '%s' "${gone[*]}")
      db_filter "$USERDB" awk -F'|' -v list="|$t|" 'index(list, "|" $1 "|") == 0'
      [[ -s $PX_DB ]] && db_filter "$PX_DB" awk -F'|' -v list="|$t|" 'index(list, "|" $1 "|") == 0'
      ok "${#gone[@]} cuentas quitadas de la lista"
    else
      [[ -n $f ]] || f=$(bk_last_valid) || f=''
      if [[ -n $f ]]; then   # hash de la ultima copia: la contrasena queda identica a la original
        while IFS=: read -r u t; do [[ -n $u && -n $t ]] && BH[$u]=$t; done < <(tar -xzOf "$f" vpspanel-backup/extra/shadow 2>/dev/null)
      fi
      c=0
      for t in "${glines[@]}"; do
        IFS='|' read -r u p e <<< "$t"
        if acct_make "$u" "$p" "$e" "${BH[$u]:-}"; then c=$(( c + 1 )); else warn "No se pudo crear $u"; fi
      done
      ok "$c cuentas creadas de nuevo"
    fi
  fi
  pause
}

data_startup() {   # al abrir el panel: recuperacion tras reinstalar o revision de la base de cuentas
  local o='' k pl=''
  if data_recover; then
    if [[ -t 0 && -t 1 ]]; then
      cls
      title "RECUPERACION AUTOMATICA" "$GRN"
      echo " El panel estaba sin datos y habia una copia de seguridad: se"
      echo " recuperaron los usuarios (con su contrasena, vencimiento y"
      echo " limite), los puertos, el nombre, las llaves y los clientes."
      echo
      bk_show "$REC_MAN"
      for k in $(sed -n 's/^protocols=//p' "$REC_MAN" | head -1 | tr -cd 'a-z0-9 '); do
        [[ -n ${INST[$k]:-} ]] || continue
        { proto_installed "$k" && is_on "$k"; } || pl+="$k "       # V2Ray y Squid: al desinstalar el panel quedan, pero detenidos
      done
      line_eq
      if [[ -n $pl ]]; then
        echo " Los protocolos que tenia el panel no estan instalados ahora."
        item 1 "INSTALARLOS CON LA MISMA CONFIGURACION" "$GRN"
        item 0 "CONTINUAR SIN INSTALAR"
        line_eq
        ask o && [[ $o == 1 ]] && { reinstall_protos $pl; pause; }
      else
        pause
      fi
    fi
    rm -f "$REC_MAN"
    return 0
  fi
  [[ -t 0 && -t 1 ]] && data_check
  return 0
}

# ------------------------------ Actualizar el panel -------------------
# Descarga el instalador nuevo (solo https) o lo toma de un archivo del VPS, comprueba que sea un
# script valido (no una pagina web, sintaxis correcta, carga sin errores), guarda una copia de los
# datos y la version actual (vps-rollback), lo instala de una sola vez y abre la version nueva, que
# reinstala sus herramientas sola. Usuarios, cuentas y configuracion no se tocan.
ver_of() { sed -n 's/^VERSION=\([0-9][0-9.]*\).*/\1/p' "$1" 2>/dev/null | head -1; }
ver_lt() { [[ $1 != "$2" && $(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1) == "$1" ]]; }   # a < b

script_save() {   # [archivo]  ->  guarda esa version del panel para poder volver a ella (vps-rollback)
  local src=${1:-$PANEL_BIN} v dst
  [[ -s $src ]] || return 0
  mkdir -p "$SCRIPT_BK" && chmod 700 "$BK_DIR" "$SCRIPT_BK" || return 1
  v=$(ver_of "$src")
  dst=$SCRIPT_BK/vpspanel-${v:-x}-$(sha256sum "$src" | cut -c1-12).sh
  if [[ -f $dst ]]; then touch "$dst"
  else cp -- "$src" "$dst.tmp" && chmod 600 "$dst.tmp" && mv -f "$dst.tmp" "$dst" || return 1; fi
  ls -1t "$SCRIPT_BK"/vpspanel-*.sh 2>/dev/null | tail -n +6 | xargs -r rm -f --   # se guardan las 5 ultimas
  return 0
}

upd_fetch() {   # enlace|ruta destino
  local src=$1 dst=$2
  case $src in
    https://*)
      run "Descargando el instalador" curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 \
        --retry 2 --connect-timeout 15 --max-time 180 --max-filesize 10485760 -o "$dst" "$src" ;;
    http://*)
      err "El enlace debe ser https://"; info "Una descarga http sin cifrar se puede alterar."; return 1 ;;
    *)
      [[ -f $src ]] || { err "No es un enlace https:// ni un archivo de este VPS: $src"; return 1; }
      cp -- "$src" "$dst" ;;
  esac
}

upd_check() {   # archivo [quick]  ->  0 si es un instalador valido; version en NEWV, motivo en MSG
                # quick: sin la carga de prueba (la revision silenciosa nunca ejecuta lo descargado)
  local f=$1 out
  NEWV=''; MSG=''
  [[ -s $f ]] || { MSG="El archivo descargado esta vacio."; return 1; }
  if head -c 4096 "$f" | grep -qiE '<!doctype html|<html|<head>'; then
    MSG="El enlace abre una pagina web, no el script. Usa el enlace directo (RAW) del archivo."; return 1
  fi
  head -n1 "$f" | grep -qE '^#!.*(bash|sh)' || { MSG="El archivo no es un script de bash (no empieza con #!)."; return 1; }
  if ! out=$(bash -n "$f" 2>&1); then MSG="El script tiene errores de sintaxis: $(head -n2 <<< "$out")"; return 1; fi
  NEWV=$(ver_of "$f")
  if [[ ${2:-} != quick ]] && grep -q 'VPSPANEL_SOURCE_ONLY' "$f"; then   # carga de prueba: define todo sin abrir el menu
    if ! out=$(cd / && VPSPANEL_SOURCE_ONLY=1 timeout 30 bash -c 'source "$1"' _ "$f" 2>&1 </dev/null); then
      MSG="El script nuevo falla al cargar: $(tail -n2 <<< "$out")"; return 1
    fi
  fi
  return 0
}

upd_default() {   # enlace por defecto: el ultimo con el que se actualizo, o el del panel (UPDATE_URL)
  local d
  d=$(head -n1 "$BASE/update.url" 2>/dev/null)
  printf '%s' "${d:-$UPDATE_URL}"
}

# ---- Aviso de version nueva ("ACTUALIZACION DISPONIBLE >>>" en el menu principal) -------------
# upd_refresh revisa en segundo plano el mismo enlace que usa ACTUALIZAR PANEL, como mucho una vez
# cada UPD_EVERY segundos, y upd_probe deja en $UPD_AVAIL el SHA256 y la version de lo publicado.
# upd_pending compara eso con lo instalado sin usar la red, asi dibujar el menu nunca se demora.
# La revision solo descarga y comprueba el archivo (sintaxis y que sea VPS PANEL): no ejecuta nada
# de lo descargado. Una version menor, un archivo roto o ajeno a VPS PANEL no se ofrecen.
upd_probe() {   # sin pantalla ni cambios en el panel: guarda "sha256 version" de lo publicado
  local url tmp sum
  url=$(upd_default)
  [[ $url == https://* ]] || return 1                          # solo se vigila un enlace https
  mkdir -p "$UPD_DIR" 2>/dev/null && chmod 700 "$UPD_DIR" 2>/dev/null || return 1
  tmp=$(mktemp "$UPD_DIR/probe-XXXXXX") || return 1
  if curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 --connect-timeout 5 \
       --max-time 25 --max-filesize 10485760 -o "$tmp" "$url" 2>/dev/null; then
    if upd_check "$tmp" quick && grep -q 'VPSPANEL_ACTIVE' "$tmp"; then
      sum=$(sha256sum "$tmp" | cut -d' ' -f1)
      printf '%s %s\n' "$sum" "${NEWV:--}" > "$UPD_AVAIL.tmp" && mv -f "$UPD_AVAIL.tmp" "$UPD_AVAIL"
    else
      rm -f "$UPD_AVAIL"                                       # lo publicado no sirve: no se ofrece
    fi
  fi                                                           # sin internet: queda el ultimo resultado
  rm -f "$tmp"
  return 0
}

upd_due() {   # 0 si la ultima revision tiene mas de UPD_EVERY segundos (o no hay ninguna)
  local t='' now
  { read -r t < "$UPD_STAMP"; } 2>/dev/null
  [[ $t =~ ^[0-9]+$ ]] || return 0
  printf -v now '%(%s)T' -1
  (( now < t || now - t >= UPD_EVERY ))
}

upd_refresh() {   # [wait]  ->  si toca, revisa GitHub en segundo plano; "wait" (primera pantalla) espera
  local i                 # hasta 1 s, y solo si aun no hay ningun resultado guardado
  upd_due || return 0
  mkdir -p "$UPD_DIR" 2>/dev/null && chmod 700 "$UPD_DIR" 2>/dev/null || return 0
  printf '%(%s)T\n' -1 > "$UPD_STAMP"                         # se anota ya: no se lanza otra revision encima
  ( upd_probe ) >/dev/null 2>&1 </dev/null &
  UPD_PID=$!
  if [[ ${1:-} == wait && ! -s $UPD_AVAIL ]]; then
    for (( i = 0; i < 10; i++ )); do kill -0 "$UPD_PID" 2>/dev/null || break; sleep 0.1; done
  fi
  return 0
}

upd_pending() {   # 0 si lo publicado en GitHub es distinto de lo instalado (lee lo guardado: sin red)
  local rsum='' rver='' csum='' cur='' f=$RUN_DIR/bin.sum
  [[ -s $UPD_AVAIL ]] && read -r rsum rver < "$UPD_AVAIL"
  [[ $rsum =~ ^[0-9a-f]{64}$ ]] || return 1
  # huella y version de lo instalado: se calculan una vez y se guardan con la misma fecha que el archivo
  if [[ -s $f && ! $f -nt $PANEL_BIN && ! $f -ot $PANEL_BIN ]]; then read -r csum cur < "$f"
  elif [[ -f $PANEL_BIN ]] && run_dir; then
    touch -r "$PANEL_BIN" "$f.$$" 2>/dev/null
    csum=$(sha256sum "$PANEL_BIN" 2>/dev/null | cut -d' ' -f1); cur=$(ver_of "$PANEL_BIN")
    { printf '%s %s\n' "$csum" "$cur" > "$f.tmp$$" && touch -r "$f.$$" "$f.tmp$$" && mv -f "$f.tmp$$" "$f"; } 2>/dev/null
    rm -f "$f.$$" "$f.tmp$$"
  fi
  [[ -n $csum && $csum != "$rsum" ]] || return 1               # igual a lo instalado (o no hay panel instalado)
  if [[ $rver =~ ^[0-9][0-9.]*$ && $cur =~ ^[0-9][0-9.]*$ ]] && ver_lt "$rver" "$cur"; then
    return 1                                                   # lo publicado es una version anterior
  fi
  return 0
}

# Lo que se pega en ACTUALIZAR PANEL: el enlace solo, el comando de instalacion completo
# (curl ... https://... -o ... && ...), el enlace de la pagina de GitHub (/blob/, se pasa a RAW)
# o la ruta de un archivo del VPS. Devuelve el enlace https o la ruta, sin espacios ni comillas.
upd_src() {
  local s=$1 re="(https?://[^[:space:]\"'\`;|<>()]+)"
  s="${s#"${s%%[![:space:]]*}"}"; s="${s%"${s##*[![:space:]]}"}"
  if [[ $s =~ $re ]]; then
    s=${BASH_REMATCH[1]}; s=${s%%&&*}             # "enlace&&chmod ..." pegado sin espacios
    if [[ $s =~ ^https://github\.com/([^/]+)/([^/]+)/blob/(.+)$ ]]; then
      s="https://raw.githubusercontent.com/${BASH_REMATCH[1]}/${BASH_REMATCH[2]}/${BASH_REMATCH[3]}"
    fi
  else
    s=${s#[\"\']}; s=${s%[\"\']}
  fi
  printf '%s' "$s"
}

panel_update() {   # [enlace|archivo] [si]  ->  0 = actualizado (falta abrir la version nueva); 3 = cancelado
                   # si: sin la pregunta "ACTUALIZAR AHORA?" (lo usa ACTUALIZACION DISPONIBLE: pulsarla ya es el si)
  local src=${1:-} yes=${2:-} def tmp c='' sum need='' cur raw
  cur=$(ver_of "$PANEL_BIN"); cur=${cur:-$VERSION}    # la instalada (otra sesion pudo actualizar ya)
  def=$(upd_default)
  if [[ -z $src ]]; then
    field "VERSION:" "$cur (instalada)"
    echo
    if [[ -n $def ]]; then
      printf ' %sENLACE DE ACTUALIZACION:%s\n %s%s%s\n\n' "$BLU" "$RST" "$GRN" "$def" "$RST"
      echo " Presiona ENTER para actualizar desde ese enlace, o pega"
      echo " otro enlace (tambien sirve el comando de instalacion)."
    else
      echo " Pega el enlace RAW del instalador nuevo (https://...), el"
      echo " comando de instalacion completo o la ruta de un archivo."
    fi
    echo " Usuarios y configuracion se conservan; antes se guarda una"
    echo " copia de todo."
    menu_end
    rd "ENLACE: " raw || return 3
    src=$(upd_src "$raw")
    [[ -z $src ]] && src=$def
    [[ -n $src && $src != 0 ]] || return 3
    [[ -n $raw && $src != "$raw" ]] && info "Enlace: $src"
  else
    src=$(upd_src "$src")
    [[ $yes == si ]] && field "ACTUAL:" "version $cur"
  fi
  log_use actualizacion "Actualizar desde $src"
  tmp=$(mktemp) || return 1
  if ! upd_fetch "$src" "$tmp"; then rm -f "$tmp"; return 1; fi
  if ! upd_check "$tmp"; then err "$MSG"; logln "rechazado: $MSG"; rm -f "$tmp"; return 1; fi
  sum=$(sha256sum "$tmp" | cut -d' ' -f1)
  field "NUEVA:" "version ${NEWV:-desconocida}"
  printf ' %sSHA256:%s\n %s%s%s\n' "$BLU" "$RST" "$GRY" "$sum" "$RST"   # para compararlo con el publicado
  if cmp -s "$tmp" "$PANEL_BIN"; then
    rm -f "$tmp"; ok "Ya tienes instalada esta misma version."
    [[ $src == https://raw.githubusercontent.com/* ]] && info "Si recien la subiste, espera 5 min (cache)."
    return 2
  fi
  if ! grep -q 'VPSPANEL_ACTIVE' "$tmp"; then warn "El archivo no parece ser VPS PANEL."; need=1
  elif [[ -z $NEWV ]]; then warn "No se pudo leer la version del archivo nuevo."; need=1
  elif ver_lt "$NEWV" "$cur"; then warn "Es una version ANTERIOR a la instalada ($cur)."; need=1
  elif [[ $NEWV == "$cur" ]]; then info "Misma version ($cur) con cambios: se reinstala."
  fi
  if [[ -n $need ]]; then
    if [[ ! -t 0 ]]; then rm -f "$tmp"; err "Sin confirmacion no se instala (usa el menu)."; return 1; fi
    menu_end
    rd "ESCRIBE SI PARA INSTALARLA DE TODOS MODOS: " c
    [[ $c == SI ]] || { rm -f "$tmp"; return 3; }
  elif [[ -t 0 && $yes != si ]]; then
    menu_end
    rd "ACTUALIZAR AHORA? (S/n): " c
    [[ $c == [nN0]* ]] && { rm -f "$tmp"; return 3; }
  fi
  # 1) copia de los datos y de la version actual: sin ellas no se actualiza
  if ! bk_snap antes-de-actualizar; then rm -f "$tmp"; err "No se pudo crear la copia de seguridad: no se actualiza."; return 1; fi
  [[ -n $BK_LAST ]] && ok "Copia de seguridad: ${BK_LAST##*/}"
  if ! script_save "$PANEL_BIN"; then rm -f "$tmp"; err "No se pudo guardar la version actual: no se actualiza."; return 1; fi
  install_rollback 2>/dev/null
  # 2) se instala de una sola vez (esta sesion sigue con la version anterior hasta reabrir)
  if ! { install -m 755 "$tmp" "$PANEL_BIN.new" && mv -f "$PANEL_BIN.new" "$PANEL_BIN"; }; then
    rm -f "$PANEL_BIN.new" "$tmp"; err "No se pudo instalar la version nueva (sigue la anterior)."; return 1
  fi
  rm -f "$tmp"
  [[ $src == https://* ]] && printf '%s\n' "$src" > "$BASE/update.url"
  logln "actualizado: $cur -> ${NEWV:-?} (sha256 $sum) desde $src"
  ok "Panel actualizado: $cur -> ${NEWV:-?}"
  info "Si algo falla: vps-rollback vuelve a la anterior."
  return 0
}

panel_rollback() {   # vuelve a la version anterior del panel (vps-rollback); 3 = cancelado
  local c=''
  [[ -x /usr/local/bin/vps-rollback ]] || install_rollback
  /usr/local/bin/vps-rollback --list
  echo
  info "Usuarios y configuracion no cambian."
  menu_end "VOLVER AL MENU"
  rd "VOLVER A LA VERSION ANTERIOR? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  /usr/local/bin/vps-rollback
}

# ------------------------- Registro del VPS ---------------------------
name_check() {   # nombre -> 0 si sirve; si no, deja el motivo en MSG
  local t=$1 re='^[A-Za-z0-9._ -]+$'
  if [[ -z $t ]]; then MSG="Escribe un nombre."; return 1; fi
  if ! [[ $t =~ $re ]]; then MSG="Usa solo letras, numeros, espacio, punto, guion y guion bajo."; return 1; fi
  if (( ${#t} > NAME_MAX )); then MSG="Es muy largo: maximo $NAME_MAX caracteres."; return 1; fi
  return 0
}

register_vps() {
  local cur name ans first=0 w
  cur=$(vps_name); [[ -n $cur ]] || first=1
  while :; do
    sub_header "REGISTRO DE VPS"
    if (( first )); then
      echo " Este nombre se muestra como titulo del panel."
    else
      echo " Nombre actual: $cur"
      echo " Presiona ENTER para conservarlo."
    fi
    echo " Maximo $NAME_MAX caracteres (letras, numeros, . _ -)"
    if (( first )); then echo; else menu_end; fi         # con un nombre ya registrado se puede volver (0)
    rd "NOMBRE DEL VPS: " name || { err "No hay entrada disponible"; return 1; }
    read -ra w <<< "$name"; name="${w[*]:-}"            # quita espacios sobrantes
    if [[ -z $name && -n $cur ]]; then return 0; fi
    if (( ! first )) && [[ $name == 0 ]]; then return 3; fi
    if ! name_check "$name"; then
      warn "$MSG"; sleep 2; continue
    fi
    sub_header "REGISTRO DE VPS"
    echo " Asi se vera el titulo del panel:"
    echo
    brand "$name"
    echo
    menu_end
    rd "CONFIRMAR ESTE NOMBRE? [S/n]: " ans || return 1
    [[ $ans == [nN0]* ]] && continue
    printf '%s\n' "$name" > "$NAME_F"
    [[ -s $REG_F ]] || date +%d/%m/%Y > "$REG_F"
    echo
    ok "VPS registrado como $name"
    sleep 1
    (( first )) && show_access
    return 0
  done
}

default_name() {   # sin interaccion: usa el hostname
  [[ -s $NAME_F ]] && return 0
  local h; h=$(hostname 2>/dev/null | tr -cd 'A-Za-z0-9._-' | cut -c1-$NAME_MAX)
  printf '%s\n' "${h:-VPS}" > "$NAME_F"
  [[ -s $REG_F ]] || date +%d/%m/%Y > "$REG_F"
}

cfg_vpsname() { register_vps; }

# ------------------------- Preparacion del sistema --------------------
# Se marca como hecha solo si todo salio bien: si falla (sin internet, apt ocupado...),
# se vuelve a intentar en la siguiente instalacion en lugar de dejar el sistema a medias.
ssh_ok() {   # como ssh_check, pero solo se repite si cambio algo de SSH (o tras reiniciar el VPS)
  local s=$RUN_DIR/ssh_ok f
  if [[ -f $s ]]; then
    for f in /etc/ssh/sshd_config /etc/ssh/sshd_config.d /etc/ssh/sshd_config.d/*.conf /etc/ssh/ssh_host_*_key /usr/sbin/sshd; do
      [[ $f -nt $s ]] && { rm -f "$s"; break; }
    done
    [[ -f $s ]] && return 0
  fi
  ssh_check || return 1
  [[ -n $SSH_CHECKED ]] && run_dir && : > "$s" 2>/dev/null
  return 0
}
ssh_check() {   # sshd acepta contrasenas, reenvio TCP y negocia con las librerias SSH de las apps
  local t k
  SSH_CHECKED=''
  t=$(sshd -T 2>/dev/null)
  [[ -n $t ]] || return 0                                   # no se puede comprobar
  SSH_CHECKED=1
  grep -qx 'passwordauthentication yes' <<< "$t" || return 1
  grep -qx 'allowtcpforwarding no' <<< "$t" && return 1
  for k in rsa ecdsa ed25519; do
    [[ -s /etc/ssh/ssh_host_${k}_key ]] && grep -qx "hostkey /etc/ssh/ssh_host_${k}_key" <<< "$t" || return 1
  done
  if ssh -Q key 2>/dev/null | grep -qx ssh-rsa; then
    grep '^hostkeyalgorithms ' <<< "$t" | grep -qE '[ ,]ssh-rsa(,|$)' || return 1
  fi
  if ssh -Q kex 2>/dev/null | grep -qx diffie-hellman-group14-sha1; then
    grep '^kexalgorithms ' <<< "$t" | grep -qE '[ ,]diffie-hellman-group14-sha1(,|$)' || return 1
  fi
  return 0
}

ensure_base() {
  if [[ $(cat "$BASE/.prep" 2>/dev/null) == "$PREP_V" ]]; then
    ssh_ok || { log_use sistema "Configurar SSH"; cfg_ssh; }        # algo la cambio despues: se repara
    return 0
  fi
  local keep=$LOG rc=0
  log_use sistema "Preparacion del sistema"
  info "Preparando el sistema..."
  if apt_update && apt_i curl wget jq git unzip tar openssl iptables ca-certificates cron procps iproute2 python3 psmisc; then
    grep -qx /bin/false /etc/shells || echo /bin/false >> /etc/shells
    install_helpers
    cfg_ssh || warn "SSH: se mantiene la configuracion anterior."
    fw_sync
    echo "$PREP_V" > "$BASE/.prep"
  else
    err "No se pudo preparar el sistema. Se reintentara en la proxima instalacion."
    rc=1
  fi
  LOG=$keep
  return $rc
}

# ------------------------------ UDP Custom ----------------------------
# Instalacion 100% automatica: descarga el binario, lo verifica, crea la
# configuracion y el servicio. No hay que copiar ni pegar ningun enlace.
udp_baja() {   # archivo  ->  el programa oficial; si su repositorio no responde, la copia (inst_udp comprueba el SHA256 de los dos)
  local u
  local -a l=("$UDP_BIN_URL" "$UDP_BIN_URL2")
  [[ -n $UDPCUSTOM_URL ]] && l=("$UDPCUSTOM_URL")
  for u in "${l[@]}"; do
    curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 180 -o "$1" "$u" || continue
    [[ -n $UDPCUSTOM_URL || $(sha256sum < "$1") == "$UDP_BIN_SHA256 "* ]] && return 0
  done
  [[ -s $1 ]]
}

# Acelerador: una biblioteca que se carga dentro del UDP Custom oficial (LD_PRELOAD) y corrige en memoria su control de
# velocidad. El archivo oficial no se toca. Solo se usa si el programa es exactamente el oficial (SHA256, y la biblioteca
# comprueba ademas todo su codigo ya en memoria); si no, o si aqui no se puede compilar, UDP Custom funciona como siempre.
udp_acel_ok() { [[ -s $1 && $(env LD_PRELOAD="$1" /etc/udp-custom/udp-custom -v 2>&1) == 'acelera: activo'$'\n'* ]]; }

udp_acel_build() (   # carpeta con udp-acelera.c  ->  compila, comprueba con el programa instalado e instala
  cd "$1" || exit 1
  gcc -std=gnu11 -O2 -shared -fPIC -Wl,-z,relro,-z,now -o udp-acelera.so udp-acelera.c || exit 1
  udp_acel_ok "$PWD/udp-acelera.so" || { echo "el acelerador no se activa en este sistema"; exit 1; }
  mkdir -p "${UDP_ACEL%/*}" && install -m 755 udp-acelera.so "$UDP_ACEL.new" && mv -f "$UDP_ACEL.new" "$UDP_ACEL" || exit 1
  install -m 644 udp-acelera.c "$UDP_ACEL_SRC"
)

udp_acel() {   # 0: el acelerador esta listo para el programa instalado (se compila una vez por version)
  local d rc=1
  [[ $(uname -m) =~ ^(x86_64|amd64)$ && ! -f $BASE/motor.off ]] || return 1
  [[ $(sha256sum < /etc/udp-custom/udp-custom) == "$UDP_BIN_SHA256 "* ]] 2>/dev/null || return 1
  mkdir -p "${UDP_ACEL_SRC%/*}" && d=$(mktemp -d "${UDP_ACEL_SRC%/*}/.b-XXXXXX") || return 1
  udp_acel_src > "$d/udp-acelera.c"
  if [[ -n ${FORCE:-} ]] || ! cmp -s "$d/udp-acelera.c" "$UDP_ACEL_SRC"; then
    rm -f "$BASE/motor.off.udp"                    # REPARAR o version nueva: se vuelve a probar aunque la anterior fallara
  elif [[ -f $BASE/motor.off.udp ]]; then rm -rf "$d"; return 1
  elif udp_acel_ok "$UDP_ACEL"; then rm -rf "$d"; return 0; fi
  if ! command -v gcc >/dev/null 2>&1 || [[ ! -f /usr/include/stdio.h ]]; then
    if apt_busy; then logln "udp: apt esta ocupado; el acelerador se compilara en otra ocasion"
    else RUN_QUIET=1 apt_i gcc libc6-dev || logln "udp: sin compilador"; fi
  fi
  command -v gcc >/dev/null 2>&1 && RUN_QUIET=1 run "Compilando el acelerador de UDP Custom" udp_acel_build "$d" && rc=0
  rm -rf "$d"
  return $rc
}

udp_acel_src() { cat <<'UCEOF'
/* udp-acelera: se carga (LD_PRELOAD) dentro del UDP Custom oficial de HTTP Custom y corrige en memoria su control de velocidad.
   El archivo oficial no se toca; si un solo byte de su codigo no es el esperado, no se cambia nada. */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <errno.h>
#include <immintrin.h>
#include <netinet/in.h>
#include <netinet/udp.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <unistd.h>
#define PILA 16384
__thread char ac_pila[PILA] __attribute__((aligned(64), tls_model("initial-exec"), visibility("hidden")));

/* ---------- ritmo: BrutalSender (Hysteria 1.3.4) ---------- */
#define BPS(b) (*(int64_t *)((b) + 0x10))       /* bytes por segundo; ritmo = BPS / ACK */
#define ACK(b) (*(double *)((b) + 0x88))
#define RTT(b, n) (*(int64_t *)(*(char **)((b) + 8) + 8 * (n)) * 1e-9f)   /* 1 menor, 2 ultimo, 3 suavizado */
enum { ARRANCA, PLENO, AJUSTA };
enum { CRUCERO, SUBE, ESPERA, BAJA };
typedef struct {                                /* ocupa los 96 bytes que Brutal usaba para contar perdidas */
  float R, bw, pac, pac1;                       /* techo; lo que entrega la linea; ritmo de ahora y el anterior */
  int64_t t0;                                   /* principio de la medida en curso */
  uint32_t ent, per, vuelo, tB;                 /* confirmados, perdidos y maximo en vuelo; cuando cambio el periodo de RTT */
  float rttv, rttA, rttB;                       /* menor RTT de la medida y de los dos ultimos periodos */
  float m[5];                                   /* ultimas medidas de entrega */
  float pm, pb, gan;                            /* perdidas: media y las que no dependen del ritmo; empuje de la subida (en ARRANCA, la ventana en bytes) */
  uint16_t cb, va, v0;                          /* en decimas de ms: retraso extra que no es cola (la radio); cuanto se ha vaciado sin que baje. KB en vuelo al empezar la medida */
  uint8_t modo, fase, im, malas, n, antes;
} E;
_Static_assert(sizeof(E) <= 96, "E no cabe");
#define EST(b) ((E *)((b) + 0x28))
static inline float mn(float a, float b) { return a < b ? a : b; }
static inline float mx(float a, float b) { return a > b ? a : b; }
#define MINIMO 6e4f
#define TECHO 125e6f                            /* sin limite practico (1 Gbps por movil) aunque la app pida menos; si pide mas, lo que pida */

static void pon(char *b, E *e, float v) { e->pac1 = e->pac; v = mx(MINIMO, mn(v, e->R * 1.25f)); e->pac = v; BPS(b) = (int64_t)v; ACK(b) = 1; }
static float techo = TECHO;
static void nueva(E *e, int64_t t, int64_t vuelo) { e->t0 = t; e->ent = e->per = e->vuelo = 0; e->rttv = 1e9f; e->v0 = vuelo > 0x3ffffff ? 0xffff : vuelo >> 10; }
static void ritmo0(char *b, E *e, float s) { pon(b, e, mx(2e5f, 2 * e->gan / s)); }                /* la ventana se envia en media ida y vuelta */
static void empieza(char *b, E *e) {            /* a la primera vuelta, lo que cabria en la linea que pide la app (hasta 256 KB, o 16 Mbps si esta lejos); luego crece con lo que se confirma */
  float r = BPS(b), s = RTT(b, 3); e->R = mx(r, techo); ACK(b) = 1; e->modo = ARRANCA; e->rttA = e->rttB = 1e9f; if (s <= 0) s = 0.1f;
  e->gan = mx(49152, mn(r * s, mx(262144, 2e6f * s))); ritmo0(b, e, s);
}
static void guarda(E *e, float v) { e->m[e->im] = v; e->im = (e->im + 1) % 5; float s = 0; for (int i = 0; i < 5; i++) s = mx(s, e->m[i]); e->bw = s; }
static void olvida(E *e, float v) { for (int i = 0; i < 5; i++) e->m[i] = 0; e->im = 0; guarda(e, v); }
static void frena(char *b, E *e, float v) { e->modo = AJUSTA; e->fase = BAJA; e->malas = e->n = 0; e->gan = 1.25f; olvida(e, v); pon(b, e, 0.75f * v); }

__attribute__((visibility("hidden"), used)) int64_t ac_vent(char *b);
static void mide(char *b, E *e, int64_t t, int64_t vuelo) {
  float T = (t - e->t0) * 1e-9f, tot = (float)e->ent + e->per, p = tot > 0 ? e->per / tot : 0, vel = e->ent / T, srtt = RTT(b, 3);
  uint32_t ms = t / 1000000;
  if (e->rttv < e->rttB) e->rttB = e->rttv;
  if (ms - e->tB > 10000) { e->rttA = e->rttB; e->rttB = e->rttv; e->tB = ms; }
  float rmin = mn(e->rttA, e->rttB), extra = e->rttv - rmin, lim = mx(0.07f, 0.6f * rmin), tol = e->pb + 0.08f, cola;
  /* Si se ha vaciado mas de lo que se ve y sigue ahi, no es cola: es la radio, que tarda mas cuando hay trafico */
  if (extra < e->cb * 1e-4f) e->cb = extra * 1e4f;
  cola = extra - e->cb * 1e-4f;
  if (cola < 0.01f) e->va = 0; else if (e->va * 1e-4f > cola + 0.01f) { e->cb = mn(extra, 6) * 1e4f; e->va = cola = 0; }
  /* Solo se saca una conclusion de la linea si se le ha enviado todo lo que tocaba. Lo confirmado ahora se envio en la medida anterior: las dos tienen que ir llenas */
  float env = (tot + vuelo - e->v0 * 1024.f) / T;
  int ahora = e->vuelo < 0.85f * ac_vent(b) && (tot < 12000 || env < (e->modo == ARRANCA ? 0.6f : 0.88f) * e->pac), poco = ahora || e->antes, hueco = T > 3 * srtt + 0.3f;
  float suave = 1 - mn(0.25f, mx(0, 0.5f * (cola - 0.02f * rmin - 0.002f - mn(0.04f, 8000 / mx(1, e->bw))) / mx(0.04f, rmin)));   /* en crucero, vaciar poco a poco la cola; quien mas velocidad tiene cede antes: asi se reparte la linea */
  nueva(e, t, vuelo); e->antes = ahora;
  if (hueco) return;
  if (e->modo == AJUSTA && !poco) e->va = mn(60000, e->va + 1e4f * T * mx(0, 1 - e->pac1 / mx(1, e->bw)));
  if (tot >= 24000) e->pm += 0.3f * (p - e->pm);
  switch (e->modo) {
  case ARRANCA:
    if (poco) return;
    { float antes = e->bw; guarda(e, vel);              /* en cuanto deja de crecer, hay cola o se pierde, a ajustar */
      if (p > 0.12f || cola > lim || vel < 1.2f * antes) { if (p > 0.25f || cola > 2 * lim || ++e->malas >= 2) { frena(b, e, vel); return; } } else e->malas = 0; }
    if (vel >= 0.85f * e->R) { e->modo = PLENO; e->malas = 0; pon(b, e, e->R); }
    return;
  case PLENO:
    if (!poco && (cola > lim || (p > tol && vel < 0.85f * e->R))) { if (++e->malas >= 2 || p > 0.35f) { frena(b, e, vel); return; } } else e->malas = 0;
    pon(b, e, e->R / mx(0.8f, 1 - e->pm));
    return;
  }
  if (!poco && e->fase != BAJA && vel < 0.7f * e->bw && (p > tol + 0.12f || cola > lim)) { frena(b, e, vel); e->gan = 2; return; }       /* la linea da de pronto mucho menos */
  if (poco) { if (e->fase != CRUCERO) { e->fase = CRUCERO; e->n = 0; } pon(b, e, e->bw); return; }
  switch (e->fase) {
  case BAJA: e->fase = CRUCERO; e->n = e->gan == 2 ? 2 : 0; pon(b, e, suave * e->bw); return;
  case CRUCERO:
    guarda(e, vel);
    if (p > tol || cola > lim) {
      if (++e->malas >= 2) {
        if (cola < 0.5f * lim && vel > 0.8f * (1 - p) * e->pac1) { e->pb = mn(0.3f, p); e->malas = 0; e->fase = SUBE; pon(b, e, e->gan * e->bw); return; }   /* se pierde igual yendo mas despacio: es la radio, no el ritmo */
        olvida(e, vel); e->malas = 0; e->fase = BAJA; pon(b, e, 0.75f * e->bw); return;
      }
    } else e->malas = 0;
    if (++e->n >= 4) { e->fase = SUBE; pon(b, e, (e->gan + mn(0.35f, 2.5e5f / mx(1, e->bw))) * e->bw); }      /* quien menos tiene prueba con mas */ else pon(b, e, suave * e->bw);
    return;
  case SUBE: e->fase = ESPERA; pon(b, e, e->bw); return;
  case ESPERA:
    if (vel > 1.1f * e->bw && p <= tol && cola < lim) {
      olvida(e, vel); if (vel >= 0.9f * e->R * (1 - e->pb)) { e->modo = PLENO; e->malas = 0; pon(b, e, e->R); return; }
      if (cola < 0.012f) { e->modo = ARRANCA; e->malas = 0; e->gan = vel * (1.5f * rmin + 0.02f); ritmo0(b, e, mx(0.04f, srtt)); return; }      /* da mas y esta vacia: a buscar su tope como al principio */
      e->gan = mn(2, e->gan * 1.25f); e->fase = SUBE; pon(b, e, e->gan * e->bw); return;      /* con cola (otros moviles en la misma linea), poco a poco */
    }
    e->gan = 1.25f; e->fase = BAJA; pon(b, e, 0.75f * e->bw); return;
  }
}
__attribute__((visibility("hidden"), used)) void ac_conf(char *b, int64_t n, int64_t t, int64_t vuelo) {
  E *e = EST(b);
  if (e->R == 0) empieza(b, e);
  if (e->t0 == 0) { nueva(e, t, vuelo); e->tB = t / 1000000; }
  float r = RTT(b, 2); if (r > 0 && r < e->rttv) e->rttv = r;
  e->ent += n; if (vuelo > e->vuelo) e->vuelo = vuelo > 0xffffffff ? 0xffffffff : vuelo;
  float T = (t - e->t0) * 1e-9f, s = RTT(b, 3), rm = mn(mn(e->rttA, e->rttB), e->rttv), d = mx(0.04f, s);
  if (e->modo == ARRANCA) {                       /* como el arranque de TCP: el doble por vuelta mientras se use y no se vea cola */
    if (vuelo > 0.5f * mn(e->gan, e->pac * s) && r < rm + e->cb * 1e-4f + mx(0.045f, mn(0.09f, 0.55f * rm))) e->gan = mn(e->gan + n, 2 * e->R * d);
    ritmo0(b, e, d);
  }
  if (e->modo != AJUSTA || e->fase != BAJA) d = mx(0.04f, mn(s, 1.25f * rm + 0.02f));       /* con cola, no esperar a que la vuelta entera pase por ella */
  if (T >= d && (e->ent + e->per >= 24000 || T >= d + 0.25f)) mide(b, e, t, vuelo);
}
__attribute__((visibility("hidden"), used)) void ac_perd(char *b, int64_t n) { E *e = EST(b); if (e->R == 0) empieza(b, e); e->per += n; }
__attribute__((visibility("hidden"), used)) int64_t ac_vent(char *b) {
  E *e = EST(b); float s = RTT(b, 3), rmin = mn(e->rttA, e->rttB);
  if (e->R == 0) empieza(b, e);
  if (s <= 0) return 10240;
  if (rmin > 1e8f) rmin = s;
  if (e->modo == ARRANCA) return (int64_t)e->gan;
  if (e->modo == PLENO || e->bw <= 0) return (int64_t)(1.5f * e->pac * s) + 16384;
  return (int64_t)(e->bw * (2 * rmin + 0.04f) + mn(24576, 8192 + 0.1f * e->bw));
}

/* ---------- ofuscacion (XPlus): clave = SHA256(clave | sal), se repite cada 32 bytes ---------- */
static const uint32_t K256[64] __attribute__((aligned(64))) = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be,
    0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa,
    0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85,
    0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f,
    0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};
static const uint32_t H256[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
#define ROR(x, n) ((x) >> (n) | (x) << (32 - (n)))
static uint32_t be32(const void *p) { uint32_t v; memcpy(&v, p, 4); return __builtin_bswap32(v); }
static void bloque_c(uint32_t h[8], const uint8_t *p) {
  uint32_t w[16], s[8]; for (int i = 0; i < 16; i++) w[i] = be32(p + 4 * i);
  for (int i = 0; i < 8; i++) s[i] = h[i];
  for (int i = 0; i < 64; i++) {
    if (i > 15) { uint32_t a = w[(i + 1) & 15], b = w[(i + 14) & 15]; w[i & 15] += (ROR(a, 7) ^ ROR(a, 18) ^ a >> 3) + w[(i + 9) & 15] + (ROR(b, 17) ^ ROR(b, 19) ^ b >> 10); }
#define V(x) s[((x) - i) & 7]
    uint32_t e = V(4), a = V(0), t = V(7) + (ROR(e, 6) ^ ROR(e, 11) ^ ROR(e, 25)) + (V(6) ^ (e & (V(5) ^ V(6)))) + K256[i] + w[i & 15];
    V(3) += t; V(7) = t + (ROR(a, 2) ^ ROR(a, 13) ^ ROR(a, 22)) + ((a & V(1)) | (V(2) & (a | V(1))));
#undef V
  }
  for (int i = 0; i < 8; i++) h[i] += s[i];
}
__attribute__((target("sha,sse4.1,ssse3"))) static void bloque_ni(uint32_t h[8], const uint8_t *p) {
  const __m128i orden = _mm_set_epi64x(0x0c0d0e0f08090a0bull, 0x0405060700010203ull);
  __m128i t = _mm_shuffle_epi32(_mm_loadu_si128((const __m128i *)h), 0xB1), b = _mm_shuffle_epi32(_mm_loadu_si128((const __m128i *)(h + 4)), 0x1B), a = _mm_alignr_epi8(t, b, 8), w[4];
  b = _mm_blend_epi16(b, t, 0xF0); __m128i a0 = a, b0 = b;
  for (int i = 0; i < 4; i++) w[i] = _mm_shuffle_epi8(_mm_loadu_si128((const __m128i *)(p + 16 * i)), orden);
  for (int i = 0; i < 16; i++) {
    if (i > 3) { __m128i x = _mm_add_epi32(_mm_sha256msg1_epu32(w[i & 3], w[(i + 1) & 3]), _mm_alignr_epi8(w[(i + 3) & 3], w[(i + 2) & 3], 4)); w[i & 3] = _mm_sha256msg2_epu32(x, w[(i + 3) & 3]); }
    __m128i k = _mm_add_epi32(w[i & 3], _mm_load_si128((const __m128i *)(K256 + 4 * i))); b = _mm_sha256rnds2_epu32(b, a, k); a = _mm_sha256rnds2_epu32(a, b, _mm_shuffle_epi32(k, 0x0E));
  }
  a = _mm_add_epi32(a, a0); b = _mm_add_epi32(b, b0); t = _mm_shuffle_epi32(a, 0x1B); b = _mm_shuffle_epi32(b, 0xB1);
  _mm_storeu_si128((__m128i *)h, _mm_blend_epi16(t, b, 0xF0)); _mm_storeu_si128((__m128i *)(h + 4), _mm_alignr_epi8(b, t, 8));
}
static int hay_ni;
static void clave(const uint8_t *k, int n, const uint8_t *sal, uint8_t o[32]) {     /* n <= 39: siempre un bloque */
  uint8_t b[64] __attribute__((aligned(16))) = {0}; uint32_t h[8]; for (int i = 0; i < n; i++) b[i] = k[i];
  memcpy(b + n, sal, 16); b[n + 16] = 0x80; b[62] = (n + 16) * 8 >> 8; b[63] = (n + 16) * 8; for (int i = 0; i < 8; i++) h[i] = H256[i];
  if (hay_ni) bloque_ni(h, b); else bloque_c(h, b);
  for (int i = 0; i < 8; i++) { uint32_t v = __builtin_bswap32(h[i]); memcpy(o + 4 * i, &v, 4); }
}
static void mezcla(uint8_t *o, const uint8_t *p, int64_t n, const uint8_t k[32]) {
  __m128i a = _mm_loadu_si128((const __m128i *)k), b = _mm_loadu_si128((const __m128i *)(k + 16)); int64_t i = 0;
  for (; i + 32 <= n; i += 32) { _mm_storeu_si128((__m128i *)(o + i), _mm_xor_si128(_mm_loadu_si128((const __m128i *)(p + i)), a)); _mm_storeu_si128((__m128i *)(o + i + 16), _mm_xor_si128(_mm_loadu_si128((const __m128i *)(p + i + 16)), b)); }
  for (; i < n; i++) o[i] = p[i] ^ k[i & 31];
}

/* ---------- envio: un solo sendmsg con segmentacion UDP para todo el grupo que prepara quic-go ---------- */
typedef struct { uint8_t *p; int64_t n, cap; } Trozo;
typedef struct { uint64_t rbx, rcx, rdi; } Regs;             /* lo que recibira la funcion original si queda algo por enviar */
static uint64_t semilla; static __thread uint64_t az __attribute__((tls_model("initial-exec")));
static int familia, sin_gso, gso_bien, gso_mal;
static uint64_t azar(void) { uint64_t z; if (!az) az = semilla ^ (uintptr_t)&az ^ __builtin_ia32_rdtsc(); z = (az += 0x9e3779b97f4a7c15ull); z = (z ^ z >> 30) * 0xbf58476d1ce4e5b9ull; z = (z ^ z >> 27) * 0x94d049bb133111ebull; return z ^ z >> 31; }
static long llama3(long n, long a, long b, long c) { long r; __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c) : "rcx", "r11", "memory"); return r; }
#define MAXG 32
__attribute__((visibility("hidden"), used)) int64_t ac_envia(char *c, Trozo *p, int64_t n, char *ait, char *ad, Regs *g) {
  if (*(uintptr_t *)(*(char **)c + 0x48) != 0x948c40 || *(uintptr_t *)(ait + 24) != 0x56f580 || n <= 0) return 0;   /* ofuscado y a una direccion UDP */
  char *o = *(char **)(c + 8), *x = *(char **)(o + 16); int fd = (int)*(int64_t *)(**(char ***)o + 16);
  const uint8_t *k = *(uint8_t **)x, *ip = *(uint8_t **)ad; int64_t nk = *(int64_t *)(x + 8), nip = *(int64_t *)(ad + 8); int puerto = (int)*(int64_t *)(ad + 24);
  if (nk < 1 || nk > 39 || (nip != 4 && nip != 16) || *(int64_t *)(ad + 40)) return 0;
  union { struct sockaddr_in v4; struct sockaddr_in6 v6; struct sockaddr sa; } d; memset(&d, 0, sizeof d);
  if (!familia) { socklen_t l = sizeof d; __asm__ volatile("" ::: "memory"); long r = llama3(SYS_getsockname, fd, (long)&d, (long)&l); if (r) return 0; familia = d.sa.sa_family; memset(&d, 0, sizeof d); }
  int es4 = nip == 4 || !memcmp(ip, "\0\0\0\0\0\0\0\0\0\0\xff\xff", 12);
  if (familia == AF_INET) { if (!es4) return 0; d.v4.sin_family = AF_INET; d.v4.sin_port = htons(puerto); memcpy(&d.v4.sin_addr, ip + nip - 4, 4); }
  else if (familia == AF_INET6) { d.v6.sin6_family = AF_INET6; d.v6.sin6_port = htons(puerto); if (nip == 16) memcpy(&d.v6.sin6_addr, ip, 16); else { d.v6.sin6_addr.s6_addr[10] = d.v6.sin6_addr.s6_addr[11] = 0xff; memcpy(d.v6.sin6_addr.s6_addr + 12, ip, 4); } }
  else return 0;
  uint8_t sal[MAXG][16] __attribute__((aligned(16))), cl[MAXG][32]; struct iovec v[2 * MAXG]; int64_t i = 0; int tope = sin_gso ? 1 : MAXG;
  while (i < n) {
    int m = 0; int64_t tam = p[i].n, suma = 0;
    while (i + m < n && m < tope && p[i + m].n <= tam && p[i + m].n > 0 && suma + tam + 16 < 65000) {
      uint64_t a = azar(), b = azar(); memcpy(sal[m], &a, 8); memcpy(sal[m] + 8, &b, 8); clave(k, nk, sal[m], cl[m]); mezcla(p[i + m].p, p[i + m].p, p[i + m].n, cl[m]);
      v[2 * m] = (struct iovec){sal[m], 16}; v[2 * m + 1] = (struct iovec){p[i + m].p, (size_t)p[i + m].n}; suma += p[i + m].n + 16; m++;
      if (p[i + m - 1].n < tam) break;                                     /* solo el ultimo puede ser mas corto */
    }
    if (!m) break;
    char ctl[CMSG_SPACE(2)] __attribute__((aligned(8))) = {0}; struct msghdr h = {.msg_name = &d, .msg_namelen = familia == AF_INET ? sizeof d.v4 : sizeof d.v6, .msg_iov = v, .msg_iovlen = 2 * m};
    if (m > 1) { h.msg_control = ctl; h.msg_controllen = sizeof ctl; struct cmsghdr *q = CMSG_FIRSTHDR(&h); q->cmsg_level = SOL_UDP; q->cmsg_type = UDP_SEGMENT; q->cmsg_len = CMSG_LEN(2); uint16_t s = tam + 16; memcpy(CMSG_DATA(q), &s, 2); }
    long r;
    do r = llama3(SYS_sendmsg, fd, (long)&h, MSG_NOSIGNAL); while (r == -EINTR);
    if (r < 0) {                                                           /* se deja como estaba y lo termina la funcion original */
      for (int j = 0; j < m; j++) mezcla(p[i + j].p, p[i + j].p, p[i + j].n, cl[j]);
      if (m > 1 && r != -EAGAIN) { if (!gso_bien && ++gso_mal >= 4) sin_gso = 1; tope = 1; continue; }       /* este sistema o esta ruta no puede: de uno en uno */
      break;
    }
    if (m > 1) gso_bien = 1;
    i += m;
  }
  if (i == n) return 1;
  g->rbx = (uint64_t)(p + i); g->rcx = n - i; g->rdi = n - i; return 0;
}
__attribute__((visibility("hidden"), used)) int64_t ac_limpia(char *x, const uint8_t *in, int64_t n, uint8_t *out, int64_t no) {
  int64_t m = n - 16, nk = *(int64_t *)(x + 8); uint8_t c[32]; if (m <= 0 || no < m || nk < 1 || nk > 39) return 0;
  clave(*(uint8_t **)x, nk, in, c); mezcla(out, in + 16, m, c); return m;
}
/* CanSend: ademas de la ventana, el ritmo del momento. Con la linea casi vacia (empieza una pagina) sale mas rapido; en
   cuanto hay media ida y vuelta en camino, al ritmo medido. Asi lo pequeno llega antes y lo grande no hace cola */
__attribute__((visibility("hidden"), used)) int64_t ac_puede(char *b, int64_t vuelo) {
  int64_t v = ac_vent(b); E *e = EST(b); float rmin = mn(e->rttA, e->rttB); if (rmin > 1e8f) rmin = RTT(b, 3);
  if (e->modo == AJUSTA) BPS(b) = (int64_t)(vuelo < 0.5f * e->bw * rmin && e->pm < 0.03f ? 2.5f * e->pac : e->pac);
  return vuelo < v;
}
/* De la convencion de Go (rax, rbx, rcx, rdi, rsi, r8, r9...) a la de C, con pila propia: la de una gorutina es minuscula */
#define PUENTE(nombre, antes, f) ".globl " nombre "\n.hidden " nombre "\n" nombre ":\n pushq %rbp\n movq %rsp,%rbp\n movq ac_pila@gottpoff(%rip),%r11\n addq %fs:0,%r11\n leaq " TAM "(%r11),%rsp\n" antes " call " f "\n xorps %xmm15,%xmm15\n movq %rbp,%rsp\n popq %rbp\n ret\n"
#define TAM "16384"
__asm__(".text\n"
  PUENTE("ac_p_conf", " movq %rdi,%r9\n movq %rax,%rdi\n movq %rcx,%rsi\n movq %r8,%rdx\n movq %r9,%rcx\n", "ac_conf")
  PUENTE("ac_p_perd", " movq %rax,%rdi\n movq %rcx,%rsi\n", "ac_perd")
  PUENTE("ac_p_vent", " movq %rax,%rdi\n", "ac_vent")
  PUENTE("ac_p_pued", " movq %rax,%rdi\n movq %rbx,%rsi\n", "ac_puede")
  PUENTE("ac_p_limp", " movq %rsi,%r9\n movq %rax,%rdi\n movq %rbx,%rsi\n movq %rcx,%rdx\n movq %r9,%rcx\n", "ac_limpia")
  /* WritePackets(rax c, rbx rcx rdi paquetes, rsi r8 direccion, r9 r10 r11 oob) -> rax n, rbx rcx error */
  ".globl ac_p_envia\n.hidden ac_p_envia\nac_p_envia:\n pushq %rbp\n movq %rsp,%rbp\n movq ac_pila@gottpoff(%rip),%r12\n addq %fs:0,%r12\n leaq " TAM "(%r12),%rsp\n"
  " pushq %rax\n pushq %rcx\n pushq %r8\n pushq %rsi\n pushq %r9\n pushq %r10\n pushq %r11\n subq $8,%rsp\n subq $32,%rsp\n"
  " movq %rbx,(%rsp)\n movq %rcx,8(%rsp)\n movq %rdi,16(%rsp)\n"
  " movq %rsi,%r9\n movq %rax,%rdi\n movq %rbx,%rsi\n movq %rcx,%rdx\n movq %r9,%rcx\n movq %rsp,%r9\n call ac_envia\n"
  " movq (%rsp),%rbx\n movq 8(%rsp),%rcx\n movq 16(%rsp),%rdi\n addq $40,%rsp\n movq %rax,%r12\n"
  " popq %r11\n popq %r10\n popq %r9\n popq %rsi\n popq %r8\n addq $8,%rsp\n popq %rax\n xorps %xmm15,%xmm15\n movq %rbp,%rsp\n popq %rbp\n"
  " testq %r12,%r12\n jnz 1f\n cmpq 16(%r14),%rsp\n jbe 2f\n subq $0x48,%rsp\n movabsq $0x7d6f8e,%r12\n jmp *%r12\n"
  "2: movabsq $0x7d702c,%r12\n jmp *%r12\n"
  "1: movq %rcx,%rax\n xorl %ebx,%ebx\n xorl %ecx,%ecx\n ret\n"
  /* (*pacer).TimeUntilSend: rdi = ns hasta poder enviar un paquete, xmm1 = bytes por segundo. Espera lo que tardan ac_paq
     paquetes, entre ac_min y ac_max: despertar por cada paquete es lo que mas CPU gasta con muchos moviles lentos */
  ".globl ac_p_paso\n.hidden ac_p_paso\nac_p_paso:\n movsd ac_paq(%rip),%xmm0\n divsd %xmm1,%xmm0\n cvttsd2si %xmm0,%rdx\n cmpq ac_min(%rip),%rdx\n cmovlq ac_min(%rip),%rdx\n cmpq ac_max(%rip),%rdx\n cmovgq ac_max(%rip),%rdx\n"
  " cmpq %rdx,%rdi\n cmovlq %rdx,%rdi\n movabsq $0x949fb7,%r12\n jmp *%r12\n");
__attribute__((visibility("hidden"))) double ac_paq = 6 * 1350 * 1e9;
__attribute__((visibility("hidden"))) int64_t ac_min = 4000000, ac_max = 12000000;
void ac_p_limp(void); void ac_p_envia(void); void ac_p_paso(void);
void ac_p_conf(void); void ac_p_perd(void); void ac_p_vent(void); void ac_p_pued(void);

/* ---------- arranque: si el programa no es exactamente el oficial (se comprueba todo su codigo), no se cambia nada ---------- */
#define TEXTO 0x403420ul
#define TAMANO 0x666a25ul
#define HUELLA 0xdbd157497be0e655ull
typedef struct { uint32_t d, n; const char *es; } Cambio;
static const Cambio cambios[] = {
  /* Subida: la ventana empieza en 512 KB (1,25 MB por movil) y quic-go la dobla mientras haga falta, hasta la de config.json (la
     oficial). Con la grande desde el principio, un movil que envia mas de lo que da su linea se ahoga: 0,1 Mbps en una de 10 */
  {0x97295c, 7, "\x48\xc7\xc2\x00\x00\x08\x00"}, {0x972972, 7, "\x48\xc7\xc2\x00\x00\x14\x00"},
  {0x786b41, 1, "\x08"},                           /* y crece segun el menor retraso visto, no el que inflan las colas del propio movil */
  {0x949ec5, 4, "\x80\x96\x98\x00"},               /* margen del ritmo: de 2 a 10 ms, para recuperar el retraso si la CPU estaba ocupada */
  {0x446f36, 4, "\xe8\x03\x00\x00"}, {0x4470c0, 4, "\xe8\x03\x00\x00"},      /* el vigilante de Go, cada 1 ms y no cada 20 us: la quinta parte de la CPU */
};
static const struct { uint32_t d; void (*a)(void); } saltos[] = {
  {0x949780, ac_p_conf}, {0x9499c0, ac_p_perd}, {0x949600, ac_p_vent}, {0x9495a0, ac_p_pued}, {0x949fa7, ac_p_paso}, {0x7d6f80, ac_p_envia}, {0x8ca1a0, ac_p_limp}};
__attribute__((constructor)) static void ini(void) {
  unsetenv("LD_PRELOAD");                          /* que no lo hereden los iptables y sysctl que lanza */
  uintptr_t a = TEXTO & ~4095ul, z = (TEXTO + TAMANO + 4095) & ~4095ul; static unsigned char v[(TAMANO >> 12) + 3];
  if (mincore((void *)a, z - a, v)) return;        /* otro programa: ahi no hay nada */
  uint64_t h = 0; for (size_t i = 0; i < TAMANO / 8; i++) { h = (h ^ ((const uint64_t *)TEXTO)[i]) * 0x9E3779B97F4A7C15ull; h ^= h >> 32; }
  if (h != HUELLA) { fprintf(stderr, "acelera: no es el programa oficial, se deja como esta\n"); return; }
  if (!access("/etc/vpspanel/motor.off.udp", F_OK)) { fprintf(stderr, "acelera: apagado (motor.off.udp)\n"); return; }
#if defined(__x86_64__)
  __builtin_cpu_init(); { unsigned x, b, c, d; __asm__("cpuid" : "=a"(x), "=b"(b), "=c"(c), "=d"(d) : "a"(7), "c"(0)); hay_ni = (b >> 29 & 1) && __builtin_cpu_supports("sse4.1") && __builtin_cpu_supports("ssse3"); }
#endif
  if (getrandom(&semilla, 8, 0) != 8) semilla = __builtin_ia32_rdtsc();
  struct utsname u; sin_gso = !uname(&u) && atoi(u.release) < 5;             /* en los nucleos 4.x la segmentacion UDP da problemas */
  if (mprotect((void *)a, z - a, PROT_READ | PROT_WRITE | PROT_EXEC)) { fprintf(stderr, "acelera: el sistema no lo permite\n"); return; }
  for (size_t i = 0; i < sizeof cambios / sizeof *cambios; i++) memcpy((void *)(uintptr_t)cambios[i].d, cambios[i].es, cambios[i].n);
  for (size_t i = 0; i < sizeof saltos / sizeof *saltos; i++) {              /* mov r12, funcion; jmp r12 */
    unsigned char c[13] = {0x49, 0xbc}; void *f = (void *)saltos[i].a; memcpy(c + 2, &f, 8); c[10] = 0x41; c[11] = 0xff; c[12] = 0xe4; memcpy((void *)(uintptr_t)saltos[i].d, c, 13); }
  mprotect((void *)a, z - a, PROT_READ | PROT_EXEC);
  fprintf(stderr, "acelera: activo\n");
}
UCEOF
}

inst_udp() {
  log_use udp "Instalar UDP Custom"
  ensure_base || return 1
  need_port udp "$PORT_UDP" udp || return 1
  case $(uname -m) in
    x86_64|amd64) ;;
    *) err "UDP Custom solo tiene binario para x86_64 (este servidor es $(uname -m))"; return 1 ;;
  esac

  local dir=/etc/udp-custom tmp sum
  if [[ -n ${FORCE:-} || ! -x $dir/udp-custom ]]; then
    tmp=$(mktemp)
    if ! run "Descargando UDP Custom" udp_baja "$tmp"; then
      err "No se pudo descargar UDP Custom. Revisa la conexion del VPS."
      rm -f "$tmp"; return 1
    fi
    if [[ $(head -c4 "$tmp" | od -An -tx1 | tr -d ' \n') != 7f454c46 ]]; then
      err "El archivo descargado no es un ejecutable valido."
      rm -f "$tmp"; return 1
    fi
    if [[ -z $UDPCUSTOM_URL ]]; then
      sum=$(sha256sum "$tmp" | awk '{print $1}')
      if [[ $sum != "$UDP_BIN_SHA256" ]]; then
        err "La verificacion SHA256 fallo: el archivo no es el esperado. No se instalo."
        rm -f "$tmp"; return 1
      fi
      ok "Binario verificado (SHA256)"
    else
      warn "Se usa una URL personalizada: el binario no se pudo verificar"
    fi
    mkdir -p "$dir"
    systemctl stop udp-custom >/dev/null 2>&1
    install -m755 "$tmp" "$dir/udp-custom"
    rm -f "$tmp"
  fi
  conf_udp || return 1
  [[ -n ${NOSTART:-} ]] || info "En HTTP Custom: modo UDP Custom, host $(get_host), puerto $PORT_UDP"
}

udp_excl() {   # puertos UDP que udp-custom NO debe capturar (DNS, SlowDNS, OpenVPN, WireGuard)
  local -a e=(53 "$PORT_SLOWDNS" 1194 51820)
  proto_installed openvpn && [[ $(ovpn_proto) == udp ]] && e+=("$(ovpn_port)")
  proto_installed ovpnudp && e+=("$(ovpnudp_port)")
  proto_installed wireguard && e+=("$(wg_port)")
  printf '%s\n' "${e[@]}" | sort -un | paste -sd, -
}

# Varios protocolos escuchan en puertos que el kernel tambien reparte a las conexiones salientes. Con miles de sockets de
# BadVPN, uno puede quedarse con el puerto justo cuando el servicio se reinicia, y entonces no arranca ("address already in
# use") hasta que ese socket se cierra. Apartarlos impide que el kernel los entregue; escuchar en ellos sigue igual.
puerto_en_lista() {   # puerto lista("53,36712-36715")  ->  0 si la lista lo incluye
  local r a b
  local -a rs
  IFS=, read -ra rs <<< "$2"
  for r in ${rs[@]+"${rs[@]}"}; do
    [[ $r =~ ^([0-9]+)(-([0-9]+))?$ ]] || continue
    a=${BASH_REMATCH[1]}; b=${BASH_REMATCH[3]:-$a}
    (( $1 >= a && $1 <= b )) && return 0
  done
  return 1
}

udp_reserve() {   # aparta los puertos del panel ahora y en cada arranque (conserva los ya apartados)
  local f=/proc/sys/net/ipv4/ip_local_reserved_ports cur new k p w='' V
  [[ -r $f ]] || return 0
  cur=$(< "$f"); new=$cur
  for k in "${PORT_KEYS[@]}" $(v2_vless_on && echo vless); do
    svc_port_v "$k"; p=$V
    [[ $p =~ ^[0-9]+$ ]] && (( p >= 1024 )) || continue
    puerto_en_lista "$p" "$new" || new=${new:+$new,}$p
    [[ $k == psiphon ]] && { puerto_en_lista "$(( p + 1 ))" "$new" || new=${new:+$new,}$(( p + 1 )); }
  done
  veil_installed && w=$(veil_win) && [[ $w =~ ^[0-9]+-[0-9]+$ ]] && ! puerto_en_lista "${w%-*}" "$new" && new=${new:+$new,}$w
  [[ $new == "$cur" && -s $UDP_RESERVA ]] && return 0
  if ! sysctl -qw "net.ipv4.ip_local_reserved_ports=$new" >> "$LOG" 2>&1; then
    logln "no se pudieron apartar los puertos del panel (el proveedor no lo permite)"; return 0
  fi
  printf '%s\n' '# VPS PANEL: puertos de los protocolos apartados (ninguna conexion saliente los puede ocupar)' \
    "net.ipv4.ip_local_reserved_ports = $new" > "$UDP_RESERVA" 2>/dev/null
  return 0
}

conf_udp() {   # configuracion y servicio de UDP Custom con el puerto actual
  local dir=/etc/udp-custom rc ac=''
  # Los tamanos de ventana (lo que un movil puede tener en camino HACIA el VPS) son los del programa oficial. Con el
  # acelerador cada movil empieza con poco y crece solo hasta ahi si su linea lo aprovecha: un VPS pequeno no gasta RAM de mas.
  cat > "$dir/config.json" <<EOF
{
  "listen": ":$PORT_UDP",
  "stream_buffer": 33554432,
  "receive_buffer": 83886080,
  "auth": { "mode": "passwords" }
}
EOF
  udp_reserve                                      # antes de (re)iniciarlo
  udp_acel && ac="Environment=LD_PRELOAD=$UDP_ACEL
ExecStopPost=-/usr/local/bin/vps-fw udpfin
"
  # udp-custom crea reglas DNAT para casi todos los puertos UDP y no las borra al detenerse:
  # se limpian antes de cada inicio y al detenerlo, asi no capturan puertos de otros servicios.
  mkunit udp-custom "UDP Custom" "$dir/udp-custom server -exclude $(udp_excl)" \
    "WorkingDirectory=$dir
${ac}ExecStartPre=-/usr/local/bin/vps-fw udpclean $PORT_UDP
ExecStopPost=-/usr/local/bin/vps-fw udpclean $PORT_UDP"
  fw_sync
  verify udp "UDP Custom"; rc=$?
  if (( rc )) && [[ -n $ac ]]; then                # se prueba sin el acelerador; si tampoco funciona, no era por el
    warn "Se prueba UDP Custom sin el acelerador."
    touch "$BASE/motor.off.udp"
    FORCE='' conf_udp && return 0
    rm -f "$BASE/motor.off.udp"
    return 1
  fi
  veil_fallback_sync                               # el disfraz VEIL (si esta activado) le pasa lo que no es veil
  return $rc
}

show_ports_plan() {
  section "PUERTOS A USAR"
  prow DROPBEAR "$PORT_DROPBEAR"  SSL "$PORT_SSL"
  prow WEBSOCKET "$PORT_WS"       SQUID "$PORT_SQUID"
  prow V2RAY "$PORT_V2RAY"        BADVPN "$PORT_BADVPN"
  prow UDPCUSTOM "$PORT_UDP"      "SOCKS PY" "$PORT_SOCKS"
  prow WS-EPRO "$PORT_WSEPRO"     "OVPN UDP" "$PORT_OVPNUDP"
  prow HCR "$PORT_HCR"
}

install_all_plan() {   # "ya instalados" "se instalaran" sin_tun  ->  lo que se instala y lo que no se toca
  [[ -n $1 ]] && info "Ya instalados (no se tocan): $1"
  [[ -n $2 ]] && info "Se instalara: $2"
  [[ ${3:-0} == 1 ]] && info "OpenVPN UDP se omite: este VPS no tiene /dev/net/tun (TUN desactivado)."
  return 0
}

# INSTALAR TODOS LOS PROTOCOLOS: instala SOLO los que faltan. Lo que ya esta instalado (aunque este detenido) no se
# reinstala, no se reinicia y no se modifica: no hay instalaciones duplicadas y los protocolos nuevos se agregan solos.
install_all() {
  ensure_base || { err "Sin la preparacion del sistema no se puede instalar. Revisa el error de arriba."; return 1; }
  local step k n=0 total a notun=0 have_txt='' todo_txt='' HCR_AUTO=1
  local -a all=("dropbear:inst_dropbear:Dropbear" "ssl:inst_ssl:SSL (stunnel)" "badvpn:inst_badvpn:BadVPN UDPGW"
                "ws:inst_ws:WebSocket" "socks:inst_socks:SOCKS Python" "wsepro:inst_wsepro:WS-ePro" "squid:inst_squid:Squid"
                "v2ray:inst_v2ray:V2Ray" "udp:inst_udp:UDP Custom" "ovpnudp:inst_ovpnudp:OpenVPN UDP" "hcr:inst_hcr:HCR Tunnel") steps=() have=() okl=() bad=()
  [[ -n ${SLOWDNS_NS:-} ]] && all+=("slowdns:inst_slowdns:SlowDNS")
  for step in "${all[@]}"; do
    k=${step%%:*}; step=${step#*:}                # clave:funcion:Nombre -> funcion:Nombre
    if proto_installed "$k"; then have+=("${step#*:}")
    elif [[ $k == ovpnudp && ! -c /dev/net/tun ]]; then notun=1   # sin TUN no puede funcionar: no se intenta
    elif [[ $k == hcr ]] && ! hcr_arch; then :                    # su programa oficial es solo para x86_64
    else steps+=("$step"); fi
  done
  total=${#steps[@]}
  (( ${#have[@]} )) && have_txt=$(IFS=,; echo "${have[*]}" | sed 's/,/, /g')
  for step in "${steps[@]}"; do todo_txt+="${todo_txt:+, }${step#*:}"; done
  if (( total == 0 )); then
    install_all_plan "$have_txt" '' "$notun"
    ok "No falta ningun protocolo: no se instalo ni se cambio nada."
    return 0
  fi
  netopt_update quiet                             # los servicios nuevos se crean ya con los limites optimizados
  # Con --install-all (o sin teclado) todo es automatico con los puertos actuales
  if [[ -z ${INSTALL_AUTO:-} && -t 0 ]]; then
    while :; do
      install_all_plan "$have_txt" "$todo_txt" "$notun"
      show_ports_plan
      line_eq
      item 1 "INSTALAR AHORA"
      item 2 "CAMBIAR PUERTOS"
      menu_end VOLVER
      ask a || return 1
      case $a in
        1) break ;;
        2) sub_header "CAMBIAR PUERTOS"
           ports_wizard && pause                 # 0 = volver: sin pedir ENTER
           sub_header "INSTALACION COMPLETA" ;;
        0) return 3 ;;
        *) sub_header "INSTALACION COMPLETA" ;;
      esac
    done
  else
    install_all_plan "$have_txt" "$todo_txt" "$notun"
  fi
  for step in "${steps[@]}"; do
    n=$(( n + 1 ))
    printf '\n %s[%d/%d]%s %s%s%s\n' "$YEL" "$n" "$total" "$RST" "$WHT" "${step#*:}" "$RST"
    if "${step%%:*}"; then okl+=("${step#*:}")
    else bad+=("${step#*:}"); warn "Fallo ${step#*:}. Se continua con el resto."; fi
  done
  echo
  if netopt_on; then ok "Optimizacion de red activa (UDP, TCP y BadVPN): PREPARACION DEL SISTEMA > 17"; fi
  echo
  if (( ${#bad[@]} == 0 )); then
    ok "Instalacion completa: $total de $total protocolos instalados y funcionando. Abre el panel con: $(panel_cmd)"
  else
    warn "Funcionando ${#okl[@]} de $total. Con fallos: $(IFS=,; echo "${bad[*]}" | sed 's/,/, /g')"
    info "El error de cada uno esta arriba y en $LOG_DIR/. Puedes repararlos desde"
    info "PREPARACION DEL SISTEMA > (protocolo) > REPARAR / REINSTALAR."
  fi
}

# --------------------------- Cuentas SSH / Dropbear -------------------
show_ssh_info() { # usuario clave expira limite [texto del vencimiento] [titulo]
  local FW=24   # etiquetas mas anchas en esta pantalla
  cls
  title "${6:-USUARIO CREADO CON EXITO!}" "$GRN"
  field "IP:" "$IP" "$PNK"
  [[ -s $DOMAIN_F ]] && field "DOMINIO:" "$(get_host)"
  field "NOMBRE DE USUARIO:" "$1"
  field "CONTRASENA DE USUARIO:" "$2"
  field "CONEXIONES:" "$4"
  field "EXPIRA EN:" "${5:-${3:8:2}/${3:5:2}/${3:0:4}}"
  section "PUERTOS"
  prow SSH "$SSH_PORT"     DROPBEAR "$PORT_DROPBEAR"
  prow SSL "$PORT_SSL"     WEBSOCKET "$PORT_WS"
  prow SQUID "$PORT_SQUID" UDPCUSTOM "$PORT_UDP"
  proto_installed hcr && prow HCR "$PORT_HCR"
  line_eq
  field "UDPGW:" "127.0.0.1:$PORT_BADVPN" "$GRN"
  printf ' %sPAYLOAD WS:%s\n' "$BLU" "$RST"
  printf ' %sGET / HTTP/1.1[crlf]Host: %s[crlf]Upgrade: websocket[crlf][crlf]%s\n' "$GRN" "$(get_host)" "$RST"
}

ssh_list() {
  grep -q '^[^|]' "$USERDB" 2>/dev/null || { warn "No hay usuarios creados"; return 0; }
  acct_table "$USERDB"
  printf '\n %sTOTAL: %d%s\n' "$BLU" "${#ACCT[@]}" "$RST"
}

ssh_online() {
  local u p e l n tot=0 s
  local -A N=()
  while read -r s _; do
    [[ -n $s ]] && N[$s]=$(( ${N[$s]:-0} + 1 ))
  done < <(/usr/local/bin/vps-sessions 2>/dev/null)
  printf '%s %-20s %s%s\n' "$LYE" USUARIO CONEXIONES "$RST"
  line_dash
  while IFS='|' read -r u p e l || [[ -n $u ]]; do
    [[ -n $u ]] || continue
    n=${N[$u]:-0}
    if (( n > 0 )); then printf ' %s%-20s%s %s%s%s\n' "$WHT" "$u" "$RST" "$GRN" "$n" "$RST"; tot=$(( tot + n )); fi
  done < "$USERDB"
  printf '\n %sTOTAL DE CONEXIONES: %d%s\n' "$BLU" "$tot" "$RST"
}

menu_ssh() {
  ensure_base
  local o
  while :; do
    sub_header "ADMINISTRACION DE USUARIOS SSH V16"
    item 1 "NUEVO USUARIO SSH"
    item 2 "REMOVER USUARIO" "$RED"
    item 3 "RENOVAR USUARIO" "$GRN"
    item 4 "ELIMINAR USUARIOS VENCIDOS"
    line_dash
    item 5 "DETALLES DE TODOS USUARIOS" "$GRN"
    item 6 "MONITOR DE USUARIOS CONECTADOS"
    line_dash
    item 7 "CAMBIAR CONTRASENA"
    item 8 "ELIMINAR TODOS LOS USUARIOS" "$RED"
    menu_end VOLVER "$BTN_REDW"
    ask o u || return
    case $o in
      1) ssh_create;                                  [[ $? == 3 ]] && continue ;;
      2) sub_header "REMOVER USUARIO";                ssh_delete; [[ $? == 3 ]] && continue ;;
      3) sub_header "RENOVAR USUARIO";                ssh_renew;  [[ $? == 3 ]] && continue ;;
      4) sub_header "ELIMINAR USUARIOS VENCIDOS";     /usr/local/bin/vps-cleanup && ok "Usuarios vencidos eliminados" ;;
      5) sub_header "DETALLES DE TODOS USUARIOS";     ssh_list ;;
      6) sub_header "MONITOR DE USUARIOS CONECTADOS"; ssh_online ;;
      7) sub_header "CAMBIAR CONTRASENA";             ssh_passwd; [[ $? == 3 ]] && continue ;;
      8) sub_header "ELIMINAR TODOS LOS USUARIOS";    ssh_delete_all; [[ $? == 3 ]] && continue ;;
      0) return ;;
      *) continue ;;
    esac
    pause
  done
}

# ------------------------------ Cuentas V2Ray -------------------------
v2_create() {
  v2_need || return 1
  local n d id exp
  v2_sync                                         # tambien las creadas fuera del panel
  acct_table "$V2DB"                              # las cuentas que ya existen, como en NUEVO USUARIO SSH
  menu_end VOLVER "$BTN_REDW"
  rd0 "NOMBRE DE LA CUENTA: " n || return 3
  [[ -n $n ]] || return 3
  valid_name "$n" || { err "Nombre invalido (3-31 caracteres: a-z 0-9 _ -)"; return 1; }
  if grep -q "^${n}|" "$V2DB"; then err "La cuenta ya existe"; return 1; fi
  rd_def0 "DIAS DE VALIDEZ [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  id=$(cat /proc/sys/kernel/random/uuid)
  exp=$(date -d "+$d days" +%F)
  /usr/local/bin/vps-v2user crea "$n" "$id" "$exp" >> "$LOG" 2>&1 || { err "No se pudo guardar la cuenta en v2ray.db"; return 1; }
  cls
  ports_fresh
  title "CUENTA V2RAY CREADA CON EXITO!" "$GRN"
  field "CUENTA:" "$n"
  field "EXPIRA EN:" "${exp:8:2}/${exp:5:2}/${exp:0:4}"
  field "PUERTO:" "$PORT_V2RAY"
  field "RED:" "ws"
  v2_tls_active && field "TLS:" "SI (SNI: $(get_host))"
  field "PATH:" "$V2PATH"
  line_eq
  printf ' %sUUID%s\n %s\n\n' "$BLU" "$RST" "$id"
  printf ' %sENLACE%s\n %s\n\n' "$BLU" "$RST" "$(v2_link "$n" "$id")"
  v2_prueba "$id"
  return 0
}

v2_list() {
  local n id e c=0 d col now l
  printf -v now '%(%s)T' -1
  v2_sync
  exec {l}< <(awk -F'|' '$1 != ""' "$V2DB" | v2_links)
  while IFS='|' read -r n id e || [[ -n $n ]]; do
    [[ -n $n ]] || continue
    e=${e%$'\r'}
    days_left "$e" "$now"; d=$DL
    if (( d < 0 )); then col=$RED; else col=$GRN; fi
    if [[ $e == *[0-9]* ]]; then d="${e:8:2}/${e:5:2}/${e:0:4}"
    elif leg_has "$n"; then d=NUNCA
    else d='--/--/----'; fi
    printf ' %s%s%s   %sEXPIRA%s %s%s%s\n' "$WHT" "$n" "$RST" "$BLU" "$RST" "$col" "$d" "$RST"
    IFS= read -r d <&"$l"; printf ' %s\n\n' "$d"
    c=$(( c + 1 ))
  done < "$V2DB"
  exec {l}<&-
  (( c )) || echo " (sin cuentas)"
  printf ' %sTOTAL: %d%s\n' "$BLU" "$c" "$RST"
}

menu_v2() {
  ensure_base
  local o
  while :; do
    sub_header "ADMINISTRACION DE CUENTAS V2RAY"
    item 1 "NUEVA CUENTA V2RAY"
    item 2 "REMOVER CUENTA" "$RED"
    item 3 "RENOVAR CUENTA" "$GRN"
    line_dash
    item 4 "DETALLES Y ENLACES DE LAS CUENTAS" "$GRN"
    item_on 5 "TLS (HTTPS) EN V2RAY" v2_tls_active
    menu_end VOLVER "$BTN_REDW"
    ask o u || return
    case $o in
      1) sub_header "NUEVA CUENTA V2RAY";        v2_create; [[ $? == 3 ]] && continue ;;
      2) sub_header "REMOVER CUENTA V2RAY";      v2_delete; [[ $? == 3 ]] && continue ;;
      3) sub_header "RENOVAR CUENTA V2RAY";      v2_renew;  [[ $? == 3 ]] && continue ;;
      4) sub_header "DETALLES DE CUENTAS V2RAY"; v2_list ;;
      5) sub_header "TLS EN V2RAY";              v2_tls_menu; [[ $? == 3 ]] && continue ;;
      0) return ;;
      *) continue ;;
    esac
    pause
  done
}

# ------------------------- Usuario legendario -------------------------
# Un usuario para compartir con cientos de personas a la vez (LEG_N), con fecha de vencimiento o sin ella. Por dentro son dos
# cuentas con el mismo nombre: una SSH con limite 0 (sirve en todos los protocolos y vps-limiter no la cuenta) y una de V2Ray.
# Se crean, se renuevan, vencen y se eliminan juntas; LEG_DB solo dice que nombres son legendarios.
# Quitar el limite no basta para que entren y naveguen bien 700 personas: el "modo" prepara el VPS. Cada cambio sale de poner
# 700 moviles con el mismo usuario y buscar donde se atascaban (en V2Ray, ver tambien "V2Ray con cientos de personas"):
#  1. SSH directo (puerto 22): sshd empezaba a rechazar con 300 entradas a la vez; de 700, 166 se quedaban fuera. Con mas
#     entradas necesita tambien mas archivos abiertos (ver ssh_limits): sin eso se queda colgado gastando un nucleo.
#  2. RAM: con lineas lentas una sesion de OpenSSH ocupa 2,8 MB y una de Dropbear 0,24. Las sesiones de WebSocket, SSL, SOCKS
#     y HCR usan OpenSSH (gasta menos CPU por MB) mientras sobre RAM y pasan solas a Dropbear bastante antes de que falte.
#  3. CPU: con todos los nucleos ocupados, cientos de procesos de SSH dejaban sin turno a UDP Custom (un solo proceso): su
#     latencia llegaba a 350 ms. systemd reparte ahora la CPU entre los servicios y ninguno puede dejar sin turno a otro.
#  4. Red: colas de entrada para que todos vuelvan a la vez (reinicio del VPS, corte de red), conntrack, y memoria TCP: la que
#     calcula el kernel es para pocas conexiones y, al llenarse, frena a todos a la vez.
leg_on()     { [[ -s $LEG_ON ]]; }
leg_has()    { grep -qxF -- "$1" "$LEG_DB" 2>/dev/null; }
leg_lines()  {   # sus lineas de users.db
  [[ ! -s $LEG_DB ]] || awk -F'|' 'FILENAME == ARGV[1] { if ($1 != "") a[$1]; next } $1 in a' "$LEG_DB" "$USERDB"
}
leg_forget() { [[ ! -s $LEG_DB ]] || db_filter "$LEG_DB" awk -v u="$1" '$0 != u'; }
leg_cut()    { /usr/local/bin/vps-cortar "$@" >> "$LOG" 2>&1; }     # cierra todas sus conexiones (tambien UDP Custom y V2Ray)

leg_tcp_mem() {   # memoria total de los sockets TCP, en paginas de 4 KB: hasta un 15-20 % de la RAM (de fabrica, un 9 %)
  local r; r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  if (( r < 1500 )); then echo "net.ipv4.tcp_mem|$(( r * 20 )) $(( r * 28 )) $(( r * 38 ))|tres"
  else echo "net.ipv4.tcp_mem|$(( r * 28 )) $(( r * 38 )) $(( r * 51 ))|tres"; fi
}
leg_red_off() {   # lo que subio el modo vuelve al valor que tenia el sistema; netopt_apply pone despues los suyos
  local k v
  for k in net.core.somaxconn net.ipv4.tcp_max_syn_backlog net.ipv4.tcp_mem net.netfilter.nf_conntrack_max; do
    v=$(sed -n "s/^${k//./\\.}=//p" "$NETOPT_ORIG" 2>/dev/null | head -1)
    [[ -z $v ]] || sysctl -qw "$k=$v" >> "$LOG" 2>&1
  done
}

# Parte de CPU de cada servicio cuando no alcanza para todos (por defecto 100). Con CPU libre no cambia nada. Se cambia en
# marcha, sin reiniciar. set-property lo guarda en /etc/systemd/system.control: no toca las unidades.
LEG_CPU=(udp-custom:400 v2ray:400 vps-ws:400 vps-badvpn:400 vps-stunnel:200 vps-sslws:200 vps-wsepro:200 vps-socks:200
         vps-dropbear:200 vps-hcr:200 vps-hcrssh:200 ssh:200)
leg_pesos() {   # on | off
  local x u w n=0 d=/etc/systemd/system.control
  for x in "${LEG_CPU[@]}"; do
    u=${x%:*}; w=${x#*:}
    if [[ $1 == on ]]; then
      unit_file "$u" && ! grep -qsx "CPUWeight=$w" "$d/$u.service.d/50-CPUWeight.conf" || continue
      systemctl set-property "$u.service" "CPUWeight=$w" >> "$LOG" 2>&1
    elif [[ -e $d/$u.service.d/50-CPUWeight.conf ]]; then
      rm -f "${d:?}/${u:?}.service.d/50-CPUWeight.conf"; rmdir "${d:?}/${u:?}.service.d" 2>/dev/null; n=1
    fi
  done
  (( n )) && systemctl daemon-reload
  return 0
}

leg_activar() {   # prepara el VPS para LEG_N personas. Se puede repetir: solo cambia (y reinicia) lo que falte
  local k
  panel_lock
  echo "$LEG_N" > "$LEG_ON"; chmod 600 "$LEG_ON"
  rm -f "${BASE:?}/motor.off.v2ray"
  info "Preparando el VPS para $LEG_N personas a la vez..."
  netopt_apply quiet
  log_use legendario "Preparar el VPS para $LEG_N personas"
  ok "Red: colas, conntrack y memoria TCP ampliadas"
  cfg_ssh && ok "SSH: admite $(ssh_entradas 1) entradas a la vez"
  for k in ws socks wsepro ssl hcr; do apply_proto "$k" >/dev/null 2>&1; done
  if proto_installed dropbear; then ok "WebSocket y SSL: con poca RAM pasan a Dropbear"
  else warn "Sin Dropbear cada persona gasta mucha mas RAM: instalalo."; fi
  if proto_installed v2ray; then
    apply_proto v2ray
    grep -qs "^ExecStart=$V2BIN7 " "$V2DROP" && ok "V2Ray: filtro contra repeticiones ampliado"
    ! v2_vless_on || ok "V2Ray: VLESS en el puerto $PORT_VLESS"
  fi
  leg_pesos on
  ok "CPU: UDP Custom, V2Ray y WebSocket no se frenan entre si"
  fw_sync
  panel_unlock
  for k in udp v2ray ws; do proto_installed "$k" || info "Falta instalar $(proto_label "$k") (PREPARACION DEL SISTEMA)."; done
  return 0
}

leg_desactivar() {   # todo vuelve a quedar como lo deja el panel sin el modo. Los usuarios no cambian
  local k
  panel_lock
  rm -f "${LEG_ON:?}"
  log_use legendario "Quitar la preparacion para $LEG_N personas"
  leg_red_off
  netopt_on && netopt_apply quiet
  log_use legendario "Quitar la preparacion (servicios)"
  cfg_ssh
  for k in ws socks wsepro ssl hcr v2ray; do apply_proto "$k" >/dev/null 2>&1; done
  leg_pesos off
  rm -f "${V2BIN7:?}" "${BASE:?}/motor.off.v2ray"
  save_ports
  fw_sync
  panel_unlock
  return 0
}

leg_check() {   # V2Ray se actualizo por fuera del panel: su copia ampliada se hace de nuevo (si no, seguiria con la version vieja)
  leg_on && [[ -s $V2BIN7 && /usr/local/bin/v2ray -nt $V2BIN7 ]] || return 0
  apply_proto v2ray >/dev/null 2>&1
}

leg_v2_id() { awk -F'|' -v u="$1" '$1 == u { print $2; exit }' "$V2DB" 2>/dev/null; }   # usuario -> uuid de su cuenta V2Ray
leg_v2_alta() {   # usuario fecha  ->  crea su cuenta V2Ray si no la tiene (sin V2Ray instalado no hace nada)
  local f=$2
  [[ -f $V2CFG && -z $(leg_v2_id "$1") ]] || return 0
  [[ $f == "$NUNCA" ]] && f=-
  /usr/local/bin/vps-v2user crea "$1" "$(< /proc/sys/kernel/random/uuid)" "$f" >> "$LOG" 2>&1 ||
    { err "No se pudo crear su cuenta de V2Ray"; return 1; }
}
leg_v2_altas() {   # al instalar V2Ray: los usuarios legendarios que ya habia tambien entran por V2Ray
  local u e
  while IFS='|' read -r u _ e _; do leg_v2_alta "$u" "$e"; done < <(leg_lines)
  return 0
}
leg_v2_fecha() {   # usuario fecha  ->  su cuenta V2Ray vence el mismo dia
  local f=$2
  [[ $f == "$NUNCA" ]] && f=-
  [[ -z $(leg_v2_id "$1") ]] || /usr/local/bin/vps-v2user renueva "$1" "$f" >> "$LOG" 2>&1
}

fecha_ok() {   # texto  ->  FECHA=AAAA-MM-DD si es una fecha real y futura (31/12/2027, 31-12-27 o 2027-12-31); si no, MSG
  local d m a
  MSG=''
  if [[ $1 =~ ^([0-9]{1,2})[/.-]([0-9]{1,2})[/.-]([0-9]{2}|[0-9]{4})$ ]]; then
    d=${BASH_REMATCH[1]}; m=${BASH_REMATCH[2]}; a=${BASH_REMATCH[3]}; (( ${#a} == 2 )) && a=20$a
  elif [[ $1 =~ ^([0-9]{4})[/.-]([0-9]{1,2})[/.-]([0-9]{1,2})$ ]]; then
    a=${BASH_REMATCH[1]}; m=${BASH_REMATCH[2]}; d=${BASH_REMATCH[3]}
  else MSG="Escribe la fecha asi: 31/12/2027 (dia/mes/ano)"; return 1; fi
  printf -v FECHA '%04d-%02d-%02d' "$(( 10#$a ))" "$(( 10#$m ))" "$(( 10#$d ))"
  [[ $(date -u -d "$FECHA" +%F 2>/dev/null) == "$FECHA" ]] || { MSG="Esa fecha no existe: $1"; return 1; }
  [[ $FECHA > $(date -u +%F) ]] || { MSG="La fecha tiene que ser posterior a hoy"; return 1; }
  [[ $FECHA < 2100-01-01 ]] || { MSG="Es muy lejana: para eso elige SIN LIMITE"; return 1; }
  return 0
}
fecha_txt() {   # AAAA-MM-DD -> "31/12/2027 (365 dias)" o "NUNCA (SIN LIMITE)"
  local now DL
  [[ $1 == "$NUNCA" ]] && { echo "NUNCA (SIN LIMITE)"; return; }
  printf -v now '%(%s)T' -1; days_left "$1" "$now"
  if (( DL < 0 )); then echo "VENCIDO EL ${1:8:2}/${1:5:2}/${1:0:4}"
  else echo "${1:8:2}/${1:5:2}/${1:0:4} ($DL dias)"; fi
}

leg_pide_fecha() {   # pregunta el vencimiento y lo deja en FECHA (AAAA-MM-DD o NUNCA); 3 = volver
  local o='' x=''
  section "VENCIMIENTO"
  item 1 "SIN LIMITE (NO VENCE NUNCA)" "$GRN"
  item 2 "ELEGIR UNA FECHA (DIA/MES/ANO)"
  item 3 "POR DIAS DESDE HOY"
  menu_end VOLVER "$BTN_REDW"
  while :; do
    ask o u || return 3
    case $o in
      0) return 3 ;;
      1) FECHA=$NUNCA; return 0 ;;
      2) rd0 "FECHA DE VENCIMIENTO (EJ: 31/12/2027): " x || return 3
         fecha_ok "${x//[[:space:]]/}" && return 0
         err "$MSG" ;;
      3) rd_def0 "DIAS DE VALIDEZ [30]:" x 30 || return 3
         if [[ $x =~ ^[0-9]{1,5}$ ]] && (( 10#$x > 0 )) && fecha_ok "$(date -d "+$(( 10#$x )) days" +%F)"; then return 0; fi
         err "${MSG:-Dias invalidos}" ;;
    esac
  done
}

leg_ofrece() {   # tras crear el primero: preparar el VPS
  local c=''
  leg_on && return 0
  section "PREPARAR EL VPS PARA $LEG_N PERSONAS"
  echo " Sin esto el usuario funciona, pero con cientos de"
  echo " personas a la vez iria lento y muchas no entrarian."
  echo " V2Ray se reinicia una vez (UDP Custom, solo si hace"
  echo " falta): los conectados vuelven a entrar solos."
  [[ ! -f $BASE/netopt.off ]] || info "Se activa tambien OPTIMIZAR RED (17)."
  menu_end "AHORA NO" "$BTN_REDW"
  rd "PREPARARLO AHORA? (S/n): " c
  [[ $c == [nN0]* ]] && { warn "Se puede hacer despues con la opcion 8."; return 0; }
  if ! proto_installed dropbear; then
    warn "Dropbear no esta instalado: por WebSocket cada"
    warn "persona gastaria hasta 10 veces mas RAM."
    rd "INSTALAR DROPBEAR? (S/n): " c
    [[ $c == [nN0]* ]] || inst_dropbear
  fi
  leg_activar
}

leg_clave_ok() {   # UDP Custom se escribe en la app como ip:puertos@usuario:clave: esos signos la partirian
  [[ $1 =~ ^[^[:space:]\|:@]+$ ]] || { err "Sin espacios ni los signos | : @"; return 1; }
}
clave_azar() { head -c 512 /dev/urandom | LC_ALL=C tr -dc 'a-km-zA-HJ-NP-Z2-9' | cut -c1-10; }   # sin l, I, O, 0 ni 1: se confunden al copiarla

leg_crear() {
  local u='' cl='' def=$LEG_USER gen n=2
  v2_sync
  while id "$def" >/dev/null 2>&1 || grep -qs "^$def|" "$USERDB" "$V2DB"; do def=$LEG_USER$n; n=$(( n + 1 )); done
  menu_end1 VOLVER "$BTN_REDW"
  rd_def0 "NOMBRE DE USUARIO [$def]:" u "$def" || return 3
  valid_name "$u" || { err "Usuario invalido (3-31 caracteres: a-z 0-9 _ -)"; return 1; }
  if id "$u" >/dev/null 2>&1 || grep -q "^$u|" "$USERDB"; then err "El usuario ya existe"; return 1; fi
  if grep -q "^$u|" "$V2DB"; then err "Ya hay una cuenta V2Ray con ese nombre"; return 1; fi
  gen=$(clave_azar)
  rd_def0 "CONTRASENA [$gen]:" cl "$gen" || return 3
  leg_clave_ok "$cl" || return 1
  leg_pide_fecha || return 3
  log_use legendario "Crear $u"
  acct_make "$u" "$cl" "$FECHA" || { err "No se pudo crear el usuario"; userdel -f "$u" 2>/dev/null; return 1; }
  px_del "$u"
  if ! db_add "$USERDB" "$u|$cl|$FECHA|0" || ! db_add "$LEG_DB" "$u"; then
    userdel -f "$u" 2>/dev/null; db_filter "$USERDB" awk -F'|' -v u="$u" '$1 != u'
    err "No se pudo guardar $u en la base del panel; no se creo."; return 1
  fi
  chmod 600 "$LEG_DB"
  leg_v2_alta "$u" "$FECHA"
  if ! leg_on; then
    ok "Usuario $u creado"
    leg_ofrece
    [[ -t 1 ]] && pause
  fi
  leg_ver "$u" "USUARIO LEGENDARIO CREADO!"
}

leg_pick() {   # deja en PICK el usuario legendario elegido (si solo hay uno, ese); 3 = volver
  local l; l=$(leg_lines)
  PICK=''
  [[ -n $l ]] || { warn "Todavia no hay ningun usuario legendario."; return 1; }
  [[ $l == *$'\n'* ]] || { PICK=${l%%|*}; return 0; }
  acct_table <(printf '%s\n' "$l") ssh
  pick_ask
}

leg_ver() {   # usuario [titulo]  ->  todos sus datos, listos para copiar en la app
  local u=$1 cl='' e='' id h c='' FW=24
  ports_fresh
  IFS='|' read -r _ cl e _ < <(grep -m1 "^$u|" "$USERDB")
  [[ -n $e ]] || { err "Usuario no encontrado"; return 1; }
  if [[ -f $V2CFG && -z $(leg_v2_id "$u") ]]; then         # se borro desde el menu de V2Ray, o V2Ray se instalo por fuera
    rd "$u NO TIENE CUENTA V2RAY. CREARLA? (S/n): " c
    [[ $c == [nN0]* ]] || leg_v2_alta "$u" "$e"
  fi
  id=$(leg_v2_id "$u"); h=$(get_host)
  show_ssh_info "$u" "$cl" "$e" "SIN LIMITE" "$(fecha_txt "$e")" "${2:-USUARIO LEGENDARIO}"
  if proto_installed udp; then
    printf ' %sUDP CUSTOM:%s\n %s%s:1-65535@%s:%s%s\n' "$BLU" "$RST" "$GRN" "$h" "$u" "$cl" "$RST"
  fi
  [[ -f $V2CFG ]] || { info "V2Ray no esta instalado: al instalarlo tambien entrara por ahi."; return 0; }
  [[ -n $id ]] || return 0
  grep -qsF "$id" "$V2CFG" || leg_v2_fecha "$u" "$e"           # alguien la quito de V2Ray por fuera del panel: vuelve a entrar
  section "V2RAY (VMESS)"
  field "PUERTO:" "$PORT_V2RAY"
  field "RED:" "ws"
  v2_tls_active && field "TLS:" "SI (SNI: $h)"
  field "PATH:" "$V2PATH"
  printf ' %sUUID:%s\n %s\n' "$BLU" "$RST" "$id"
  printf ' %sENLACE:%s\n %s\n\n' "$BLU" "$RST" "$(v2_link "$u" "$id")"
  v2_prueba "$id"
  if v2_vless_on; then
    section "V2RAY (VLESS)"
    printf ' %s\n\n' "$(v2_vless_link "$u" "$id")"
    port_entra vless "$PORT_VLESS"
  fi
  return 0
}

leg_vence() {
  local u e
  leg_pick || return $?
  u=$PICK; e=$(awk -F'|' -v u="$u" '$1 == u { print $3; exit }' "$USERDB")
  field "USUARIO:" "$u"
  field "VENCE:" "$(fecha_txt "$e")"
  leg_pide_fecha || return 3
  log_use legendario "Vencimiento de $u: $FECHA"
  acct_renew "$u" "$FECHA" || { err "No se pudo cambiar el vencimiento"; return 1; }
  if [[ $FECHA == "$NUNCA" ]]; then ok "$u ya no vence nunca"
  else ok "$u vence el $(fecha_txt "$FECHA")"; info "Deja de funcionar ese dia a las 00:00 UTC."; fi
}

leg_clave() {
  local u cl='' c='' gen e id
  leg_pick || return $?
  u=$PICK
  field "USUARIO:" "$u"
  menu_end VOLVER "$BTN_REDW"
  gen=$(clave_azar)
  rd_def0 "NUEVA CONTRASENA [$gen]:" cl "$gen" || return 3
  leg_clave_ok "$cl" || return 1
  id=$(leg_v2_id "$u")
  if [[ -n $id ]]; then
    rd "CAMBIAR TAMBIEN SU ENLACE DE V2RAY? (s/N): " c
    [[ $c == 0 ]] && return 3
    [[ $c == [sS]* ]] || id=''
  fi
  rd "DESCONECTAR A LOS QUE USAN LA ANTERIOR? (S/n): " c
  [[ $c == 0 ]] && return 3
  log_use legendario "Clave de $u"
  set_pass "$u" "$cl" && db_set "$u" 2 "$cl" || { err "No se pudo cambiar la contrasena"; return 1; }
  if [[ -n $id ]]; then
    e=$(awk -F'|' -v u="$u" '$1 == u { print $3; exit }' "$USERDB")
    /usr/local/bin/vps-v2user borra "$u" >> "$LOG" 2>&1 && leg_v2_alta "$u" "$e"
  fi
  ok "Nueva contrasena de $u: $cl"
  if [[ $c != [nN]* ]]; then spin "Desconectando" leg_cut "$u"; ok "Todos tienen que entrar con la nueva"; fi
  [[ -z $id ]] || info "Reparte tambien el enlace nuevo (opcion 2)."
  return 0
}

leg_borrar() {
  local c=''
  leg_pick || return $?
  field "USUARIO:" "$PICK"
  warn "Se borra tambien su cuenta de V2Ray y se desconecta"
  warn "a todos los que lo usan. UDP Custom y V2Ray se"
  warn "reinician: los demas usuarios vuelven a entrar solos."
  menu_end VOLVER "$BTN_REDW"
  rd "ELIMINAR $PICK? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  ssh_remove "$PICK"
}

udp_users() {   # usuario -> moviles suyos conectados ahora por UDP Custom (segun su registro desde que arranco)
  local i; i=$(systemctl show -p InvocationID --value udp-custom 2>/dev/null)
  is_on udp && [[ -n $i ]] || { echo 0; return; }
  journalctl -q "_SYSTEMD_INVOCATION_ID=$i" -n 500000 -o cat --no-pager 2>/dev/null | awk -v u="[user:$1]" '
    match($0, /\[src:[^]]+\]/) { s = substr($0, RSTART, RLENGTH)
      if (/Client connected/) { if (index($0, u)) on[s] = 1 } else if (/Client disconnected/) delete on[s] }
    END { n = 0; for (s in on) n++; print n }'
}

leg_conectados() {
  local u n=0 o=0 d=0 x nv ni p FW=22
  leg_pick || return $?
  u=$PICK
  info "Contando..."
  n=$(/usr/local/bin/vps-sessions 2>/dev/null | awk -v u="$u" '$1 == u { n++ } END { print n + 0 }')
  d=$(udp_users "$u")
  for x in server server-udp; do nv=$(grep -cs "^CLIENT_LIST,$u," "/run/openvpn-server/status-$x.log"); o=$(( o + ${nv:-0} )); done
  p="sport = :$PORT_V2RAY"; v2_vless_on && p+=" or sport = :$PORT_VLESS"
  read -r nv ni < <(ss -Htn state established "( $p )" 2>/dev/null |
    awk '{ a = $4; sub(/:[0-9]+$/, "", a); if (!(a in v)) { v[a]; k++ } } END { print NR + 0, k + 0 }')
  sub_header "CONECTADOS AHORA: ${u^^}"
  field "SSH, WEBSOCKET Y SSL:" "$n" "$GRN"
  field "UDP CUSTOM:" "$d" "$GRN"
  (( o )) && field "OPENVPN:" "$o" "$GRN"
  field "TOTAL:" "$(( n + d + o )) personas" "$LYE"
  if is_on v2ray; then
    line_dash
    field "V2RAY (TODOS):" "$nv conexiones, $ni IP" "$GRN"
    echo " V2Ray no dice de quien es cada conexion, y una app"
    echo " abre varias por persona."
  fi
  line_eq
  sys_stats
  field "CPU EN USO:" "$CPU_P%"
  field "RAM LIBRE:" "$RAM_F de $RAM_T"
}

leg_capacidad() {   # que tiene este VPS para LEG_N personas y que le falta
  local r n sw a x y c='' st
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=0
  n=$(nproc 2>/dev/null || echo 1)
  read -r _ a sw < <(mem_line)
  section "PARA $LEG_N PERSONAS A LA VEZ"
  if (( r < 1500 )); then st=bad; elif (( r < 3000 )); then st=warn; else st=ok; fi
  nline "RAM:" "$(fmt_mb "$r") (ideal 4Gi)" "$st"
  if (( n < 2 )); then st=warn; else st=ok; fi    # medido con 770 Mbps: entre 0,2 (WebSocket) y 0,6 nucleos (UDP Custom, Dropbear)
  nline "CPU:" "$n nucleos (minimo 2)" "$st"
  if (( sw > 0 )); then nline "SWAP:" "$(fmt_mb "$sw")" ok
  elif (( r < 3000 )); then nline "SWAP:" "sin swap (activa el 18)" warn
  else nline "SWAP:" "no hace falta" ok; fi
  if leg_on; then nline "MODO $LEG_N:" "activado" ok; else nline "MODO $LEG_N:" "apagado (opcion 8)" bad; fi
  x=$(ssh_entradas 1)
  if (( ${x:-0} >= LEG_N )) && ssh_cabe; then st=ok; else st=bad; fi
  nline "SSH DIRECTO:" "${x:-?} entradas a la vez" "$st"
  x=$(sysv net.core.somaxconn); if (( ${x:-0} >= LEG_N * 10 )); then st=ok; else st=warn; fi
  nline "COLAS DE RED:" "${x:-?} por servicio" "$st"
  x=$(sysv net.netfilter.nf_conntrack_max); y=$(sysv net.netfilter.nf_conntrack_count)
  if [[ $x =~ ^[0-9]+$ ]]; then
    if (( x < LEG_N * 200 )); then st=warn; else st=ok; fi
    nline "CONNTRACK:" "${y:-?} de $x" "$st"
  fi
  if proto_installed dropbear; then nline "DROPBEAR:" "instalado (ahorra RAM)" ok; else nline "DROPBEAR:" "no instalado" warn; fi
  if proto_installed v2ray; then
    if grep -qs "^ExecStart=$V2BIN7 " "$V2DROP"; then nline "V2RAY VMESS:" "filtro ampliado" ok
    else nline "V2RAY VMESS:" "filtro de fabrica" warn; fi
    ! v2_vless_on || nline "V2RAY VLESS:" "puerto $PORT_VLESS" ok
  fi
  section "RAM PARA $LEG_N PERSONAS (APROX.)"       # MB por persona medidos con lineas lentas, que son las que mas gastan
  prow "UDP CUSTOM" "$(fmt_mb "$(( LEG_N * 7 / 10 ))")" "WEBSOCKET" "$(fmt_mb "$(( LEG_N / 2 ))")"
  ! proto_installed v2ray || prow "V2RAY VMESS" "$(fmt_mb "$(( LEG_N * 14 / 10 ))")"
  prow "LIBRE AHORA" "$(fmt_mb "${a:-0}")"
  line_eq
  echo " Lo demas lo pone la linea del VPS: se reparte entre"
  echo " todos los que descargan en ese momento."
  menu_end VOLVER "$BTN_REDW"
  rd "MEDIR LA LINEA AHORA (USA ~35 MB)? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  net_speed
  [[ ${NET_DOWN%%.*} =~ ^[1-9][0-9]*$ ]] || return 0
  field "POR PERSONA:" "$(awk -v b="$NET_DOWN" -v n="$LEG_N" 'BEGIN { printf "%.1f Mbps si las %d descargan a la vez", b * 8 / 1000000 / n, n }')"
}

leg_modo() {
  local c=''
  if leg_on; then
    field "MODO $LEG_N:" "ACTIVADO" "$GRN"
    echo " Si lo quitas, los usuarios legendarios siguen, pero"
    echo " el VPS deja de estar preparado para tanta gente."
    echo " V2Ray se reinicia una vez. Los enlaces VMESS siguen"
    if v2_vless_on; then echo " sirviendo; los VLESS, no."; else echo " sirviendo."; fi
    menu_end "VOLVER" "$BTN_REDW"
    rd "QUITARLO? (s/N): " c
    [[ $c == [sS]* ]] || return 3
    spin "Quitando la preparacion" leg_desactivar
    ok "Modo de $LEG_N personas DESACTIVADO"
  else
    field "MODO $LEG_N:" "APAGADO" "$RED"
    leg_ofrece
  fi
}

menu_legend() {   # PREPARACION DEL SISTEMA > USUARIO LEGENDARIO
  local o l ON_W=33
  while :; do
    sub_header "USUARIO LEGENDARIO" "$LYE"
    l=$(leg_lines)
    if [[ -n $l ]]; then acct_table <(printf '%s\n' "$l") ssh
    else echo " Un usuario sin limite de conexiones, para que lo usen"
         echo " unas $LEG_N personas a la vez, con fecha de"
         echo " vencimiento o sin ella."; fi
    line_eq
    item 1 "CREAR USUARIO LEGENDARIO" "$GRN"
    item 2 "VER SUS DATOS Y ENLACES"
    item 3 "CAMBIAR VENCIMIENTO (FECHA O SIN LIMITE)"
    item 4 "CAMBIAR CONTRASENA"
    item 5 "ELIMINAR USUARIO LEGENDARIO" "$RED"
    line_dash
    item 6 "CONECTADOS AHORA"
    item 7 "CAPACIDAD DE ESTE VPS"
    item_on 8 "VPS PREPARADO PARA $LEG_N A LA VEZ" leg_on
    menu_end VOLVER "$BTN_REDW"
    ask o u || return
    case $o in
      1) sub_header "CREAR USUARIO LEGENDARIO";     leg_crear;      [[ $? == 3 ]] && continue ;;
      2) sub_header "DATOS DEL USUARIO LEGENDARIO"; leg_pick && leg_ver "$PICK"; [[ $? == 3 ]] && continue ;;
      3) sub_header "CAMBIAR VENCIMIENTO";          leg_vence;      [[ $? == 3 ]] && continue ;;
      4) sub_header "CAMBIAR CONTRASENA";           leg_clave;      [[ $? == 3 ]] && continue ;;
      5) sub_header "ELIMINAR USUARIO LEGENDARIO";  leg_borrar;     [[ $? == 3 ]] && continue ;;
      6) sub_header "CONECTADOS AHORA";             leg_conectados; [[ $? == 3 ]] && continue ;;
      7) sub_header "CAPACIDAD DE ESTE VPS";        leg_capacidad;  [[ $? == 3 ]] && continue ;;
      8) sub_header "VPS PREPARADO PARA $LEG_N PERSONAS"; leg_modo;  [[ $? == 3 ]] && continue ;;
      0) return ;;
      *) continue ;;
    esac
    pause
  done
}

# ------------------------------ Protocolos ----------------------------
pget() { local v=${PVAR[$1]}; printf '%s' "${!v}"; }

proto_installed() {
  case $1 in
    openvpn)   [[ -f $OVPN_DIR/server.conf || -f /etc/openvpn/server.conf ]] ;;
    ovpnudp)   [[ -f $OVPN_DIR/server-udp.conf ]] ;;
    wireguard) [[ -f $WG_CONF ]] ;;
    *)         unit_file "${SVC[$1]}" ;;
  esac
}

save_ports() {
  local k
  {
    for k in "${PORT_KEYS[@]}"; do echo "${PVAR[$k]}=$(pget "$k")"; done
    echo "V2PATH=$V2PATH"
    ! leg_on || echo "PORT_VLESS=$PORT_VLESS"
  } > "$BASE/ports.conf"
  ports_seen
}

ports_seen() { PORTS_TXT=''; [[ ! -f $BASE/ports.conf ]] || IFS= read -rd '' PORTS_TXT < "$BASE/ports.conf"; return 0; }
ports_fresh() {   # otra sesion del panel cambio los puertos: esta toma los nuevos (si no, daria enlaces viejos o los pondria otra vez)
  local antes=${PORTS_TXT:-}
  ports_seen
  [[ $PORTS_TXT == "$antes" ]] || load_ports
}

load_ports() {   # lee /etc/vpspanel/ports.conf validando cada linea
  local l k v h=''
  ports_seen
  if [[ -f $BASE/ports.conf ]]; then
    while IFS= read -r l; do
      k=${l%%=*}; v=${l#*=}
      case $k in
        PORT_DROPBEAR|PORT_SSL|PORT_BADVPN|PORT_WS|PORT_SQUID|PORT_V2RAY|PORT_UDP|PORT_SLOWDNS|\
        PORT_SOCKS|PORT_WSEPRO|PORT_OVPN|PORT_OVPNUDP|PORT_WG|PORT_PSIPHON|PORT_HCR|PORT_VLESS)
          if [[ $v =~ ^[0-9]{1,5}$ ]] && (( 10#$v >= 1 && 10#$v <= 65535 )); then
            [[ $k == PORT_HCR ]] && h=1
            printf -v "$k" '%s' "$(( 10#$v ))"
          fi ;;
        V2PATH) [[ $v =~ ^/[A-Za-z0-9._~/-]{1,40}$ ]] && V2PATH=$v ;;
      esac
    done < "$BASE/ports.conf"
  fi
  # OpenVPN y WireGuard: manda el puerto que tiene su configuracion real
  local V
  ovpn_port_v; PORT_OVPN=$V
  ovpnudp_port_v; PORT_OVPNUDP=$V
  wg_port_v; PORT_WG=$V
  # HCR sin puerto elegido todavia (llego en la 4.2.0): si el 8888 ya es de otro protocolo de este VPS, el siguiente libre
  if [[ -z $h ]]; then
    l=" $SSH_PORT $(( PORT_PSIPHON + 1 )) "
    for k in "${PORT_KEYS[@]}"; do [[ $k == hcr ]] || is_udp_key "$k" || { v=${PVAR[$k]}; l+="${!v} "; }; done
    while [[ $l == *" $PORT_HCR "* ]]; do PORT_HCR=$(( PORT_HCR + 1 )); done
  fi
  return 0
}

is_udp_key() { [[ $1 == udp || $1 == slowdns || $1 == wireguard || $1 == ovpnudp ]]; }

key_ports() {   # clave -> puertos que ocupa (Psiphon usa dos)
  local p; p=$(pget "$1")
  if [[ $1 == psiphon ]]; then echo "$p $(( p + 1 ))"; else echo "$p"; fi
}

port_check() {   # clave puerto -> 0 si sirve (deja el numero en PCHK); si no, el motivo en MSG
  local k=$1 p=$2 o q x
  if ! [[ $p =~ ^[0-9]{1,5}$ ]] || (( 10#$p < 1 || 10#$p > 65535 )); then MSG="Puerto invalido (1-65535)."; return 1; fi
  p=$(( 10#$p ))
  [[ $k == psiphon ]] && (( p == 65535 )) && { MSG="Psiphon usa este puerto y el siguiente."; return 1; }
  for o in "${PORT_KEYS[@]}" $(v2_vless_on && echo vless); do
    [[ $o == "$k" ]] && continue
    if { is_udp_key "$o" && is_udp_key "$k"; } || { ! is_udp_key "$o" && ! is_udp_key "$k"; }; then
      for x in $(key_ports "$o"); do
        for q in $p $( [[ $k == psiphon ]] && echo $(( p + 1 )) ); do
          if (( x == q )); then MSG="Ya lo usa ${o^^}: cambia antes el suyo."; return 1; fi
        done
      done
    fi
  done
  if ! is_udp_key "$k" && { (( p == SSH_PORT )) || { [[ $k == psiphon ]] && (( p + 1 == SSH_PORT )); }; }; then
    MSG="Es el puerto SSH del servidor."; return 1
  fi
  if is_udp_key "$k" && (( p == 53 )); then MSG="El 53/udp lo usa SlowDNS para recibir las consultas."; return 1; fi
  PCHK=$p
  (( p == $(pget "$k") )) && return 0                       # sin cambios
  for q in $p $( [[ $k == psiphon ]] && echo $(( p + 1 )) ); do
    if is_udp_key "$k"; then
      if listening "$q" udp; then MSG="El puerto UDP $q ya esta en uso por $(port_owner "$q" udp)."; return 1; fi
    elif port_busy "$q"; then
      MSG="El puerto $q ya esta en uso por $(port_owner "$q" tcp)."; return 1
    fi
  done
  return 0
}

port_set() { printf -v "${PVAR[$1]}" '%s' "$2"; save_ports; }

# Sin registrar cada conexion en el journal y sin cortar a los 5 minutos las inactivas (avisos de apps).
# Solo agrega lo que no este puesto y solo si V2Ray acepta la configuracion resultante.
v2_tune() {
  local t rc=1
  [[ -f $V2CFG ]] && command -v jq >/dev/null 2>&1 || return 1
  v2_leg && rc=0
  if [[ -n ${RAM_NEW:-} ]] && ! jq -e --argjson b "$(v2_buf)" '.policy.levels["0"].bufferSize == $b' "$V2CFG" >/dev/null 2>&1; then
    v2_edit --argjson b "$(v2_buf)" '.policy.levels["0"].bufferSize = $b' && rc=0
  fi
  jq -e '.log.access != null and .policy.levels["0"].bufferSize != null and (.api != null or .routing != null)' "$V2CFG" >/dev/null 2>&1 && return $rc
  t=$(mktemp --suffix=.json) || return 1
  if jq --argjson b "$(v2_buf)" '.log.access //= "none" | .policy //= {"levels":{"0":{"connIdle":900,"uplinkOnly":5,"downlinkOnly":10}}}
         | .policy.levels["0"].bufferSize //= $b
         | if .api == null and .routing == null then .api = {"tag":"api","services":["HandlerService"]}
             | .routing = {"rules":[{"type":"field","inboundTag":["api"],"outboundTag":"api"}]} | .inbounds[0].tag = "vmess"
             | .inbounds += [{"tag":"api","listen":$s,"protocol":"dokodemo-door","settings":{"address":"127.0.0.1","network":"unix"}}]
           else . end' --arg s "$V2API" "$V2CFG" > "$t" 2>/dev/null && [[ -s $t ]] && V2CFG=$t v2_test >/dev/null 2>&1; then
    cat "$t" > "$V2CFG" && rc=0                           # cat: conserva permisos
  fi
  rm -f "$t"
  return $rc
}
v2_apply() {   # puerto y path de V2Ray en su config (sin tocar las cuentas)
  [[ -f $V2CFG ]] || return 0
  local t; t=$(mktemp)
  if jq --argjson p "$PORT_V2RAY" --arg w "$V2PATH" \
       '.inbounds[0].port=$p | .inbounds[0].streamSettings.wsSettings.path=$w' "$V2CFG" > "$t"; then
    cat "$t" > "$V2CFG"
  fi
  rm -f "$t"
  v2_test || return 1
  v2_tune
  v2_leg_unit
  svc_restart v2ray
  fw_sync
  v2_verify
}

apply_proto() {   # clave -> reescribe su configuracion con los puertos actuales (solo si esta instalado)
  local k=$1 was=1 keep=$LOG
  proto_installed "$k" || return 0
  is_on "$k" || was=0
  log_use "$k" "Aplicar configuracion"
  if (( was )); then apply_one "$k"; else NOSTART=1 apply_one "$k"; fi
  LOG=$keep
  return 0
}

apply_one() {
  case $1 in
    dropbear)  unit_dropbear ;;
    ssl)       conf_ssl ;;
    badvpn)    unit_badvpn ;;
    ws)        unit_ws ;;
    socks)     unit_socks ;;
    wsepro)    unit_wsepro ;;
    squid)     conf_squid ;;
    v2ray)     v2_apply ;;
    udp)       conf_udp ;;
    slowdns)   [[ -s $BASE/slowdns/ns ]] && unit_slowdns ;;
    openvpn)   [[ -f $OVPN_DIR/server.conf ]] && ovpn_conf ;;
    ovpnudp)   [[ -f $OVPN_DIR/server-udp.conf ]] && ovpnudp_conf ;;
    wireguard) wg_apply ;;
    psiphon)   psi_apply ;;
    hcr)       conf_hcr ;;
  esac
}

apply_chain() {   # clave -> la aplica y tambien a los que dependen de su puerto
  local d
  apply_proto "$1"
  case $1 in
    dropbear)        for d in ws socks wsepro ssl squid; do apply_proto "$d"; done ;;
    ws|socks|wsepro) apply_proto squid ;;
    openvpn)         for d in ws socks wsepro ssl squid udp; do apply_proto "$d"; done ;;
    slowdns|wireguard|ovpnudp) apply_proto udp ;;
    badvpn)          apply_proto psiphon ;;
  esac
  fw_sync
  return 0
}

proto_port() {   # clave
  local k=$1 v cur PORT_YA=''; cur=$(pget "$k")
  rd0 "Nuevo puerto para ${k^^} [$cur]: " v || return 3
  [[ -z $v ]] && { info "Sin cambios"; return 0; }
  port_check "$k" "$v" || { err "$MSG"; return 1; }
  [[ $PCHK == "$cur" ]] && { info "Sin cambios"; return 0; }
  port_igual "$k" "$PCHK" || { info "Sin cambios: sigue en el $cur"; return 0; }
  PORT_YA="$k $PCHK"
  port_set "$k" "$PCHK"
  ok "Puerto de ${k^^}: $PCHK"
  if proto_installed "$k"; then info "Aplicando (se reinician los servicios afectados)..."; apply_chain "$k"; fi
  [[ $k != v2ray ]] || v2_otro_puerto "$cur"
  return 0
}

v2_otro_puerto() {   # puerto de antes
  [[ -s $V2DB && -n $1 && $1 != "$PORT_V2RAY" ]] || return 0
  info "Copia otra vez los enlaces de V2Ray: los"
  info "de antes son del puerto $1 y no sirven."
}

ports_wizard() {   # pregunta el puerto de cada protocolo; ENTER conserva el actual; 0 vuelve sin guardar (3)
  local k v cur r
  local -a ch=()
  local -A was=()
  printf '\n %sENTER = conservar el valor actual.%s\n' "$BLU" "$RST"
  printf ' %s0 = volver sin guardar los cambios.%s\n' "$BLU" "$RST"
  menu_end
  for k in "${PORT_KEYS[@]}"; do
    cur=$(pget "$k")
    while :; do
      rd "$(printf '%-10s' "${k^^}") [$cur]: " v || return 1
      if [[ $v == 0 ]]; then                    # volver: lo cambiado en esta pantalla queda como estaba
        for r in "${ch[@]}"; do port_set "$r" "${was[$r]}"; done
        return 3
      fi
      [[ -z $v ]] && break
      if port_check "$k" "$v"; then
        [[ $PCHK == "$cur" ]] && break
        port_igual "$k" "$PCHK" || continue
        was[$k]=$cur; port_set "$k" "$PCHK"; cur=$PCHK; ch+=("$k")
        break
      fi
      warn "$MSG"
    done
  done
  ok "Puertos guardados"
  for k in "${ch[@]}"; do apply_chain "$k"; done
  v2_otro_puerto "${was[v2ray]:-}"
  return 0
}

ports_reset() {
  local k c v2=$PORT_V2RAY
  menu_end1
  rd "Restaurar los puertos por defecto? (s/N): " c
  [[ $c == [sS] ]] || return 3
  for k in "${PORT_KEYS[@]}"; do printf -v "${PVAR[$k]}" '%s' "${PDEF[$k]}"; done
  V2PATH=/v2ray
  if v2_vless_on; then PORT_VLESS=${PDEF[vless]}; v2_vless_libre; fi
  save_ports
  ok "Puertos restaurados"
  for k in dropbear ws socks wsepro squid ssl v2ray badvpn openvpn ovpnudp wireguard slowdns udp psiphon hcr; do apply_proto "$k"; done
  fw_sync
  v2_otro_puerto "$v2"
}

v2_path_set() {
  local np=''   # no puede llamarse "p": rd usa una variable local con ese nombre y la respuesta se perdia
  proto_installed v2ray || { err "V2Ray no esta instalado."; return 1; }
  rd0 "Nuevo path de V2Ray [$V2PATH]: " np || return 3
  [[ -z $np ]] && { info "Sin cambios"; return 0; }
  [[ $np == /* ]] || np="/$np"
  [[ $np =~ ^/[A-Za-z0-9._~/-]{1,40}$ ]] || { err "Path invalido (letras, numeros y . _ ~ - /)"; return 1; }
  V2PATH=$np; save_ports
  ok "Path de V2Ray: $V2PATH"
  apply_proto v2ray
  info "Vuelve a copiar los enlaces: Cuentas V2Ray > Listar."
}

slowdns_ns() {
  local ns
  [[ -x /usr/local/bin/dnstt-server ]] || { err "SlowDNS no esta instalado."; return 1; }
  info "NameServer actual: $(cat "$BASE/slowdns/ns" 2>/dev/null || echo -)"
  rd0 "Nuevo NameServer (NS), ej. ns.midominio.com: " ns || return 3
  [[ $ns =~ ^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || { err "NameServer invalido"; return 1; }
  echo "$ns" > "$BASE/slowdns/ns"
  log_use slowdns "Cambiar NameServer"
  unit_slowdns
}

pm_add() { act+=("$2"); item "${#act[@]}" "$1" "${3:-}"; }   # opcion numerada del administrador

proto_menu() {   # clave nombre   (administrador de un protocolo)
  local k=$1 nm=$2 o sub inst
  local -a act=()
  while :; do
    act=()
    if proto_installed "$k"; then inst=1; else inst=0; fi
    sub="PUERTO: $(svc_port "$k")"
    [[ $k == ws ]]       && sub+=" >> $SSH_PORT"
    [[ $k == wsepro ]]   && sub+=" >> $(wsepro_target)"
    [[ $k == v2ray ]]    && sub+="   PATH: $V2PATH" && v2_vless_on && sub+="   VLESS: $PORT_VLESS"
    [[ $k == slowdns ]]  && sub+="   NS: $(cat "$BASE/slowdns/ns" 2>/dev/null || echo -)"
    [[ $k == psiphon ]]  && sub+=" (OSSH)  $(( PORT_PSIPHON + 1 )) (MEEK)"
    [[ $k == openvpn ]]  && sub+="/$(ovpn_proto)"
    [[ $k == ovpnudp ]]  && sub+="/udp"
    [[ $k == ovpnudp ]] && veil_installed && sub+="   VEIL: $(veil_win)/udp"
    [[ $k == hcr ]] && { hcr_load; sub+=" >> $SSH_PORT   TRANSPORTE: ${HCR_MODO^^}"; }
    cls
    title "$nm MANAGER"
    center "$sub" "$LYE"
    line_eq
    if (( inst )); then
      act+=(toggle); item_on 1 "INICIAR/PARAR SERVICIO" is_on "$k"
    else
      pm_add "INSTALAR $nm" install "$GRN"
    fi
    line_dash
    pm_add "CAMBIAR PUERTO" port
    [[ $k == v2ray ]]   && pm_add "CAMBIAR PATH" path
    [[ $k == v2ray ]] && v2_vless_on && pm_add "CAMBIAR PUERTO DE VLESS" vless
    if [[ $k == v2ray ]] && (( inst )) && leg_on; then act+=(vlessmodo); item_on "${#act[@]}" "VLESS (OTRO PUERTO)" v2_vless_on; fi
    [[ $k == slowdns ]] && pm_add "CAMBIAR NAMESERVER" ns
    if (( inst )); then
      case $k in
        openvpn|ovpnudp) pm_add "VER ARCHIVO .OVPN" ovpnfile ;;
        wireguard) pm_add "AGREGAR CLIENTE" wgadd; pm_add "ELIMINAR CLIENTE" wgdel; pm_add "VER CLIENTES / QR" wglist ;;
        psiphon)   pm_add "VER SERVER ENTRY" psientry ;;
        hcr)       pm_add "CAMBIAR MODO DE TRANSPORTE" hcrmodo; pm_add "CAMBIAR MAX DOWNLOAD FRAME" hcrtrama
                   pm_add "CAMBIAR DOWNLOAD POLL TIMEOUT" hcrespera; pm_add "VER DATOS PARA HTTP CUSTOM" hcrdatos ;;
      esac
      if [[ $k == ovpnudp ]]; then                   # disfraz para redes moviles que cortan OpenVPN (opcional)
        if veil_installed; then
          pm_add "VER ARCHIVO .OVPN CON VEIL" veilfile
          pm_add "QUITAR DISFRAZ VEIL" veildel
        else
          pm_add "ACTIVAR DISFRAZ VEIL (DATOS MOVILES)" veilon "$GRN"
        fi
      fi
      line_dash
      pm_add "REPARAR / REINSTALAR" repair "$GRN"
      pm_add "VER REGISTRO Y DIAGNOSTICO" diag
      pm_add "DESINSTALAR" uninstall "$RED"
    fi
    menu_end
    ask o || return
    [[ $o == 0 ]] && return
    [[ $o =~ ^[0-9]+$ ]] && (( o >= 1 && o <= ${#act[@]} )) || continue
    case ${act[o-1]} in
      toggle|install) proto_action "$k" ;;
      port)      proto_port "$k" ;;
      path)      v2_path_set ;;
      vless)     v2_vless_port ;;
      vlessmodo) v2_vless_modo ;;
      ns)        slowdns_ns ;;
      ovpnfile)  if [[ $k == ovpnudp ]]; then ovpnudp_show; else ovpn_show; fi ;;
      veilon)    inst_veil ;;
      veilfile)  veil_show ;;
      veildel)   veil_uninstall; [[ $? == 3 ]] && continue ;;
      wgadd)     wg_add ;;
      wgdel)     wg_del ;;
      wglist)    wg_list ;;
      psientry)  psi_show ;;
      hcrmodo|hcrtrama|hcrespera) hcr_set "${act[o-1]#hcr}" ;;
      hcrdatos)  sub_header "DATOS PARA HTTP CUSTOM"; hcr_show ;;
      repair)    proto_repair "$k" ;;
      diag)      sub_header "DIAGNOSTICO: $nm"; proto_diag "$k" ;;
      uninstall) proto_uninstall "$k"; [[ $? == 3 ]] && continue ;;
    esac
    [[ $? == 3 ]] && continue                   # 0 = volver dentro de la accion: sin pedir ENTER
    pause
  done
}

# ------------------------------ Herramientas --------------------------
menu_view() {   # mostrar u ocultar partes de la pantalla principal
  local o ON_W=26
  while :; do
    sub_header "VISTA DEL PANEL"
    item_on 1 "MOSTRAR NOMBRE DEL VPS"        is_shown name
    item_on 2 "MOSTRAR DATOS DEL SERVIDOR"    is_shown server
    item_on 3 "MOSTRAR PUERTOS ACTIVOS"       is_shown services
    menu_end
    ask o || return
    case $o in
      1) toggle_hide name ;;
      2) toggle_hide server ;;
      3) toggle_hide services ;;
      0) return ;;
    esac
  done
}

# Celdas de la pantalla de preparacion del sistema (dos columnas, como la referencia)
scell() {   # variable numero texto [clave de protocolo]  ->  " [1]> TEXTO         [ON]"
  local ST=''
  [[ -n ${4:-} ]] && onoff is_on "$4"
  printf -v "$1" ' %s%4s%s%s>%s %s%-14s%s%s' "$GRN" "[$2]" "$RST" "$RED" "$RST" "$WHT" "$3" "$RST" "$ST"
}

qcell() {   # variable numero texto [comando [args]]  ->  " [11]> TEXTO  o"  (con comando: marca verde o roja en la columna del estado)
  local v=$1 n=$2 t=$3 pad=14 m
  shift 3
  if (( $# )); then
    if "$@"; then m=$GRN$MK_ON$RST; else m=$RED$MK_OFF$RST; fi
    pad=$(( 14 - ${#t} )); (( pad < 1 )) && pad=1
    printf -v m '%*s%s' "$pad" '' "$m"
  fi
  printf -v "$v" ' %s%4s%s%s>%s %s%s%s%s' "$GRN" "[$n]" "$RST" "$RED" "$RST" "$WHT" "$t" "$RST" "${m:-}"
}
qrow() { cols "0:$1" "26:$2"; }

swap_on() { local l=''; { read -r l; read -r l; } < /proc/swaps; [[ -n $l ]]; }     # la primera linea son los titulos

menu_system() {   # PREPARACION DEL SISTEMA: puertos activos, protocolos y configuraciones rapidas
  local o i h n a b ST
  while :; do
    svc_snapshot
    cls
    title "INFORMACION DEL SISTEMA Y PUERTOS ACTIVOS" "$YEL"
    ports_block
    section "MENU DE PROTOCOLOS"
    n=$MENU_N; h=$(( (n + 1) / 2 ))                  # izquierda 1..h, derecha h+1..n
    for (( i = 0; i < h; i++ )); do
      scell a $(( i + 1 )) "${PROTO_NAMES[i]}" "${PROTO_KEYS[i]}"
      if (( i + h < n )); then scell b $(( i + h + 1 )) "${PROTO_NAMES[i + h]}" "${PROTO_KEYS[i + h]}"
      else scell b 30 "OPENVPN UDP" ovpnudp; fi      # ultima fila: el hueco de la derecha es de OPENVPN UDP
      qrow "$a" "$b"
    done
    scell a 31 "HCR TUNNEL" hcr; cols "0:$a"
    section "CONFIGURACIONES RAPIDAS"
    qcell a 14 'CAMBIAR PUERTOS';          qcell b 19 'LIMPIAR CACHE/LOGS';                      qrow "$a" "$b"
    qcell a 15 'RESTAURAR PUERTOS';        qcell b 20 'CONFIGURAR IP DNS';                       qrow "$a" "$b"
    qcell a 16 'BANNER SSH';               qcell b 21 'GEN DOMI/CERT-SSL' test -s "$DOMAIN_F";   qrow "$a" "$b"
    qcell a 17 'OPTIMIZAR RED' netopt_on;  qcell b 22 'CLAVE Y ACCESO ROOT';                     qrow "$a" "$b"
    qcell a 18 'MEMORIA SWAP' swap_on;     qcell b 23 'REINICIAR SERVICIOS';                     qrow "$a" "$b"
    line_eq
    item 29 "USUARIO LEGENDARIO ($LEG_N A LA VEZ)" "$LYE"
    line_eq
    item 24 "NOMBRE DEL VPS"  "$DBL"
    item 25 "VISTA DEL PANEL" "$BLU"
    line_eq
    onoff autostart_on
    printf ' %s%4s%s %s>%s    %s VOLVER %s        %s%4s%s %s>%s %sAUTO-INICIAR%s %s\n' \
      "$GRN" "[0]" "$RST" "$RED" "$RST" "$BTN_RED" "$RST" \
      "$GRN" "[26]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$ST"
    onoff autodel_on
    printf ' %26s%s%4s%s %s>%s %sAUTO-ELIMINAR%s %s\n' '' \
      "$GRN" "[27]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$ST"
    onoff watchdog_on
    printf ' %26s%s%4s%s %s>%s %sAUTO-REPARAR%s %s\n' '' \
      "$GRN" "[28]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$ST"
    line_eq
    SVC_ON=()
    ask o || return
    case $o in
      0)  return ;;
      14) sub_header "CAMBIAR PUERTOS";        ports_wizard ;;
      15) sub_header "RESTAURAR PUERTOS";      ports_reset ;;
      16) sub_header "BANNER SSH";             cfg_banner; [[ $? == 3 ]] && continue ;;
      17) menu_netopt; continue ;;
      18) sub_header "MEMORIA SWAP";           cfg_swap ;;
      19) sub_header "LIMPIAR CACHE Y LOGS";   cfg_cache ;;
      20) sub_header "CONFIGURAR DNS";         cfg_dns ;;
      21) sub_header "DOMINIO Y CERTIFICADO";  cfg_domain ;;
      22) sub_header "CLAVE Y ACCESO ROOT";    cfg_root ;;
      23) sub_header "REINICIAR SERVICIOS";    restart_services ;;
      24) cfg_vpsname; continue ;;
      25) menu_view; continue ;;
      26) toggle_autostart ;;
      27) toggle_autodel ;;
      28) toggle_watchdog ;;
      29) menu_legend; continue ;;
      30) proto_menu ovpnudp "OPENVPN UDP"; continue ;;
      31) proto_menu hcr "HCR TUNNEL"; continue ;;
      *)  if [[ $o =~ ^[0-9]+$ ]] && (( o >= 1 && o <= MENU_N )); then
            proto_menu "${PROTO_KEYS[o-1]}" "${PROTO_NAMES[o-1]}"
          fi
          continue ;;
    esac
    [[ $? == 3 ]] && continue                   # 0 = volver dentro de la accion: sin pedir ENTER
    pause
  done
}

# ---------------------------------- Menu ------------------------------
fmt_mb_v() {   # variable MB -> 1.9Gi / 186Mi (redondeado como "free -h")
  local m=$2 t
  if (( m >= 1024 )); then t=$(( (m * 10 + 512) / 1024 )); printf -v "$1" '%d.%dGi' $(( t / 10 )) $(( t % 10 ))
  else printf -v "$1" '%dMi' "$m"; fi
}
fmt_mb() { local x; fmt_mb_v x "$1"; printf '%s' "$x"; }

sys_stats() {   # llena las variables de CPU y RAM que muestra header()
  local l1 a b c d mt=0 mu=0 mf=0 p
  read -r l1 _ < /proc/loadavg
  [[ -n ${CPU_N:-} ]] || CPU_N=$(nproc 2>/dev/null || echo 1)
  l1=${l1/./}; [[ $l1 =~ ^[0-9]+$ ]] || l1=0                  # carga en centesimas
  CPU_P=$(( 10#$l1 / CPU_N )); (( CPU_P > 100 )) && CPU_P=100
  while read -r a b c d _; do [[ $a == Mem: ]] && { mt=$b; mu=$c; mf=$d; }; done < <(free -m)
  fmt_mb_v RAM_T "$mt"; fmt_mb_v RAM_U "$mu"; fmt_mb_v RAM_F "$mf"
  p=$(( mt > 0 ? (mu * 20000 / mt + 1) / 2 : 0 ))            # porcentaje con 2 decimales
  printf -v RAM_P '%d.%02d' $(( p / 100 )) $(( p % 100 ))
}

# Servicios del bloque de puertos (en este orden) y como se llaman ahi
SHOW_KEYS=(badvpn dropbear ssh ssl v2ray ws socks wsepro udp squid slowdns openvpn ovpnudp wireguard psiphon hcr)
declare -A SHOW_LABEL=([badvpn]=BADVPN [dropbear]=DROPBEAR [ssh]=SSH [ssl]=SSL [v2ray]=V2RAY [ws]=WEBSOCKET
                       [socks]="SOCKS PY" [wsepro]=WS-EPRO [udp]=UDPCUSTOM [squid]=SQUID [slowdns]=SLOWDNS
                       [openvpn]=OPENVPN [ovpnudp]="OPENVPN UDP" [wireguard]=WIREGUARD [psiphon]=PSIPHON [hcr]=HCR)

svc_port_v() {   # clave -> V = puerto que se muestra (openvpn, ovpnudp y wireguard lo leen de su configuracion)
  case $1 in
    ssh)       V=$SSH_PORT ;;
    openvpn)   ovpn_port_v ;;
    ovpnudp)   ovpnudp_port_v ;;
    wireguard) wg_port_v ;;
    *)         V=${PVAR[$1]}; V=${!V} ;;
  esac
}
svc_port() { local V; svc_port_v "$1"; printf '%s\n' "$V"; }

ports_block() {   # puertos de los servicios activos: ETIQUETA: puerto, en dos columnas
  local k p n=0
  local -a left=()
  for k in "${SHOW_KEYS[@]}"; do
    is_on "$k" || continue
    svc_port_v "$k"; p=${V:--}
    if (( n % 2 == 0 )); then left=("${SHOW_LABEL[$k]}" "$p")
    else prow "${left[@]}" "${SHOW_LABEL[$k]}" "$p"; fi
    n=$(( n + 1 ))
  done
  (( n % 2 )) && prow "${left[@]}"
  (( n > 0 ))   # devuelve 0 solo si hay algo que mostrar
}

header() {
  local name hoy hora
  printf -v hoy '%(%D)T' -1; printf -v hora '%(%T)T' -1
  name=''; { IFS= read -r name < "$NAME_F"; } 2>/dev/null
  if is_hidden name || [[ -z $name ]]; then name='VPS PANEL'; fi
  is_hidden server || sys_stats
  svc_snapshot

  cls
  # Titulo: el nombre del VPS en blanco, entre las mismas lineas que el resto del panel
  brand "$name"

  # Datos del servidor: SISTEMA / MEMORIA / PROCESADOR
  if ! is_hidden server; then
    cols "1:${GRN}SISTEMA${RST}" "24:${GRN}MEMORIA${RST}" "40:${GRN}PROCESADOR${RST}"
    cols "1:${BLU}S.O:${RST} ${WHT}${OS_NAME:0:17}${RST}" \
         "24:${BLU}RAM:${RST}    ${GRN}${RAM_T}${RST}" \
         "40:${BLU}CPU:${RST} ${GRN}${CPU_N}${RST}"
    cols "1:${BLU}IP:${RST} ${PNK}${IP:0:18}${RST}" \
         "24:${BLU}USADA:${RST}  ${GRN}${RAM_U}${RST}" \
         "40:${BLU}EN USO:${RST}${GRN}${CPU_P}%${RST}"
    cols "1:${BLU}FECHA:${RST} ${WHT}${hoy}${RST}" \
         "24:${BLU}LIBRE:${RST}  ${GRN}${RAM_F}${RST}"
    cols "1:${BLU}HORA:${RST}  ${WHT}${hora}${RST}" \
         "24:${BLU}EN USO:${RST} ${GRN}${RAM_P}%${RST}"
    line_eq
  fi

  # Puertos de los servicios activos
  if ! is_hidden services; then
    ports_block && line_eq
  fi

  # Menu
  item_m 1 "ADMINISTRAR CUENTAS (SSH/DROPBEAR)"
  item_m 1.1 "CREAR USUARIO RAPIDO"
  item_m 1.2 "CREAR USUARIO DE PRUEBA"
  item_m 2 "ADMINISTRAR CUENTAS (V2ray)"
  line_dash
  item_m 3 "PREPARACION DEL SISTEMA" "$HL_GRY"
  line_dash
  printf ' %s[4]%s %s>%s %s[!]%s %sDESINSTALAR PANEL%s\n' "$GRN" "$RST" "$RED" "$RST" "$YEL" "$RST" "$RED" "$RST"
  line_dash
  item_m 5 "INSTALAR TODOS LOS PROTOCOLOS"
  if upd_pending; then                            # hay algo distinto publicado en GitHub (ver "Aviso de version nueva")
    item_m 8 "ACTUALIZACION DISPONIBLE ${RED}>>>"
  else
    printf ' %s[8]%s %s>%s %sACTUALIZAR PANEL%s %sv%s%s\n' "$GRN" "$RST" "$RED" "$RST" "$WHT" "$RST" "$GRY" "$VERSION" "$RST"
  fi
  item_m 9 "COPIAS DE SEGURIDAD"
  line_eq
  printf ' %s0)%s %sSALIR DEL VPS%s  %s6)%s %sSALIR DEL SCRIPT%s  %s7)%s %sREBOOT VPS%s\n' \
    "$GRN" "$RST" "$BTN_GRAY" "$RST" "$GRN" "$RST" "$BTN_RED" "$RST" "$GRN" "$RST" "$BTN_BLUE" "$RST"
  line_eq
  SVC_ON=()
}

exit_vps() {   # cierra el panel y la sesion SSH que lo abrio
  local p
  bk_auto                                         # antes de cortar la sesion
  cls
  p=$(ps -o comm= -p "$PPID" 2>/dev/null)
  case $p in bash|-bash|sh|dash|ash|zsh) kill -HUP "$PPID" 2>/dev/null ;; esac
  exit 0
}

main_menu() {
  local o c='' rc first=1
  while :; do
    bk_auto                                       # copia automatica si algo cambio
    if (( first )); then upd_refresh wait; first=0; else upd_refresh; fi   # revisa GitHub (la 1a vez espera un poco)
    header
    ask o m || exit 0
    case $o in
      1) menu_ssh ;;
      1.1) sub_header "CREAR USUARIO RAPIDO"; quick_user; pause ;;
      1.2) sub_header "CREAR USUARIO DE PRUEBA"; test_user; pause ;;
      2) menu_v2 ;;
      3) ensure_base; menu_system ;;
      4) sub_header "DESINSTALAR PANEL"; uninstall_all; [[ $? == 3 ]] && continue; pause ;;
      5) sub_header "INSTALACION COMPLETA"; install_all; [[ $? == 3 ]] && continue; pause ;;
      6) cls; exit 0 ;;
      7) sub_header "REINICIAR VPS"; menu_end1
         rd "REINICIAR EL VPS AHORA? (s/N): " c; [[ $c == [sS] ]] && { bk_auto; reboot; } ;;
      8) sub_header "ACTUALIZAR PANEL"
         if upd_pending; then panel_update "$(upd_default)" si   # ACTUALIZACION DISPONIBLE: directo, sin pedir el enlace
         else panel_update; fi
         rc=$?
         (( rc == 3 )) && continue
         if (( rc == 0 )); then                   # se abre la version nueva (integra sus herramientas)
           pause; cls; exec "$PANEL_BIN"
         fi
         pause ;;
      9) menu_backup ;;
      0) exit_vps ;;
    esac
  done
}

on_exit() {   # al salir: cursor visible, colores normales y copia automatica si algo cambio
  [[ -t 1 ]] && printf '\e[?25h\e[0m'
  bk_auto
  return 0
}

usage() {
  cat <<EOF
Uso: $0 [opcion]
  (sin opcion)          abre el panel
  --install-all         instala los protocolos que falten sin preguntar (lo ya instalado no se toca)
  --backup [motivo]     crea una copia de seguridad (el cron diario usa: --backup auto)
  --restore ARCHIVO     restaura una copia de seguridad (.tar.gz, tambien de otro VPS)
  --update [ENLACE]     actualiza el panel desde el enlace RAW del instalador nuevo
  --rollback            vuelve a la version anterior del panel
EOF
}

main() {
  local rc
  preflight
  if [[ ${1:-} == --backup ]]; then              # cron diario o a mano: sin red ni menus
    init_fs; load_ports; init_ui; panel_lock; helpers_update; panel_unlock
    if bk_snap "${2:-manual}"; then
      if [[ -n $BK_LAST ]]; then echo "Copia creada: $BK_LAST"; else echo "Sin cambios desde la ultima copia."; fi
      exit 0
    fi
    echo "No se pudo crear la copia de seguridad." >&2; exit 1
  fi
  init_fs
  load_ports
  init_ui
  trap on_exit EXIT
  init_env
  panel_lock                      # espera si otra sesion esta aplicando cambios
  self_install
  autostart_default
  banner_migrate
  helpers_update
  [[ -f $V2VLESS ]] || v2_vless_fuera              # una sesion de la version anterior, aun abierta, lo enciende al tocar V2Ray
  panel_unlock
  case "${1:-}" in
    --install-all) data_recover; default_name; INSTALL_AUTO=1; netopt_update quiet; install_all; exit 0 ;;
    --restore)     [[ -n ${2:-} ]] || { usage; exit 1; }
                   if [[ -t 0 ]]; then bk_restore "$2"; else bk_restore "$2" si; fi
                   exit $? ;;
    --update)      panel_update "${2:-$(upd_default)}"; rc=$?
                   (( rc == 0 )) && [[ -t 0 && -t 1 ]] && { pause; exec "$PANEL_BIN"; }
                   (( rc == 2 )) && rc=0
                   exit $rc ;;
    --rollback)    [[ -x /usr/local/bin/vps-rollback ]] || install_rollback
                   NO_AUTOBK=1; exec /usr/local/bin/vps-rollback ;;
    -h|--help)     usage; exit 0 ;;
    "") ;;
    *) usage; exit 1 ;;
  esac
  data_startup
  if [[ ! -s $NAME_F ]]; then
    if [[ -t 0 && -t 1 ]]; then register_vps || exit 1; else default_name; fi
  fi
  netopt_update                                   # optimizacion de red: primera vez o version nueva
  main_menu
}

if [[ -z ${VPSPANEL_SOURCE_ONLY:-} ]]; then main "$@"; fi
