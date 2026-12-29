#!/usr/bin/env bash
# ======================================================================
#  VPS PANEL v3.9.2 - instalador y administrador de protocolos para tuneles
#  Compatible con HTTP Custom y apps similares.
#  SSH, Dropbear, SSL, WebSocket, SOCKS Python, WS-ePro, Squid, V2Ray,
#  BadVPN-UDPGW, UDP Custom, SlowDNS, OpenVPN (TCP y UDP), WireGuard y Psiphon
#  Sistemas: Ubuntu 20.04/22.04/24.04 y Debian 11/12 (como root)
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
#  UDP Custom, cola de red, conntrack, RPS (todos los nucleos procesan la red), BadVPN con 64
#  conexiones UDP por usuario (antes 20) con casi la misma memoria, ventana de Dropbear segun la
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
#  3.7.0: PAGINA WEB DE CUENTAS (PREPARACION DEL SISTEMA > 29). Una sola pagina para todas tus VPS: tus
#  clientes crean su usuario y contrasena, los cambian y ven cuando vence su cuenta; el visitante elige el
#  servidor y la cuenta se crea en esa VPS. En la VPS donde va la pagina: opcion 1 (instalar) y opcion 3
#  (codigo de conexion). En cada VPS nueva: opcion 2 y pegar el codigo (sirve una sola vez). Sin dominio la
#  pagina se abre con http://IP:8443; con dominio (Cloudflare) ver DIRECCIONES Y ESTADO. Al actualizar el
#  panel, la pagina se actualiza sola la proxima vez que se abre. Todo el codigo esta en el bloque
#  "PAGINA WEB DE CUENTAS" (al final del archivo); lo demas del panel no cambia.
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
#  abre los datagramas cifrados de HTTP BRUMA y se los pasa al OpenVPN UDP de siempre. Genera
#  /etc/vpspanel/openvpn/cliente-udp-veil.ovpn (con la clave). No instala nada que falte ni reinicia nada: UDP
#  Custom, OpenVPN UDP y el resto siguen igual; una regla de nat deja la ventana libre de UDP Custom (el rele la
#  repone solo). INSTALAR TODOS (5) no lo activa: es opcional. Quitarlo: [30] > QUITAR DISFRAZ VEIL.
#  3.9.1: VEIL ya no se come a UDP Custom. Los clientes de UDP Custom saltan por los puertos 1-9999 y algunos de sus
#  datagramas caian en la ventana del rele (6000-6063), que no los entendia y los descartaba. Ahora, si UDP Custom
#  esta instalado, el rele (FALLBACK en veil.conf) se los pasa tal cual y devuelve sus respuestas por el mismo
#  puerto de la ventana, como hacia el DNAT. En un VPS que ya tiene VEIL se aplica repitiendo [30] > ACTIVAR DISFRAZ
#  VEIL (conserva la clave y reinicia solo el rele). Nada mas cambia.
#  3.9.2: el disfraz VEIL se llama como la app (HTTP BRUMA). Donde ya estaba activado no cambia nada: los perfiles
#  entregados siguen valiendo, porque el rele guarda en veil.conf (NAME) el nombre con el que se hicieron.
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
VERSION=3.9.2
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
HELPERS_V=7                # version de los ayudantes (vps-proxy.py, cron...) y ajustes de servicios: si cambia, se aplican solos
# Enlace RAW del instalador en tu repositorio: en ACTUALIZAR PANEL basta con ENTER. Si alguna vez
# actualizas desde otro enlace, el panel recuerda ese (/etc/vpspanel/update.url) y lo usa primero.
UPDATE_URL='https://raw.githubusercontent.com/kevinred09/vps-panel-happyservers/main/vps-panel.sh'
# Aviso de version nueva: lo ultimo que se vio en GitHub se guarda en /run (se borra al reiniciar y
# no entra en las copias de seguridad). UPD_EVERY: segundos minimos entre dos revisiones.
UPD_EVERY=300
UPD_DIR=${VPSPANEL_UPDDIR:-/run/vpspanel}
UPD_AVAIL=$UPD_DIR/avail   # "sha256 version" de lo publicado (no existe si lo publicado no sirve)
UPD_STAMP=$UPD_DIR/stamp   # hora (en segundos) de la ultima revision

# Optimizacion de red (ver el bloque "Optimizacion de red")
NETOPT_V=2                 # version de la optimizacion: si cambia, se vuelve a aplicar sola
NETOPT_CONF=/etc/sysctl.d/60-vpspanel-red.conf   # el /etc/sysctl.conf del administrador sigue mandando
NETOPT_MODS=/etc/modules-load.d/vpspanel.conf     # modulos que se cargan antes de aplicar los ajustes
NETOPT_HASH=/etc/modprobe.d/vpspanel.conf         # tamano de la tabla de conntrack al cargar el modulo
NETOPT_ORIG=$BASE/netopt.orig                     # valores que tenia el sistema (para deshacer)
UDP_RESERVA=/etc/sysctl.d/60-vpspanel-udp.conf    # puerto de UDP Custom apartado (ver udp_reserve)
BADVPN_CONNS=64            # conexiones UDP por usuario en BadVPN con la optimizacion (40 con menos de 1 GB; sin ella, 20)
BADVPN_MTU=16384           # datagrama maximo de BadVPN (por defecto 65520). Debe superar la MTU de la TUN de las apps
                           # (1500 o 9000): un datagrama mayor no se descarta, udpgw corta la sesion UDP del usuario

DEL_WAIT=7                 # segundos de espera con la advertencia antes de eliminar TODAS las cuentas (opcion 8)
DEL_WAIT_SEL=3             # segundos de espera con la advertencia al eliminar varias cuentas (opcion 2)
DEL_NOWARN=3               # opcion 2: hasta este numero de cuentas se borran directo, sin advertencia
V2CFG=/usr/local/etc/v2ray/config.json
V2PATH=/v2ray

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
UDPCUSTOM_URL=${UDPCUSTOM_URL:-}

# Puertos personalizables (Protocolos > Cambiar puerto). PVAR: variable de cada protocolo.
declare -A PVAR=([dropbear]=PORT_DROPBEAR [ssl]=PORT_SSL [badvpn]=PORT_BADVPN [ws]=PORT_WS
                 [squid]=PORT_SQUID [v2ray]=PORT_V2RAY [udp]=PORT_UDP [slowdns]=PORT_SLOWDNS
                 [socks]=PORT_SOCKS [wsepro]=PORT_WSEPRO [openvpn]=PORT_OVPN [wireguard]=PORT_WG
                 [psiphon]=PORT_PSIPHON [ovpnudp]=PORT_OVPNUDP)
declare -A PDEF=([dropbear]=110 [ssl]=443 [badvpn]=7300 [ws]=80
                 [squid]=3128 [v2ray]=8080 [udp]=36712 [slowdns]=5300
                 [socks]=8880 [wsepro]=2082 [openvpn]=1194 [wireguard]=51820 [psiphon]=3001 [ovpnudp]=1194)
PORT_KEYS=(dropbear ssl ws squid v2ray badvpn udp slowdns socks wsepro openvpn wireguard psiphon ovpnudp)

# UDP Custom: binario x86_64 descargado automaticamente. La URL apunta a un commit
# exacto del repositorio (no a "main") y el archivo se verifica con SHA256 antes de
# instalarlo, asi no puede cambiar sin que el panel se entere.
UDP_BIN_URL=https://raw.githubusercontent.com/Rerechan02/UDP/d0ebcc4b65a4ac3dffc3739df402a36d7297ef08/bin/udp-custom-linux-amd64
UDP_BIN_SHA256=2a1b5584c7947feb5a02e847e09795751024f63ce7137a353c2b9c2a4282d636

# Psiphon (psiphond oficial de Psiphon-Labs, x86_64): commit fijo y SHA256 verificado.
PSIPHON_URL=https://raw.githubusercontent.com/Psiphon-Labs/psiphon-tunnel-core-binaries/0f968b4dd6981b75aad9c72b51e39edfefec52ff/psiphond/psiphond
PSIPHON_SHA256=073769485c5b5817e042f7f0e9a51a1b09cd1050ccb61d667f62038874d7db43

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
OVPN_NET=10.8.0.0/24
OVPN_UDP_NET=10.8.1.0/24            # red de OpenVPN UDP (distinta de la de TCP: los dos pueden estar activos a la vez)
WG_CONF=/etc/wireguard/wg0.conf
WG_NET=10.66.66                     # red de WireGuard: servidor .1, clientes .2 a .254
PSI_DIR=$BASE/psiphon
VEIL_DIR=$BASE/veil                 # disfraz VEIL de OpenVPN UDP (ver el bloque "Disfraz VEIL"): clave y ventana de puertos
VEIL_UNIT=vpspanel-veil
VEIL_UNITFILE=/etc/systemd/system/$VEIL_UNIT.service
VEIL_WIN=${VEIL_WIN:-6000-6063}     # ventana de puertos UDP del rele; solo al activarlo (despues manda la guardada)
SSL_SOCK=/run/vps-sslws/ssl.sock    # proxy interno de SSL (SSH directo o payload dentro de TLS)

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
)
PROTO_KEYS=(dropbear ssl badvpn ws squid v2ray udp slowdns openvpn wireguard socks psiphon wsepro)
PROTO_NAMES=("DROPBEAR" "SSL" "BADVPN" "WEBSOCKET" "SQUID"
             "V2RAY" "UDP CUSTOM" "SLOWDNS" "OPENVPN" "WIREGUARD"
             "SOCKS PYTHON" "PSIPHON" "WS-EPRO")
# La cuadricula del menu PREPARACION DEL SISTEMA numera los primeros MENU_N protocolos (1..13): los numeros 14 a 29
# ya son de las configuraciones rapidas. Los protocolos que se agregan despues tienen su propio numero fuera de la
# cuadricula (OPENVPN UDP = 30) y asi ningun numero del menu cambia de lugar.
MENU_N=${#PROTO_KEYS[@]}
PROTO_KEYS+=(ovpnudp)
PROTO_NAMES+=("OPENVPN UDP")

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

c256() {   # r g b -> indice de la paleta xterm de 256 colores mas cercano
  local r=$1 g=$2 b=$3 mx mn a rq gq bq
  mx=$r; (( g > mx )) && mx=$g; (( b > mx )) && mx=$b
  mn=$r; (( g < mn )) && mn=$g; (( b < mn )) && mn=$b
  if (( mx - mn < 10 )); then                       # gris: rampa de grises
    a=$(( (r + g + b) / 3 ))
    if (( a < 8 )); then echo 16
    elif (( a > 246 )); then echo 231
    else echo $(( 232 + (a - 8) / 10 )); fi
    return
  fi
  rq=$(( r < 48 ? 0 : r < 115 ? 1 : (r - 35) / 40 ))
  gq=$(( g < 48 ? 0 : g < 115 ? 1 : (g - 35) / 40 ))
  bq=$(( b < 48 ? 0 : b < 115 ? 1 : (b - 35) / 40 ))
  echo $(( 16 + 36 * rq + 6 * gq + bq ))
}

c_fg() {   # r g b ansi16  -> color de texto (negrita) segun el modo
  case $CMODE in
    24)  printf '\e[1;38;2;%d;%d;%dm' "$1" "$2" "$3" ;;
    256) printf '\e[1;38;5;%dm' "$(c256 "$1" "$2" "$3")" ;;
    *)   printf '\e[%sm' "$4" ;;
  esac
}

c_bt() {   # r g b  r g b  ansi16  -> texto + fondo (botones y resaltados)
  case $CMODE in
    24)  printf '\e[1;38;2;%d;%d;%d;48;2;%d;%d;%dm' "$1" "$2" "$3" "$4" "$5" "$6" ;;
    256) printf '\e[1;38;5;%d;48;5;%dm' "$(c256 "$1" "$2" "$3")" "$(c256 "$4" "$5" "$6")" ;;
    *)   printf '\e[%sm' "$7" ;;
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
    RED=$(c_fg 242  78  80 '1;31')     # lineas, flechas, etiquetas de puertos, [OFF], peligro
    GRN=$(c_fg   0 132  99 '1;32')     # numeros [1], [ON], valores
    BLU=$(c_fg  32 145 246 '1;94')     # etiquetas (S.O:, RAM:, CPU:...)
    DBL=$(c_fg   8  99 159 '0;34')     # azul oscuro
    WHT=$(c_fg 255 255 255 '1;37')     # texto de los menus
    YEL=$(c_fg 236 168  85 '1;33')     # secciones, avisos y pregunta del menu principal
    LYE=$(c_fg 253 196 125 '1;93')     # amarillo claro (cabeceras de tabla, opciones destacadas)
    PNK=$(c_fg 210  84 154 '1;35')     # IP
    GRY=$(c_fg 141 145 165 '0;37')     # gris
    MAG=$PNK
    #                texto (R G B)   fondo (R G B)   ansi16
    BTN_GRAY=$(c_bt 226 227 232  141 145 165 '30;47')     # boton gris   (SALIR DEL VPS)
    BTN_RED=$(c_bt  226 227 232  242  78  80 '1;37;41')   # boton rojo   (VOLVER, SALIR DEL SCRIPT)
    BTN_REDW=$(c_bt 255 255 255  242  78  80 '1;37;41')   # boton rojo con texto blanco (menus SSH)
    BTN_BLUE=$(c_bt 226 227 232    8  99 159 '1;37;44')   # boton azul   (REBOOT VPS)
    HL_GRY=$(c_bt   255 255 255  141 145 165 '1;30;47')   # resaltado gris (PREPARACION DEL SISTEMA)
  else
    RST=''; RED=''; GRN=''; BLU=''; DBL=''; WHT=''; YEL=''; LYE=''; PNK=''; GRY=''; MAG=''
    BTN_GRAY=''; BTN_RED=''; BTN_REDW=''; BTN_BLUE=''; HL_GRY=''
  fi
  MK_ON=$'\xe2\x97\x89'; MK_OFF=$'\xe2\x97\x8b'   # marcas de estado: activo / inactivo
  EQ=$(rep = "$ANCHO"); DASH=$(rep - "$ANCHO")
}

rep()  { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }   # repite un caracter n veces
vlen() { local s=${1//$'\e['*([0-9;])m/}; VL=${#s}; }                      # largo visible (sin colores)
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
  printf '%s%s%s %s %s%s%s\n' "$RED" "$(rep = "$l")" "$YEL" "$1" "$RED" "$(rep = "$r")" "$RST"
}

# ---- Menus -----------------------------------------------------------
item_m() {   # numero texto [color]  ->  " [1] > TEXTO"   (menu principal)
  printf ' %s[%s]%s %s>%s %s%s%s\n' "$GRN" "$1" "$RST" "$RED" "$RST" "${3:-$WHT}" "$2" "$RST"
}

item() {   # numero texto [color]  ->  "  [1] > TEXTO"   (submenus: numero alineado a la derecha)
  printf ' %s%4s%s %s>%s %s%s%s\n' "$GRN" "[$1]" "$RST" "$RED" "$RST" "${3:-$WHT}" "$2" "$RST"
}

onoff() {   # comando [args]  ->  [ON] verde si el comando tiene exito, [OFF] rojo si no
  if "$@"; then printf '%s[ON]%s' "$GRN" "$RST"; else printf '%s[OFF]%s' "$RED" "$RST"; fi
}

ON_W=0   # ancho del texto de item_on (para alinear los estados de un mismo menu)
item_on() {   # numero texto comando [args]  ->  opcion con su estado al final
  local n=$1 t=$2; shift 2
  item "$n" "$(printf '%-*s' "$ON_W" "$t") $(onoff "$@")"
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
pcell() { printf '%s%s:%s %s%s%s' "$RED" "$1" "$RST" "$GRN" "$2" "$RST"; }                  # ETIQUETA: puerto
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
svc_unit() {   # clave -> unidad de systemd real
  case $1 in
    openvpn) if [[ -f $OVPN_DIR/server.conf || ! -f /etc/openvpn/server.conf ]]; then
               echo openvpn-server@server; else echo openvpn@server; fi ;;     # @server: instalacion antigua
    *) echo "${SVC[$1]}" ;;
  esac
}

declare -A SVC_ON=()     # estados leidos de una vez mientras se pinta una pantalla (vacio fuera de eso)
svc_snapshot() {   # una sola llamada a systemctl para todos los servicios de la pantalla
  local k i
  local -a u=() st=()
  SVC_ON=()
  for k in "${SHOW_KEYS[@]}"; do
    if [[ $k == openvpn ]]; then u+=("$(svc_unit openvpn)"); else u+=("${SVC[$k]}"); fi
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

ovpn_conf_file() { if [[ -f $OVPN_DIR/server.conf ]]; then echo "$OVPN_DIR/server.conf"
                   elif [[ -f /etc/openvpn/server.conf ]]; then echo /etc/openvpn/server.conf; fi; }
ovpn_port()  { local f p=''; f=$(ovpn_conf_file); [[ -n $f ]] && p=$(awk '$1=="port"{print $2; exit}' "$f"); echo "${p:-$PORT_OVPN}"; }
ovpn_proto() { local f p=''; f=$(ovpn_conf_file); [[ -n $f ]] && p=$(awk '$1=="proto"{print $2; exit}' "$f")
               case ${p:-tcp} in udp*) echo udp ;; *) echo tcp ;; esac; }
wg_port()    { local p; p=$(awk -F' *= *' '$1=="ListenPort"{print $2; exit}' "$WG_CONF" 2>/dev/null); echo "${p:-$PORT_WG}"; }
ovpnudp_conf_file() { [[ -f $OVPN_DIR/server-udp.conf ]] && echo "$OVPN_DIR/server-udp.conf"; }   # OpenVPN UDP (aparte del TCP)
ovpnudp_port() { local f p=''; f=$(ovpnudp_conf_file); [[ -n $f ]] && p=$(awk '$1=="port"{print $2; exit}' "$f"); echo "${p:-$PORT_OVPNUDP}"; }

# ------------------------------ Firewall ------------------------------
# El panel abre en el firewall del sistema los puertos de todo lo instalado: ufw y firewalld
# (si estan activos) y siempre iptables/ip6tables (reglas marcadas "vpspanel" al principio de
# INPUT). Muchos VPS nuevos (Oracle Cloud, etc.) rechazan todo menos el 22 con iptables: sin
# esto los servicios quedan "activos" pero nadie puede conectarse. El servicio vps-firewall
# vuelve a aplicar las reglas en cada arranque.
fw_ports_of() {   # clave -> lineas puerto/proto que deben quedar abiertas
  case $1 in
    dropbear) echo "$PORT_DROPBEAR/tcp" ;;
    ssl)      echo "$PORT_SSL/tcp" ;;
    ws)       echo "$PORT_WS/tcp" ;;
    socks)    echo "$PORT_SOCKS/tcp" ;;
    wsepro)   echo "$PORT_WSEPRO/tcp" ;;
    squid)    echo "$PORT_SQUID/tcp" ;;
    v2ray)    echo "$PORT_V2RAY/tcp" ;;
    udp)      echo "$PORT_UDP/udp" ;;
    slowdns)  printf '53/udp\n%s/udp\n' "$PORT_SLOWDNS" ;;
    openvpn)  echo "$(ovpn_port)/$(ovpn_proto)" ;;
    ovpnudp)  echo "$(ovpnudp_port)/udp" ;;
    wireguard) echo "$(wg_port)/udp" ;;
    psiphon)  printf '%s/tcp\n%s/tcp\n' "$PORT_PSIPHON" "$(( PORT_PSIPHON + 1 ))" ;;
  esac
}

# Lista de servicios que revisa el vigilante (vps-probe watch): "unidad|prueba|puerto|dato". Solo
# actua sobre los habilitados: lo que se detiene desde el panel queda detenido.
health_sync() {
  local k t x tmp f=$BASE/health.list
  [[ -d $BASE ]] || return 0
  tmp=$(mktemp "$BASE/.tmp-XXXXXX") || return 0   # nombre propio: otra sesion puede estar escribiendo
  {
    if systemctl cat ssh >/dev/null 2>&1; then echo 'ssh|failed|0|'; else echo 'sshd|failed|0|'; fi
    for k in "${PROTO_KEYS[@]}"; do
      proto_installed "$k" || continue
      x=''
      case $k in
        dropbear)        t=banner ;;
        ssl)             t=tlshello ;;
        ws|socks|wsepro) t=hello ;;
        squid)           t=http ;;
        v2ray)           t=v2ws; x=$V2PATH ;;
        badvpn)          t=udpgw ;;
        udp)             t=udp ;;
        slowdns)         t=dns; x=$(cat "$BASE/slowdns/ns" 2>/dev/null) ;;
        openvpn)         t=ovpn; x=$(ovpn_proto) ;;
        ovpnudp)         t=ovpn; x=udp ;;
        wireguard)       t=wg; x=wg0 ;;
        psiphon)         t=tcp ;;
        *)               t=failed ;;
      esac
      echo "$(svc_unit "$k")|$t|$(svc_port "$k")|$x"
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
  /usr/local/bin/vps-fw apply >> "$LOG" 2>&1
  systemctl enable vps-firewall >/dev/null 2>&1
  return 0
}

fw_rule() {   # puerto proto -> 0 si iptables tiene la regla del panel que lo abre
  iptables -w -S INPUT 2>/dev/null | grep -q -- "-p $2 -m $2 --dport $1 .*--comment vpspanel"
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
    v2ray)     out=$(probe v2ws "$p" "$V2PATH") ;;
    badvpn)    out=$(probe udpgw "$p") ;;
    slowdns)   out=$(probe dns "$p" "$(cat "$BASE/slowdns/ns" 2>/dev/null)") ;;
    openvpn|ovpnudp) out=$(probe ovpn "$p" "$pr") ;;
    wireguard) out=$(wg show wg0 listen-port 2>&1) && out="interfaz wg0 activa" ;;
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
  [[ $k == ssl ]] && units+=(vps-sslws)
  line_dash
  for u in "${units[@]}"; do
    n=14; [[ $u == vps-sslws ]] && n=4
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
    vps-dropbear)          printf '%s\n' "$(banner_path)" /etc/dropbear/dropbear_*_host_key ;;
    vps-ws|vps-socks|vps-wsepro) echo /usr/local/bin/vps-proxy.py ;;
    vps-stunnel)           printf '%s\n' "$BASE/stunnel.conf" "$CERT" /etc/systemd/system/vps-sslws.service /usr/local/bin/vps-proxy.py ;;
    vps-badvpn)            echo /usr/local/bin/badvpn-udpgw ;;
    vps-slowdns)           printf '%s\n' /usr/local/bin/dnstt-server "$BASE/slowdns/server.key" ;;
    udp-custom)            printf '%s\n' /etc/udp-custom/config.json /etc/udp-custom/udp-custom ;;
    vps-psiphon)           printf '%s\n' "$PSI_DIR/psiphond.config" /usr/local/bin/psiphond ;;
    squid)                 printf '%s\n' /etc/squid/squid.conf /etc/squid/conf.d/*.conf ;;
    v2ray)                 printf '%s\n' "$V2CFG" /usr/local/bin/v2ray ;;
    openvpn-server@server) printf '%s\n' "$OVPN_DIR"/{server.conf,ca.crt,server.crt,server.key} /etc/pam.d/openvpn-vpspanel ;;
    openvpn-server@server-udp) printf '%s\n' "$OVPN_DIR"/{server-udp.conf,ca.crt,server.crt,server.key} /etc/pam.d/openvpn-vpspanel ;;
    wg-quick@wg0)          echo "$WG_CONF" ;;
    vpspanel-veil)         printf '%s\n' "$VEIL_DIR/veil.conf" /usr/local/bin/vps-veil.py /usr/local/bin/vps-veil-fw ;;
  esac
}
svc_units() { case $1 in vps-stunnel) echo "vps-stunnel vps-sslws" ;; *) echo "$1" ;; esac; }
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
  systemctl enable "$1" >> "$LOG" 2>&1
  if [[ -z ${FORCE:-}${FORCE_RESTART:-} && -s $f ]] && svc_running "$1" && [[ $(< "$f") == "$(svc_stamp "$1")" ]]; then
    logln "$1: sin cambios, no se reinicia"
    SVC_SKIP=$1
    return 0
  fi
  systemctl restart "$1" >> "$LOG" 2>&1
  run_dir && svc_stamp "$1" > "$f" 2>/dev/null
  return 0
}

mkunit() { # nombre descripcion exec [directivas extra de [Service]] [directivas extra de [Unit]]
  local name=$1 desc=$2 exec=$3 extra=${4:-} uextra=${5:-}
  {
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
  } > "/etc/systemd/system/$name.service"
  systemctl daemon-reload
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

_db_append() { printf '%s\n' "$2" >> "$1"; }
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

acct_make() {   # usuario clave fecha [hash]  ->  crea la cuenta del sistema (o ajusta la existente)
  local u=$1 p=$2 e=$3 h=${4:-}
  if id "$u" >/dev/null 2>&1; then
    panel_acct "$u" || return 2                                   # existe y no es del panel: no se toca
    usermod -e "$e" "$u" >/dev/null 2>&1
  else
    useradd -M -s /bin/false -e "$e" "$u" 2>/dev/null || return 1
  fi
  # con el hash guardado la contrasena queda identica (aunque se haya cambiado fuera del panel)
  if [[ -n $h ]] && printf '%s:%s\n' "$u" "$h" | chpasswd -e 2>/dev/null; then return 0; fi
  printf '%s:%s\n' "$u" "$p" | chpasswd 2>/dev/null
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

proxy_installed() { proto_installed ws || proto_installed socks || proto_installed wsepro || proto_installed ssl; }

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
  vps-probe udpgw   PUERTO            BadVPN: datagrama de ida y vuelta por udpgw
  vps-probe dns     PUERTO DOMINIO    SlowDNS: consulta DNS -> respuesta
  vps-probe ovpn    PUERTO tcp|udp    OpenVPN: reinicio de control -> respuesta del servidor
  vps-probe http    PUERTO            responde HTTP
  vps-probe tcp     PUERTO            acepta conexiones TCP
  vps-probe hello   PUERTO            proxy: payload -> 101/200, sin entrar al destino
  vps-probe tlshello PUERTO           SSL: TLS + payload -> 101/200, sin entrar al destino
  vps-probe udp     PUERTO            algun programa escucha en el puerto UDP
  vps-probe wg      PUERTO [IFAZ]     la interfaz de WireGuard existe
  vps-probe watch [LISTA ESTADO REGISTRO]
                                      vigilante (cada minuto desde cron): levanta los servicios
                                      caidos y reinicia los que dejan de responder
Opcion: --host IP (por defecto 127.0.0.1). Sale con 0 si pasa; si no, imprime el motivo.
"""
import base64
import os
import random
import socket
import ssl
import struct
import subprocess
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


def p_v2ws(port, path):
    s = connect(port)
    key = base64.b64encode(os.urandom(16))
    s.sendall(b"GET " + path.encode() + b" HTTP/1.1\r\nHost: vpspanel.probe\r\nUpgrade: websocket\r\n"
              b"Connection: Upgrade\r\nSec-WebSocket-Key: " + key + b"\r\nSec-WebSocket-Version: 13\r\n\r\n")
    st = recv_head(s)
    if not status_ok(st, ("101",)):
        raise Fail("el path %s no acepta WebSocket: %s" % (path, st))
    return "WebSocket %s -> %s" % (path, st)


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
    data = b"vpspanel-udpgw-%d" % random.randint(1000, 9999)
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
    qid = random.randint(1, 65535)
    name = "p%d.%s" % (random.randint(10000, 99999), domain.strip("."))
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


MODES = {"banner": p_banner, "ws": p_ws, "tls": p_tls, "connect": p_connect, "socks5": p_socks5,
         "v2ws": p_v2ws, "udpgw": p_udpgw, "dns": p_dns, "ovpn": p_ovpn, "http": p_http, "tcp": p_tcp,
         "hello": p_hello, "tlshello": p_tlshello, "udp": p_udp, "wg": p_wg}


# ------------------------------ Vigilante -------------------------------------
HEALTH = "/etc/vpspanel/health.list"        # "unidad|prueba|puerto|dato" (lo escribe el panel)
STATE = "/run/vpspanel/watch.json"          # se borra en cada arranque del VPS
WLOG = "/var/log/vpspanel/watchdog.log"
FAILS = 3            # pruebas fallidas seguidas antes de reiniciar
COOLDOWN = 600       # entre reinicios de un servicio que no responde (se alarga si se repite)
RECOVER = 300        # entre intentos de levantar un servicio caido (se alarga si se repite)
GRACE = 90           # un servicio recien arrancado todavia no se prueba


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
        args = [extra] if extra and mode in ("v2ws", "dns", "ovpn", "wg") else []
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
    from concurrent.futures import ThreadPoolExecutor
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
    results = []
    if todo:
        with ThreadPoolExecutor(max_workers=len(todo)) as pool:
            results = list(zip(todo, pool.map(run_probe, todo)))
    for (unit, mode, port, extra), why in results:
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
    iptables -w -S INPUT; ip6tables -w -S INPUT
    iptables -w -S FORWARD; iptables -w -t nat -S POSTROUTING; iptables -w -t mangle -S FORWARD
  } 2>/dev/null | sha256sum
}

reglas() {   # quita y vuelve a poner las reglas del panel, al principio de las cadenas
  local ipt p pr sub
  clear_rules
  for ipt in iptables ip6tables; do
    command -v $ipt >/dev/null 2>&1 || continue
    $ipt -w -S INPUT >/dev/null 2>&1 || continue
    [[ -s $BASE/fw.ports ]] || continue
    while IFS=/ read -r p pr; do
      [[ $p =~ ^[0-9]+$ && $pr =~ ^(tcp|udp)$ ]] || continue
      $ipt -w -I INPUT -p "$pr" -m "$pr" --dport "$p" -m comment --comment $TAG -j ACCEPT 2>/dev/null \
        || $ipt -w -I INPUT -p "$pr" -m "$pr" --dport "$p" -j ACCEPT
    done < "$BASE/fw.ports"
  done
  if [[ -s $BASE/fw.nat ]] && command -v iptables >/dev/null 2>&1; then
    while read -r sub; do
      [[ $sub =~ ^[0-9./]+$ ]] || continue
      iptables -w -t nat -A POSTROUTING -s "$sub" ${DEV:+-o "$DEV"} -m comment --comment $TAG -j MASQUERADE
      iptables -w -I FORWARD -s "$sub" -m comment --comment $TAG -j ACCEPT
      iptables -w -I FORWARD -d "$sub" -m state --state RELATED,ESTABLISHED -m comment --comment $TAG -j ACCEPT
      # tamano maximo de segmento segun la ruta: evita paginas que no cargan en redes moviles (MTU bajo)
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

case ${1:-} in
  apply)    apply ;;
  clear)    clear_rules; rm -f "$STATE" ;;
  udpclean) udpclean "${2:-}" ;;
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
P=$(ps -eo user=,pid=,etimes=,comm= 2>/dev/null)
# OpenSSH: el proceso de cada sesion corre como el usuario.
awk '($4=="sshd" || $4=="sshd-session") && $1!="root" && $1!="sshd" {print $1, $2, $3}' <<< "$P"
# Dropbear: las sesiones de solo tunel siguen como root; el usuario sale del journal
# ("[PID] ... auth succeeded for 'usuario'"). Solo se leen las lineas nuevas desde la ultima vez
# (cursor del journal); las sesiones vivas se recuerdan en $R y se comprueba que cada PID siga
# siendo el mismo proceso (momento de inicio en /proc/PID/stat).
D=$(awk '$4=="dropbear" {print $2, $3}' <<< "$P")
[[ -n $D ]] || exit 0
M=/dev/null N=/dev/null CF=/dev/null C=
if { [[ -d $R ]] || mkdir -m 700 "$R" || [[ -d $R ]]; } 2>/dev/null && { exec 9>> "$R/sessions.lock"; } 2>/dev/null; then
  flock -w 20 9
  M=$R/dropbear.map N=$R/dropbear.new CF=$R/dropbear.cursor
  [[ -s $CF ]] && read -r C < "$CF"
fi
if [[ -n $C ]]; then
  L=$(journalctl -q -u vps-dropbear --after-cursor="$C" --show-cursor -o cat 2>/dev/null) || C=
fi
# primera vez (o cursor ilegible: journal borrado o rotado): se revisan los ultimos 3 dias
[[ -n $C ]] || L=$(journalctl -q -u vps-dropbear --since "-3 days" --show-cursor -o cat 2>/dev/null)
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
  /^\[[0-9]+\] .*auth succeeded for \047[^\047]+\047/ {
    p = $1; gsub(/[^0-9]/, "", p)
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
[[ ${1:-} == --auto && -f $BASE/autodel.off ]] && exit 0
if [[ -s $DB ]]; then
  S=''
  while IFS='|' read -r u p e l; do
    [[ $u =~ ^[a-z_][a-z0-9_-]*$ ]] && vencida "$e" || continue
    if ! normal "$u"; then logger -t vpspanel "no se elimina $u: es una cuenta del sistema"; continue; fi
    usermod -L "$u" >/dev/null 2>&1                           # nadie mas entra con esa cuenta
    [[ -n $S ]] || S=$(/usr/local/bin/vps-sessions 2>/dev/null)
    pids=$(awk -v u="$u" '$1==u {print $2}' <<< "$S")        # SSH y Dropbear (Dropbear corre como root)
    [[ -n $pids ]] && kill -9 $pids 2>/dev/null
    pkill -KILL -u "$u" 2>/dev/null
    userdel -f "$u" 2>/dev/null
    if ! id "$u" >/dev/null 2>&1; then                       # si no se pudo, se reintenta al minuto
      rewrite "$DB" awk -F'|' -v u="$u" '$1 != u'
      [[ -s $PX ]] && rewrite "$PX" awk -F'|' -v u="$u" '$1 != u'
      logger -t vpspanel "cuenta SSH vencida eliminada: $u (vencia $e)"
    fi
  done < "$DB"
fi
if [[ -s $V2DB && -f $V2CFG ]]; then
  changed=0
  while IFS='|' read -r n id e; do
    [[ $n =~ ^[a-z_][a-z0-9_-]*$ ]] && vencida "$e" || continue
    t=$(mktemp)
    if jq --arg em "$n" '.inbounds[0].settings.clients |= map(select(.email != $em))' "$V2CFG" > "$t"; then
      cat "$t" > "$V2CFG"                                    # cat: conserva permisos (V2Ray corre como nobody)
      rewrite "$V2DB" awk -F'|' -v n="$n" '$1 != n'
      logger -t vpspanel "cuenta V2Ray vencida eliminada: $n (vencia $e)"
      changed=1
    fi
    rm -f "$t"
  done < "$V2DB"
  (( changed )) && systemctl restart v2ray
fi
exit 0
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
  grep -q '^# VPS PANEL' "$f" 2>/dev/null && ! grep -q '^client_lifetime' "$f" || return 1
  printf '%s\n' 'client_lifetime 7 days' 'max_filedescriptors 65535' >> "$f"
  squid_dropin
}
v2ray_tune() {
  local u=/etc/systemd/system/v2ray.service rc=1
  v2_tune && rc=0
  if grep -qx 'Restart=on-failure' "$u" 2>/dev/null && grep -q '^ExecStart=/usr/local/bin/v2ray ' "$u"; then
    sed -i 's/^Restart=on-failure$/Restart=always/' "$u" && systemctl daemon-reload && rc=0
  fi
  return $rc
}
openvpn_tune() {
  local f=$OVPN_DIR/server.conf
  grep -q '^# VPS PANEL' "$f" 2>/dev/null && grep -q '^proto tcp' "$f" && ! grep -qx tcp-nodelay "$f" || return 1
  sed -i "s/^data-ciphers AES-128-GCM:AES-256-GCM:CHACHA20-POLY1305:AES-128-CBC$/data-ciphers $(ovpn_ciphers)/" "$f"
  echo tcp-nodelay >> "$f"
}
svc_upgrade() {   # aplica los ajustes nuevos y reinicia solo los servicios que cambiaron (si estan activos)
  local k u keep=$LOG
  log_use sistema "Ajustes de los servicios"
  for k in ssl squid v2ray openvpn; do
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
  [[ $(cat "$BASE/.helpers" 2>/dev/null) == "$HELPERS_V" ]] && return 0
  install_helpers >/dev/null 2>&1
  proxy_installed && uvloop_install              # antes de proxy_refresh: reinicia una sola vez
  svc_upgrade
  proto_installed udp && udp_reserve             # solo cambia el kernel: no reinicia nada
  health_sync
  proxy_refresh
  return 0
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

cfg_ssh() {
  local f=/etc/ssh/sshd_config.d/00-vpspanel.conf out hk lg
  rm -f "$RUN_DIR/ssh_ok"
  mkdir -p /etc/ssh/sshd_config.d
  [[ -d /run/sshd ]] || install -d -m 0755 -o root -g root /run/sshd   # sshd -t la exige (root, 0755)
  grep -qE '^\s*Include\s+/etc/ssh/sshd_config\.d' /etc/ssh/sshd_config \
    || sed -i '1i Include /etc/ssh/sshd_config.d/*.conf' /etc/ssh/sshd_config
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
    echo "MaxStartups 100:30:200"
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
  log_use dropbear "Instalar Dropbear"
  ensure_base || return 1
  need_port dropbear "$PORT_DROPBEAR" || return 1
  info "Instalando Dropbear..."
  # dropbear-bin: solo el programa (el paquete "dropbear" agrega dropbear-initramfs en algunas versiones)
  apt_i dropbear-bin || { warn "Se prueba con el paquete dropbear..."; apt_i dropbear; } || return 1
  systemctl disable --now dropbear >> "$LOG" 2>&1
  dropbear_keys || return 1
  grep -qx /bin/false /etc/shells || echo /bin/false >> /etc/shells
  unit_dropbear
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
  # KillMode=process: reiniciar Dropbear (puerto, banner) no corta a los usuarios conectados
  mkunit vps-dropbear "Dropbear SSH" \
    "$(command -v dropbear || echo /usr/sbin/dropbear) -F -E -R -p $PORT_DROPBEAR -W $(dropbear_win) -K 30 $(banner_opt)" \
    "KillMode=process"
  fw_sync
  verify dropbear Dropbear
}

inst_ssl() {
  log_use ssl "Instalar SSL"
  ensure_base || return 1
  need_port ssl "$PORT_SSL" || return 1
  info "Instalando SSL (stunnel)..."
  apt_i stunnel4 || return 1
  systemctl disable --now stunnel4 >> "$LOG" 2>&1
  install_tools
  uvloop_install
  [[ -s $CERT ]] || mk_selfsigned "$(get_host)"
  conf_ssl
}

ssl_opts() {   # sesiones TLS reutilizables (reconectar es mas rapido) y deteccion de clientes caidos
  printf '%s\n' 'sessionCacheTimeout = 3600' 'socket = l:SO_KEEPALIVE=1' 'socket = l:TCP_KEEPIDLE=60' \
    'socket = l:TCP_KEEPINTVL=30' 'socket = l:TCP_KEEPCNT=8'
}
conf_ssl() {   # stunnel + proxy interno: SSH directo, payload o WebSocket dentro de TLS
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
  if [[ -n ${FORCE:-} ]] || ! /usr/local/bin/badvpn-udpgw --help >/dev/null 2>&1; then
    info "Compilando BadVPN-UDPGW..."
    apt_i gcc make cmake git libc6-dev || return 1
    run "Compilando badvpn-udpgw (1-2 minutos)" build_badvpn || return 1
  fi
  unit_badvpn
}

build_badvpn() (   # subshell: la salida va al registro
  set -e
  t=$(mktemp -d)
  trap 'rm -rf "$t"' EXIT
  git clone --depth 1 "$BADVPN_REPO" "$t/src"
  mkdir "$t/build"
  cd "$t/build"
  cmake ../src -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5
  make -j"$(nproc)"
  install -m755 udpgw/badvpn-udpgw /usr/local/bin/badvpn-udpgw
)

unit_badvpn() {
  mkunit vps-badvpn "BadVPN UDPGW" \
    "/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:$PORT_BADVPN --max-clients 1000 $(badvpn_opts)" "$(badvpn_mem)"
  verify badvpn BadVPN-UDPGW
}

# ---- Proxys en Python (WebSocket, SOCKS Python, WS-ePro y el interno de SSL) ----
# Un solo motor (vps-proxy.py) para todos: responde payloads y WebSocket, CONNECT y SOCKS5,
# acepta SSH directo y solo reenvia a puertos locales de tunel (SSH, Dropbear, OpenVPN).
proxy_allow() { printf '%s,%s,%s' "$SSH_PORT" "$PORT_DROPBEAR" "$(ovpn_port)"; }
# shellcheck disable=SC2046   # hostname -I: una IP por palabra, a proposito
proxy_self()  { local a; a=$(printf '%s\n' "$IP" $(hostname -I 2>/dev/null) | awk 'NF && !s[$0]++' | paste -sd, -); printf '%s' "${a:-127.0.0.1}"; }
proxy_exec() { # escucha destino respuesta(101|200) [--socks]
  printf '%s /usr/local/bin/vps-proxy.py -l %s -t %s -a %s -s %s --self %s%s' \
    "$(command -v python3 || echo /usr/bin/python3)" "$1" "$2" "$(proxy_allow)" "$3" "$(proxy_self)" "${4:+ $4}"
}

inst_ws() {
  log_use ws "Instalar WebSocket"
  ensure_base || return 1
  need_port ws "$PORT_WS" || return 1
  info "Instalando proxy WebSocket..."
  install_tools
  uvloop_install
  unit_ws
}

unit_ws() {
  mkunit vps-ws "Proxy WebSocket a SSH" "$(proxy_exec "$PORT_WS" "$SSH_PORT" 101)"
  fw_sync
  verify ws "WebSocket"
}

inst_socks() {
  log_use socks "Instalar SOCKS Python"
  ensure_base || return 1
  need_port socks "$PORT_SOCKS" || return 1
  info "Instalando SOCKS Python..."
  install_tools
  uvloop_install
  unit_socks
}

unit_socks() {   # proxy HTTP (payload/CONNECT, responde 200) y SOCKS5 hacia SSH
  mkunit vps-socks "SOCKS Python (proxy HTTP y SOCKS5 a SSH)" "$(proxy_exec "$PORT_SOCKS" "$SSH_PORT" 200 --socks)"
  fw_sync
  verify socks "SOCKS Python"
}

wsepro_target() { if proto_installed dropbear; then echo "$PORT_DROPBEAR"; else echo "$SSH_PORT"; fi; }

inst_wsepro() {
  log_use wsepro "Instalar WS-ePro"
  ensure_base || return 1
  need_port wsepro "$PORT_WSEPRO" || return 1
  info "Instalando WS-ePro..."
  install_tools
  uvloop_install
  unit_wsepro
}

unit_wsepro() {   # WebSocket hacia Dropbear (o SSH si Dropbear no esta instalado)
  mkunit vps-wsepro "WS-ePro (WebSocket a Dropbear/SSH)" "$(proxy_exec "$PORT_WSEPRO" "$(wsepro_target)" 101)"
  fw_sync
  verify wsepro "WS-ePro"
}

inst_squid() {
  log_use squid "Instalar Squid"
  ensure_base || return 1
  need_port squid "$PORT_SQUID" || return 1
  info "Instalando Squid..."
  apt_i squid || return 1
  conf_squid
}

squid_dropin() {   # mas conexiones a la vez y reinicio automatico si Squid se cae
  mkdir -p /etc/systemd/system/squid.service.d
  printf '[Service]\nLimitNOFILE=65535\nRestart=on-failure\nRestartSec=3\nOOMScoreAdjust=-250\n' \
    > /etc/systemd/system/squid.service.d/vpspanel.conf
  systemctl daemon-reload
}
conf_squid() {
  local ips out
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
EOF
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
  set -e
  case $(uname -m) in
    x86_64|amd64)  a=64 ;;
    aarch64|arm64) a=arm64-v8a ;;
    *) echo "Arquitectura no soportada: $(uname -m)"; exit 1 ;;
  esac
  t=$(mktemp -d)
  trap 'rm -rf "$t"' EXIT
  curl -fsSL --retry 3 --connect-timeout 15 -o "$t/v2.zip" "$V2_RELEASE/v2ray-linux-$a.zip"
  curl -fsSL --retry 3 --connect-timeout 15 -o "$t/v2.dgst" "$V2_RELEASE/v2ray-linux-$a.zip.dgst"
  want=$(awk -F'= *' 'toupper($1) ~ /SHA2-256|SHA256/ {print $2; exit}' "$t/v2.dgst" | tr -d '[:space:]')
  got=$(sha256sum "$t/v2.zip" | awk '{print $1}')
  echo "SHA256 esperado: $want"
  echo "SHA256 obtenido: $got"
  [ -n "$want" ] && [ "$want" = "$got" ] || { echo "La verificacion SHA256 de V2Ray fallo"; exit 1; }
  unzip -oq "$t/v2.zip" -d "$t/x"
  install -m755 "$t/x/v2ray" /usr/local/bin/v2ray
  mkdir -p /usr/local/share/v2ray
  for f in geoip.dat geosite.dat; do [ -f "$t/x/$f" ] && install -m644 "$t/x/$f" /usr/local/share/v2ray/; done
  /usr/local/bin/v2ray version | head -1
)

v2_write_config() {   # config con las cuentas de v2ray.db (asi una reinstalacion no las pierde)
  local clients
  clients=$(awk -F'|' 'NF >= 2 && $1 != "" && $2 != "" {
              printf "%s{\"id\":\"%s\",\"alterId\":0,\"email\":\"%s\"}", (n++ ? "," : ""), $2, $1 }' "$V2DB")
  mkdir -p "$(dirname "$V2CFG")"
  cat > "$V2CFG" <<EOF
{
  "log": { "loglevel": "warning", "access": "none" },
  "policy": { "levels": { "0": { "connIdle": 900, "uplinkOnly": 5, "downlinkOnly": 10 } } },
  "inbounds": [
    {
      "port": $PORT_V2RAY,
      "listen": "0.0.0.0",
      "protocol": "vmess",
      "settings": { "clients": [$clients] },
      "streamSettings": {
        "network": "ws",
        "wsSettings": { "path": "$V2PATH" }
      }
    }
  ],
  "outbounds": [ { "protocol": "freedom" } ]
}
EOF
  chmod 644 "$V2CFG"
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
Environment=V2RAY_LOCATION_ASSET=/usr/local/share/v2ray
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

inst_v2ray() {
  log_use v2ray "Instalar V2Ray"
  ensure_base || return 1
  need_port v2ray "$PORT_V2RAY" || return 1
  info "Instalando V2Ray..."
  if [[ -n ${FORCE:-} || ! -x /usr/local/bin/v2ray ]]; then
    run "Descargando V2Ray (release oficial)" v2_download || return 1
  fi
  v2_write_config
  v2_unit
  v2_test || return 1
  svc_restart v2ray
  fw_sync
  verify v2ray V2Ray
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
  set -e
  case $(uname -m) in x86_64|amd64) ga=amd64 ;; aarch64|arm64) ga=arm64 ;; *) echo "Arquitectura no soportada"; exit 1 ;; esac
  if [ -x /usr/local/go/bin/go ] && /usr/local/go/bin/go version | grep -q "go$GO_VERSION "; then exit 0; fi
  curl -fsSL --retry 3 --connect-timeout 15 -o /tmp/go.tgz "https://go.dev/dl/go${GO_VERSION}.linux-${ga}.tar.gz"
  echo "${GO_SHA256[$ga]}  /tmp/go.tgz" | sha256sum -c -
  rm -rf /usr/local/go
  tar -C /usr/local -xzf /tmp/go.tgz
  rm -f /tmp/go.tgz
  /usr/local/go/bin/go version
)

build_dnstt() (
  set -e
  t=$(mktemp -d)
  trap 'rm -rf "$t"' EXIT
  git clone "$DNSTT_REPO" "$t/dnstt"
  cd "$t/dnstt"
  git checkout -q "$DNSTT_COMMIT" || echo "aviso: no existe el commit $DNSTT_COMMIT, se usa el ultimo"
  cd dnstt-server
  export GOPATH=$t/gopath GOCACHE=$t/gocache GOFLAGS=-mod=mod CGO_ENABLED=0 GOTOOLCHAIN=local
  /usr/local/go/bin/go build -o /usr/local/bin/dnstt-server .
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
    "ExecStartPre=-$ipt -w -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT --to-ports $PORT_SLOWDNS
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
  set -e
  umask 077
  cd "$OVPN_DIR"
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
    -keyout ca.key -out ca.crt
  openssl req -new -config pki.cnf -newkey rsa:2048 -nodes -sha256 -subj /CN=vps-panel-server \
    -keyout server.key -out server.csr
  openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 3650 -sha256 \
    -extfile pki.cnf -extensions v3_srv -out server.crt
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
ovpn_conf() {
  local plugin ver ciph proto
  plugin=$(find /usr/lib -name openvpn-plugin-auth-pam.so 2>/dev/null | head -1)
  [[ -n $plugin ]] || { err "No se encontro openvpn-plugin-auth-pam.so (paquete openvpn incompleto)"; return 1; }
  printf 'auth     required pam_unix.so\naccount  required pam_unix.so\n' > /etc/pam.d/openvpn-vpspanel
  ver=$(openvpn --version 2>/dev/null | awk 'NR==1{print $2}')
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
server ${OVPN_NET%/*} 255.255.255.0
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
push "dhcp-option DNS 8.8.8.8"
keepalive 10 120
tcp-nodelay
$ciph
auth SHA256
tls-version-min 1.2
persist-key
persist-tun
verify-client-cert none
username-as-common-name
duplicate-cn
plugin $plugin openvpn-vpspanel
max-clients 250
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
# configuracion (server-udp.conf), su red (10.8.1.0/24) y su archivo de cliente (cliente-udp.ovpn).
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
  local plugin ver ciph proto pam
  plugin=$(find /usr/lib -name openvpn-plugin-auth-pam.so 2>/dev/null | head -1)
  [[ -n $plugin ]] || { err "No se encontro openvpn-plugin-auth-pam.so (paquete openvpn incompleto)"; return 1; }
  # la misma regla de PAM que usa OpenVPN TCP: solo se escribe si falta o es distinta (el TCP no se entera)
  pam=$'auth     required pam_unix.so\naccount  required pam_unix.so'
  [[ $(cat /etc/pam.d/openvpn-vpspanel 2>/dev/null) == "$pam" ]] || printf '%s\n' "$pam" > /etc/pam.d/openvpn-vpspanel
  ver=$(openvpn --version 2>/dev/null | awk 'NR==1{print $2}')
  if dpkg --compare-versions "${ver:-2.4}" ge 2.5; then
    ciph="data-ciphers $(ovpn_ciphers)"$'\ndata-ciphers-fallback AES-128-CBC'
  else
    ciph=$'cipher AES-128-CBC\nncp-ciphers AES-128-GCM:AES-256-GCM'
  fi
  proto=udp; [[ -e /proc/net/if_inet6 ]] || proto=udp4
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
server ${OVPN_UDP_NET%/*} 255.255.255.0
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
push "dhcp-option DNS 8.8.8.8"
keepalive 10 60
$ciph
auth SHA256
tls-version-min 1.2
persist-key
persist-tun
verify-client-cert none
username-as-common-name
duplicate-cn
plugin $plugin openvpn-vpspanel
max-clients 250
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
# conecta y con datos moviles no. El disfraz VEIL (HTTP BRUMA) cifra cada datagrama con una clave del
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
veil_name() {   # como se llama la linea del disfraz en el .ovpn (la clave se mezcla con ese nombre)
  local n
  n=$(veil_get NAME)
  # Activado con un panel anterior: los perfiles ya entregados llevan otro nombre. Se conserva para que sigan valiendo.
  [[ -n $n ]] || n=$(sed -n 's/^\([a-z][a-z]*-veil\) .*/\1/p' "$BASE/openvpn/cliente-udp-veil.ovpn" 2>/dev/null | head -n1)
  [[ $n =~ ^[a-z]+-veil$ ]] || n=bruma-veil
  echo "$n"
}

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
"""vps-veil.py - rele UDP "veil" de HTTP BRUMA para OpenVPN (lo instala VPS PANEL, opcion de menu 31).

Algunos operadores moviles reconocen OpenVPN por su primer paquete y cortan el flujo. Este rele escucha en una ventana de
puertos UDP, abre los datagramas cifrados que manda HTTP BRUMA (sin cabecera reconocible, de tamano variable y hacia puertos
distintos) y se los entrega a OpenVPN (127.0.0.1:1194). Lo que OpenVPN contesta vuelve cifrado por el mismo puerto por el
que llego el ultimo paquete de ese cliente. OpenVPN conserva su propio TLS: esto solo oculta la forma del trafico.

Lo que llega a la ventana y NO es veil (por ejemplo los clientes de UDP Custom, que saltan por los puertos 1-9999) no se
pierde: si el conf trae FALLBACK=127.0.0.1:PUERTO, el rele se lo pasa tal cual a UDP Custom y devuelve sus respuestas al
cliente por el mismo puerto de la ventana, igual que haria el DNAT de UDP Custom si la ventana no estuviera apartada.

Formato de cada datagrama (todo salvo el nonce va cifrado):
    nonce(8) | cuerpo cifrado | etiqueta(4)
    cuerpo = sesion(4, BE) | longitud(2, BE) | datos | relleno
    ek = SHA256(NAME + "-enc" + K)   mk = SHA256(NAME + "-mac" + K)   (NAME: el nombre de la linea del .ovpn, "bruma-veil")
    bloque i del flujo de cifrado = SHA256(ek + nonce + be32(i))
    etiqueta = HMAC-SHA256(mk, nonce + cuerpo cifrado)[:4]
Es el mismo formato que OvpnVeil.kt (HTTP BRUMA). Solo biblioteca estandar (Python 3.6 o mas nuevo).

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

# Vector conocido (el mismo que comprueban las pruebas de HTTP BRUMA): clave 000102..0f, sesion 0x01020304,
# nonce 0001020304050607, datos 'hola veil', relleno 3.
KAT_KEY = bytes(range(16))
KAT_SESSION = 0x01020304
KAT_NONCE = bytes(range(8))
KAT_DATA = b"hola veil"
KAT_PAD = 3
KAT_WIRE = "00010203040506071b9eb26d42cab75a5af83e45137b28403afc23b8e4c2"

NAME = "bruma-veil"


def derive(key, name=NAME):
    return (hashlib.sha256((name + "-enc").encode() + key).digest(),
            hashlib.sha256((name + "-mac").encode() + key).digest())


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
    def __init__(self, key, name=NAME):
        self.ek, self.mk = derive(key, name)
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
    veil = Veil(key, conf.get("NAME") or NAME)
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


def probe(host, ports, key_hex, timeout, name=NAME):
    """Envia un saludo OpenVPN (14 bytes) disfrazado y comprueba que llega la respuesta (26 bytes, 0x40)."""
    lo, hi = parse_ports(ports)
    veil = Veil(bytes.fromhex(key_hex), name)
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
        return probe(opt("--probe"), opt("--ports", "6000-6063"), opt("--key"), float(opt("--timeout", "4")), opt("--name", NAME))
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
rule=(-p udp -m udp --dport "$R" -m comment --comment bruma-veil -j ACCEPT)
case ${1:-} in
  up)
    ipt -C INPUT "${rule[@]}" 2>/dev/null || ipt -I INPUT 1 "${rule[@]}" 2>/dev/null ||
      ipt -I INPUT 1 -p udp --dport "$R" -j ACCEPT 2>/dev/null
    if [[ $(ipt -t nat -S PREROUTING 2>/dev/null | sed -n 2p) != *"--comment bruma-veil"* ]]; then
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

veil_client() {   # archivo .ovpn con el disfraz: lo de OpenVPN UDP mas la clave y la ventana (solo HTTP BRUMA)
  local w n
  w=$(veil_win); n=$(veil_name)      # antes de volver a escribir el archivo: puede salir de el
  mkdir -p "$BASE/openvpn"
  {
    echo "# VPS PANEL - OpenVPN UDP con disfraz VEIL (HTTP BRUMA). Usuario y contrasena: los de tu cuenta SSH."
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
    echo "ignore-unknown-option $n"
    echo "$n $(veil_get KEY) $w"
    echo "verb 3"
    echo "<ca>"
    cat "$OVPN_DIR/ca.crt"
    echo "</ca>"
  } > "$BASE/openvpn/cliente-udp-veil.ovpn"
}

veil_show() {
  veil_installed || { err "El disfraz VEIL no esta activado (OPENVPN UDP > ACTIVAR DISFRAZ VEIL)."; return 1; }
  veil_client
  info "Importalo en HTTP BRUMA (Protocolo > OpenVPN > Pegar). Usuario y contrasena = cuenta SSH:"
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
    if out=$(python3 /usr/local/bin/vps-veil.py --probe 127.0.0.1 --ports "$w" --key "$key" --name "$(veil_name)" --timeout 4 2>&1); then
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

inst_veil() {   # activa el disfraz VEIL (opcional); repetirlo conserva la clave y los perfiles ya entregados
  local w key up busy fb name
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
  name=$(veil_name)
  mkdir -p "$VEIL_DIR" && chmod 700 "$VEIL_DIR"
  [[ -x /usr/local/bin/vps-veil-fw ]] && /usr/local/bin/vps-veil-fw down      # quita las reglas de una version anterior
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
NAME=$name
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
  mkunit "$VEIL_UNIT" "VEIL - rele UDP cifrado para OpenVPN" \
    "$(command -v python3 || echo /usr/bin/python3) /usr/local/bin/vps-veil.py --conf $VEIL_DIR/veil.conf" \
    "ExecStartPre=-/usr/local/bin/vps-veil-fw up
ExecStopPost=-/usr/local/bin/vps-veil-fw down" \
    "After=vps-firewall.service ufw.service firewalld.service netfilter-persistent.service nftables.service"
  veil_check || return 1
  [[ -n ${NOSTART:-} ]] && return 0
  info "Archivo para HTTP BRUMA: $BASE/openvpn/cliente-udp-veil.ovpn (usuario y contrasena = cuenta SSH)"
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
  if out=$(python3 /usr/local/bin/vps-veil.py --probe 127.0.0.1 --ports "$w" --key "$key" --name "$(veil_name)" --timeout 4 2>&1); then
    field "PRUEBA VEIL:" "OK: ${out#PROBE OK: }" "$GRN"
  else
    field "PRUEBA VEIL:" "FALLA: ${out#PROBE FALLO: }" "$RED"
  fi
  if [[ $(iptables -w -t nat -S PREROUTING 2>/dev/null | sed -n 2p) == *"--comment bruma-veil"* ]]; then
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
  set -e
  t=$(mktemp -d)
  trap 'rm -rf "$t"' EXIT
  git clone "$WGGO_REPO" "$t/wg" || git clone https://github.com/WireGuard/wireguard-go "$t/wg"
  cd "$t/wg"
  git checkout -q "$WGGO_TAG"
  export GOPATH=$t/gopath GOCACHE=$t/gocache GOFLAGS=-mod=mod CGO_ENABLED=0 GOTOOLCHAIN=local
  /usr/local/go/bin/go build -o /usr/local/bin/wireguard-go .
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

wg_add() {
  local n ip i used spub cpriv psk f
  [[ -f $WG_CONF ]] || { err "WireGuard no esta instalado."; return 1; }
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
  local n sel
  [[ -f $WG_CONF ]] || { err "WireGuard no esta instalado."; return 1; }
  wg_clients | grep -q . || { warn "No hay clientes"; return 0; }
  while read -r n; do
    printf ' %s%-16s%s %s\n' "$WHT" "$n" "$RST" \
      "$(awk -v n="$n" '/^### Client /{c = ($3 == n)} c && /^AllowedIPs/{print $3; exit}' "$WG_CONF")"
  done < <(wg_clients)
  rd "VER LA CONFIGURACION DE (ENTER = ninguno, 0 = volver): " sel
  [[ $sel == 0 ]] && return 3
  [[ -n $sel ]] && wg_print "$sel"
  return 0
}

# ------------------------------ Psiphon -------------------------------
psi_download() (
  set -e
  t=$(mktemp)
  trap 'rm -f "$t"' EXIT
  curl -fsSL --retry 3 --connect-timeout 15 --max-time 600 -o "$t" "$PSIPHON_URL"
  got=$(sha256sum "$t" | awk '{print $1}')
  echo "SHA256 esperado: $PSIPHON_SHA256"
  echo "SHA256 obtenido: $got"
  [ "$got" = "$PSIPHON_SHA256" ] || { echo "La verificacion SHA256 de psiphond fallo"; exit 1; }
  install -m755 "$t" /usr/local/bin/psiphond
)

psi_generate() (   # configuracion y server entry nuevos para la IP y los puertos actuales
  set -e
  mkdir -p "$PSI_DIR"
  cd "$PSI_DIR"
  rm -f psiphond.config psiphond-traffic-rules.config psiphond-osl.config psiphond-tactics.config server-entry.dat
  /usr/local/bin/psiphond -ipaddress "$IP" -web 0 \
    -protocol "OSSH:$PORT_PSIPHON" -protocol "UNFRONTED-MEEK-OSSH:$(( PORT_PSIPHON + 1 ))" generate
  # escucha en todas las interfaces: en VPS con NAT (Oracle, AWS, GCP) la IP publica no esta en la interfaz
  jq --arg u "127.0.0.1:$PORT_BADVPN" '.ServerIPAddress = "0.0.0.0" | .UDPInterceptUdpgwServerAddress = $u' \
    psiphond.config > psiphond.config.tmp
  mv psiphond.config.tmp psiphond.config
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
    "WorkingDirectory=$PSI_DIR"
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
  echo "$u:$p" | chpasswd
  px_del "$u"                                     # una cuenta normal no tiene hora exacta de vencimiento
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
  if ! echo "$u:$pass" | chpasswd; then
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
acct_table() {   # archivo
  local db=$1 kind=v2 n p e l d c now sta num t r
  local -A LK=() PXT=()
  [[ $db == "$USERDB" ]] && kind=ssh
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
  while IFS='|' read -r n p e l; do
    [[ -n $n ]] || continue
    ACCT+=("$n")
    if [[ -n ${PXT[$n]:-} ]]; then   # prueba: fecha de su hora de vencimiento y horas que faltan (24h, 5h...)
      r=$(( PXT[$n] - now ))
      printf -v t '%(%F)T' "${PXT[$n]}"; fdate "$t"
      if (( r > 0 )); then d="$(( (r + 3599) / 3600 ))h"; c=$GRN; else d=0; c=$RED; fi
    else
      days_left "$e" "$now"; d=$DL; fdate "$e"
      if (( d < 0 )); then c=$RED; else c=$GRN; fi
    fi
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
  local db=$1 sel n
  PICK=
  grep -q '^[^|]' "$db" 2>/dev/null || { warn "No hay cuentas creadas"; return 1; }
  acct_table "$db"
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
    row+=$(printf '%s%-17.17s%s' "$WHT" "$u" "$RST")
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
  local u list
  local -a gone=() failed=()
  (( $# > 20 )) && info "Eliminando $# cuentas..."
  for u in "$@"; do
    valid_name "$u" || { failed+=("$u"); continue; }
    if id "$u" >/dev/null 2>&1 && ! panel_uid "$u"; then      # root o cuenta del sistema: nunca se borra
      warn "$u es del sistema: solo se quita de la lista."
      gone+=("$u"); continue
    fi
    pkill -KILL -u "$u" 2>/dev/null
    userdel -f "$u" 2>/dev/null
    if id "$u" >/dev/null 2>&1; then failed+=("$u"); else gone+=("$u"); fi
  done
  if (( ${#gone[@]} )); then
    list=$(IFS='|'; printf '%s' "${gone[*]}")
    db_filter "$USERDB" awk -F'|' -v list="|$list|" 'index(list, "|" $1 "|") == 0' \
      || err "No se pudo actualizar la lista del panel."
    [[ -s $PX_DB ]] && db_filter "$PX_DB" awk -F'|' -v list="|$list|" 'index(list, "|" $1 "|") == 0'
  fi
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
  while IFS='|' read -r u _; do [[ -n $u ]] && all+=("$u"); done < "$USERDB"
  (( ${#all[@]} )) || { warn "No hay cuentas creadas"; return 1; }
  ssh_confirm_delete all "${all[@]}" || return $?
  ssh_remove "${all[@]}"
}

ssh_renew() {
  local u d exp
  pick_account "$USERDB" || return $?
  u=$PICK
  valid_name "$u" && grep -q "^${u}|" "$USERDB" || { err "Usuario no encontrado"; return 1; }
  rd_def0 "DIAS DESDE HOY PARA $u [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  exp=$(date -d "+$d days" +%F)
  # al renovar, una cuenta de prueba pasa a ser normal (vence por fecha, ya no a una hora exacta)
  usermod -e "$exp" "$u" && db_set "$u" 3 "$exp" && px_del "$u" && ok "$u vence el $exp"
}

ssh_passwd() {
  local u p
  menu_end1 VOLVER "$BTN_REDW"
  rd0 "USUARIO: " u || return 3
  [[ -n $u ]] || return 3
  valid_name "$u" && grep -q "^${u}|" "$USERDB" || { err "Usuario no encontrado"; return 1; }
  rd_pass0 "NUEVA CONTRASENA:" p || return 3
  [[ $p != *"|"* && -n $p ]] || { err "La contrasena no puede contener '|'"; return 1; }
  echo "$u:$p" | chpasswd && db_set "$u" 2 "$p" && ok "Nueva contrasena de $u: $p"
}

# ------------------------- Cuentas V2Ray (originales) -----------------
v2_edit() {
  local t; t=$(mktemp)
  if jq "$@" "$V2CFG" > "$t"; then cat "$t" > "$V2CFG"; rm -f "$t"
  else rm -f "$t"; err "No se pudo editar $V2CFG"; return 1; fi
}

v2_link() { # nombre uuid
  local j
  j=$(jq -nc --arg ps "$1" --arg add "$(get_host)" --arg id "$2" --arg port "$PORT_V2RAY" --arg path "$V2PATH" \
    '{v:"2",ps:$ps,add:$add,port:$port,id:$id,aid:"0",net:"ws",type:"none",host:"",path:$path,tls:""}')
  echo "vmess://$(printf '%s' "$j" | base64 -w0)"
}

v2_need() { [[ -f $V2CFG ]] || { err "V2Ray no esta instalado (Protocolos > V2RAY)."; return 1; }; }


v2_delete() {
  v2_need || return 1
  local n c
  pick_account "$V2DB" || return $?
  n=$PICK
  valid_name "$n" && grep -q "^${n}|" "$V2DB" || { err "Cuenta no encontrada"; return 1; }
  rd "ELIMINAR LA CUENTA $n? (s/N): " c
  [[ $c == [sS]* ]] || return 3
  v2_edit --arg em "$n" '.inbounds[0].settings.clients |= map(select(.email != $em))' || return 1
  db_filter "$V2DB" awk -F'|' -v n="$n" '$1 != n' || { err "No se pudo actualizar v2ray.db"; return 1; }
  systemctl restart v2ray
  ok "Cuenta $n eliminada"
}

v2_renew() {
  local n d exp
  pick_account "$V2DB" || return $?
  n=$PICK
  valid_name "$n" && grep -q "^${n}|" "$V2DB" || { err "Cuenta no encontrada"; return 1; }
  rd_def0 "DIAS DESDE HOY PARA $n [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  exp=$(date -d "+$d days" +%F)
  db_filter "$V2DB" env U="$n" V="$exp" awk -F'|' -v OFS='|' '$1==ENVIRON["U"]{$3=ENVIRON["V"]}1' \
    || { err "No se pudo actualizar v2ray.db"; return 1; }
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
  [[ $k == ovpnudp ]] && veil_installed && veil_remove      # el disfraz VEIL no sirve sin OpenVPN UDP
  case $k in
    ssl)       systemctl stop vps-sslws >/dev/null 2>&1
               rm -f /etc/systemd/system/vps-sslws.service "$BASE/stunnel.conf" ;;
    badvpn)    rm -f /usr/local/bin/badvpn-udpgw ;;
    squid)     run "Quitando squid" apt-get purge -y squid
               rm -f /etc/systemd/system/squid.service.d/vpspanel.conf ;;
    v2ray)     rm -f /usr/local/bin/v2ray "$V2CFG" /etc/systemd/system/v2ray.service       # las cuentas quedan en v2ray.db
               rm -rf /usr/local/share/v2ray /etc/systemd/system/v2ray.service.d ;;
    udp)       /usr/local/bin/vps-fw udpclean "$PORT_UDP"; rm -rf /etc/udp-custom "$UDP_RESERVA" ;;
    slowdns)   rm -f /usr/local/bin/dnstt-server ;;                                        # las llaves quedan en $BASE/slowdns
    openvpn)   rm -f "$OVPN_DIR/server.conf"                                               # la CA queda: el .ovpn sigue valido
               [[ -f $OVPN_DIR/server-udp.conf ]] || rm -f /etc/pam.d/openvpn-vpspanel ;;  # la regla de PAM la sigue usando OpenVPN UDP
    ovpnudp)   rm -f "$OVPN_DIR/server-udp.conf"                                           # la CA queda: el .ovpn sigue valido
               [[ -f $OVPN_DIR/server.conf ]] || rm -f /etc/pam.d/openvpn-vpspanel ;;      # la regla de PAM la sigue usando OpenVPN TCP
    wireguard) mkdir -p "$BASE/wireguard"; mv -f "$WG_CONF" "$BASE/wireguard/wg0.conf.bak" 2>/dev/null ;;
    psiphon)   rm -f /usr/local/bin/psiphond ;;                                            # las llaves quedan en $PSI_DIR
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
  cfg_ssh
  apply_proto dropbear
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
  local ct r d=1048576
  r=$(ram_mb); [[ $r =~ ^[0-9]+$ ]] || r=1024
  (( r < 900 )) && d=524288                        # buffer inicial de los sockets UDP (rafagas sin perdidas)
  printf '%s\n' \
    'net.core.rmem_max|16777216|max' 'net.core.wmem_max|16777216|max' \
    "net.core.rmem_default|$d|max" "net.core.wmem_default|$d|max" \
    'net.ipv4.udp_rmem_min|16384|max' 'net.ipv4.udp_wmem_min|16384|max' \
    'net.core.netdev_budget|600|max' 'net.ipv4.tcp_max_syn_backlog|8192|max' \
    'net.ipv4.tcp_fin_timeout|30|min' \
    'net.core.netdev_max_backlog|16384|max' 'net.core.somaxconn|4096|max' \
    'net.core.default_qdisc|fq|set' \
    'net.ipv4.tcp_rmem|16777216|top' 'net.ipv4.tcp_wmem|16777216|top' \
    'net.ipv4.tcp_mtu_probing|1|set' 'net.ipv4.tcp_slow_start_after_idle|0|set' \
    'net.ipv4.tcp_notsent_lowat|131072|min' 'net.ipv4.tcp_tw_reuse|1|set' \
    'net.ipv4.tcp_keepalive_time|300|min' 'net.ipv4.tcp_keepalive_intvl|30|min' \
    'net.ipv4.tcp_keepalive_probes|5|min'
  modprobe tcp_bbr 2>/dev/null
  grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null &&
    echo 'net.ipv4.tcp_congestion_control|bbr|set'
  if [[ -e /proc/sys/net/netfilter/nf_conntrack_max ]]; then   # solo si hay NAT (UDP Custom, OpenVPN...)
    ct=$(( r * 128 )); (( ct < 65536 )) && ct=65536; (( ct > 1048576 )) && ct=1048576
    printf '%s\n' "net.netfilter.nf_conntrack_max|$ct|max" \
      'net.netfilter.nf_conntrack_tcp_timeout_established|7440|min' \
      'net.netfilter.nf_conntrack_udp_timeout_stream|180|max'
  fi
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
  if proxy_installed && ! uvloop_ok && uvloop_install; then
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
    w=$(sed -n 's/.*--max-connections-for-client \([0-9]*\).*/\1/p' /etc/systemd/system/vps-badvpn.service 2>/dev/null | head -1)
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
    w=$(sed -n 's/.* -W \([0-9]*\) .*/\1/p' /etc/systemd/system/vps-dropbear.service 2>/dev/null | head -1)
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
  rm -f "$f"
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
  menu_end1
  rd0 "Dominio (vacio = certificado autofirmado con la IP): " d || return 3
  if [[ -z $d ]]; then
    rm -f "$DOMAIN_F"
    mk_selfsigned "$IP"
    ok "Certificado autofirmado generado"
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
for u in vps-ws vps-socks vps-wsepro v2ray squid vps-psiphon; do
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
  certbot certonly --standalone -d "$d" --non-interactive --agree-tos --register-unsafely-without-email 2>&1 | tee -a "$LOG"
  rc=${PIPESTATUS[0]}
  /etc/letsencrypt/renewal-hooks/post/vpspanel.sh
  (( rc == 0 )) || { err "certbot fallo: verifica que $d apunte a $IP y que el puerto 80 este abierto en el proveedor."; return 1; }

  echo "$d" > "$DOMAIN_F"
  /etc/letsencrypt/renewal-hooks/deploy/vpspanel.sh
  ok "Certificado Let's Encrypt instalado para $d"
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

autostart_on() { grep -q 'vpspanel-autostart' /root/.bashrc 2>/dev/null; }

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
  netopt_on && netopt_revert >/dev/null 2>&1     # el kernel y la red vuelven a los valores que tenian
  while IFS='|' read -r u p _; do
    [[ -n $u ]] || continue
    if id "$u" >/dev/null 2>&1 && ! panel_uid "$u"; then continue; fi   # nunca root ni cuentas del sistema
    pkill -KILL -u "$u" 2>/dev/null; userdel -f "$u" 2>/dev/null
  done < "$USERDB"
  for s in vps-dropbear vps-stunnel vps-sslws vps-badvpn vps-ws vps-socks vps-wsepro vps-slowdns \
           udp-custom vps-psiphon vps-firewall vps-netopt; do
    systemctl disable --now "$s" >/dev/null 2>&1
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
  web_purge                                      # la pagina web de cuentas (si estaba instalada)
  rm -rf /etc/udp-custom
  rm -f /usr/local/bin/{vps-ws.py,vps-proxy.py,vps-probe,vps-fw,vps-sessions,vps-limiter,vps-cleanup,vps-rollback,vps-netopt,badvpn-udpgw,dnstt-server,psiphond,wireguard-go}
  rm -f /etc/systemd/system/vps-netopt.service "$NETOPT_CONF" "$NETOPT_MODS" "$NETOPT_HASH" "$UDP_RESERVA"
  rm -f /etc/systemd/system/squid.service.d/vpspanel.conf
  rm -f /etc/cron.d/vpspanel /etc/sysctl.d/99-vpspanel.conf /etc/sysctl.d/99-vpspanel-forward.conf
  rm -f /etc/ssh/sshd_config.d/00-vpspanel.conf /etc/ssh/sshd_config.d/01-vpspanel-root.conf
  rm -f /etc/letsencrypt/renewal-hooks/{pre,post,deploy}/vpspanel.sh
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
BK_SKIP='^(\.prep|\.helpers|\.netopt(\.base)?|netopt\.(orig|99)|[^/]*\.lock|fw\.(ports|nat)|health\.list|.*\.tmp|(.*/)?\.tmp-.*)$'
BK_DBS='^(users\.db|v2ray\.db|users\.exp|quick\.seq|test\.seq)$'   # se unen aparte al restaurar

bk_files() { ls -1 "$BK_DIR"/vpspanel-*.tar.gz 2>/dev/null | LC_ALL=C sort -r; }   # la mas reciente primero

mf_get() {   # clave MANIFEST  ->  valor (solo caracteres seguros: la copia puede venir de otro VPS)
  sed -n "s/^$1=//p" "$2" 2>/dev/null | head -1 | tr -cd 'A-Za-z0-9 ._:/@+,-' | cut -c1-60
}

bk_fingerprint() {   # huella rapida (nombres, tamanos, fechas): si no cambio, no hace falta copiar
  {                    # sin candados ni temporales (el cron abre cleanup.lock cada minuto)
    find "$BASE" -type f ! -name '*.lock' ! -name '*.tmp' ! -name '.tmp-*' ! -name 'fw.ports' ! -name 'fw.nat' \
      ! -name 'health.list' ! -name '.prep' ! -name '.helpers' ! -name '.netopt*' -printf '%P %s %T@\n' 2>/dev/null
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
  fp=$(bk_fingerprint)
  [[ $why == auto && $fp == "$(cat "$BK_DIR/.fp" 2>/dev/null)" ]] && return 3
  free=$(df -Pk "$BK_DIR" 2>/dev/null | awk 'NR == 2 {print $4}')
  if [[ $free =~ ^[0-9]+$ ]] && (( free < 10240 )); then
    err "Disco casi lleno (menos de 10 MB): no se crea la copia."; return 1
  fi
  tmp=$(mktemp -d "$BK_DIR/.stage-XXXXXX") || return 1
  if ! bk_collect "$tmp"; then rm -rf "$tmp"; err "No se pudieron reunir los datos para la copia."; return 1; fi
  h=$(bk_datahash "$tmp")
  if [[ $why == auto && $h == "$(cat "$BK_DIR/.hash" 2>/dev/null)" ]]; then   # solo cambiaron fechas
    echo "$fp" > "$BK_DIR/.fp"; rm -rf "$tmp"; return 3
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
  echo "$h" > "$BK_DIR/.hash"; echo "$fp" > "$BK_DIR/.fp"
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

bk_auto() {   # copia automatica silenciosa (solo si algo cambio)
  [[ -z ${NO_AUTOBK:-} && $EUID -eq 0 && -d $BASE ]] || return 0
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
  for k in $(sed -n 's/^protocols=//p' "$m" | head -1 | tr -cd 'a-z '); do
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
  local w=$1 s=$1/vpspanel-backup f u p e l h a b k fp0 fp1 ban0 ban1
  local -A BH=()
  RST_N=0; RST_BAD=0
  fp0=$(bk_cfg_fp); ban0=$(cat "$BANNER" 2>/dev/null | sha256sum)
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
  while IFS='|' read -r u p e l; do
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
  # 3) bases de cuentas: las de la copia + las actuales que no estan en ella
  db_filter "$USERDB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$w/acc.ssh" - \
    || { err "No se pudo escribir users.db"; return 1; }
  awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } ($1 in a) && $2 ~ /^[0-9]+$/' "$w/acc.ssh" "$s/base/users.exp" > "$w/acc.px"
  db_filter "$PX_DB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; next } FILENAME == ARGV[2] { print; next } !($1 in a)' \
    "$w/acc.ssh" "$w/acc.px" -
  awk -F'|' 'NF >= 3 && $1 ~ /^[a-z_][a-z0-9_-]*$/ && $2 ~ /^[0-9a-fA-F-]+$/ && $3 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/' \
    "$s/base/v2ray.db" > "$w/acc.v2"
  db_filter "$V2DB" awk -F'|' 'FILENAME == ARGV[1] { a[$1]; print; next } !($1 in a)' "$w/acc.v2" - \
    || { err "No se pudo escribir v2ray.db"; return 1; }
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
      for k in dropbear ws socks wsepro squid ssl v2ray badvpn openvpn ovpnudp wireguard slowdns udp psiphon; do apply_proto "$k"; done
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
  local k n=0
  local -a bad=()
  ensure_base || return 1
  [[ -s $BASE/slowdns/ns ]] && SLOWDNS_NS=$(head -n1 "$BASE/slowdns/ns")   # sin volver a preguntar el NS
  for k in dropbear ssl badvpn ws socks wsepro squid v2ray udp slowdns openvpn ovpnudp wireguard psiphon; do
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
  while IFS='|' read -r u p e l; do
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
      for k in $(sed -n 's/^protocols=//p' "$REC_MAN" | head -1 | tr -cd 'a-z '); do
        [[ -n ${INST[$k]:-} ]] && ! proto_installed "$k" && pl+="$k "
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
  local rsum='' rver='' csum cur
  [[ -s $UPD_AVAIL ]] && read -r rsum rver < "$UPD_AVAIL"
  [[ $rsum =~ ^[0-9a-f]{64}$ ]] || return 1
  csum=$(sha256sum "$PANEL_BIN" 2>/dev/null | cut -d' ' -f1)
  [[ -n $csum && $csum != "$rsum" ]] || return 1               # igual a lo instalado (o no hay panel instalado)
  cur=$(ver_of "$PANEL_BIN")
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
inst_udp() {
  log_use udp "Instalar UDP Custom"
  ensure_base || return 1
  need_port udp "$PORT_UDP" udp || return 1
  case $(uname -m) in
    x86_64|amd64) ;;
    *) err "UDP Custom solo tiene binario para x86_64 (este servidor es $(uname -m))"; return 1 ;;
  esac

  local dir=/etc/udp-custom tmp url=${UDPCUSTOM_URL:-$UDP_BIN_URL} sum
  if [[ -n ${FORCE:-} || ! -x $dir/udp-custom ]]; then
    tmp=$(mktemp)
    if ! run "Descargando UDP Custom" \
         curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 180 -o "$tmp" "$url"; then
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

# UDP Custom escucha en un puerto que el kernel tambien reparte a las conexiones salientes (por
# defecto, de 32768 a 60999). Con miles de sockets de BadVPN, uno puede quedarse con el justo cuando
# UDP Custom se reinicia, y entonces no arranca ("address already in use") hasta que ese socket se
# cierra. Apartar el puerto impide que el kernel lo entregue; escuchar en el sigue igual.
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

udp_reserve() {   # aparta el puerto de UDP Custom ahora y en cada arranque (conserva los ya apartados)
  local cur
  [[ $PORT_UDP =~ ^[0-9]+$ ]] || return 0
  cur=$(sysctl -n net.ipv4.ip_local_reserved_ports 2>/dev/null) || return 0
  puerto_en_lista "$PORT_UDP" "$cur" || cur=${cur:+$cur,}$PORT_UDP
  if ! sysctl -qw "net.ipv4.ip_local_reserved_ports=$cur" >> "$LOG" 2>&1; then
    logln "no se pudo apartar el puerto $PORT_UDP (el proveedor no lo permite)"; return 0
  fi
  printf '%s\n' '# VPS PANEL: puerto de UDP Custom apartado (ninguna conexion saliente lo puede ocupar)' \
    "net.ipv4.ip_local_reserved_ports = $cur" > "$UDP_RESERVA" 2>/dev/null
  return 0
}

conf_udp() {   # configuracion y servicio de UDP Custom con el puerto actual
  local dir=/etc/udp-custom rc
  cat > "$dir/config.json" <<EOF
{
  "listen": ":$PORT_UDP",
  "stream_buffer": 33554432,
  "receive_buffer": 83886080,
  "auth": { "mode": "passwords" }
}
EOF
  udp_reserve                                      # antes de (re)iniciarlo
  # udp-custom crea reglas DNAT para casi todos los puertos UDP y no las borra al detenerse:
  # se limpian antes de cada inicio y al detenerlo, asi no capturan puertos de otros servicios.
  mkunit udp-custom "UDP Custom" "$dir/udp-custom server -exclude $(udp_excl)" \
    "WorkingDirectory=$dir
ExecStartPre=-/usr/local/bin/vps-fw udpclean $PORT_UDP
ExecStopPost=-/usr/local/bin/vps-fw udpclean $PORT_UDP"
  fw_sync
  verify udp "UDP Custom"; rc=$?
  veil_fallback_sync                               # el disfraz VEIL (si esta activado) le pasa lo que no es veil
  return $rc
}

show_ports_plan() {
  section "PUERTOS A USAR"
  cols "1:$(pcell DROPBEAR "$PORT_DROPBEAR")"  "21:$(pcell SSL "$PORT_SSL")"
  cols "1:$(pcell WEBSOCKET "$PORT_WS")"       "21:$(pcell SQUID "$PORT_SQUID")"
  cols "1:$(pcell V2RAY "$PORT_V2RAY")"        "21:$(pcell BADVPN "$PORT_BADVPN")"
  cols "1:$(pcell UDPCUSTOM "$PORT_UDP")"      "21:$(pcell "SOCKS PY" "$PORT_SOCKS")"
  cols "1:$(pcell WS-EPRO "$PORT_WSEPRO")"     "21:$(pcell "OVPN UDP" "$PORT_OVPNUDP")"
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
  local step k n=0 total a notun=0 have_txt='' todo_txt=''
  local -a all=("dropbear:inst_dropbear:Dropbear" "ssl:inst_ssl:SSL (stunnel)" "badvpn:inst_badvpn:BadVPN UDPGW"
                "ws:inst_ws:WebSocket" "socks:inst_socks:SOCKS Python" "wsepro:inst_wsepro:WS-ePro" "squid:inst_squid:Squid"
                "v2ray:inst_v2ray:V2Ray" "udp:inst_udp:UDP Custom" "ovpnudp:inst_ovpnudp:OpenVPN UDP") steps=() have=() okl=() bad=()
  [[ -n ${SLOWDNS_NS:-} ]] && all+=("slowdns:inst_slowdns:SlowDNS")
  for step in "${all[@]}"; do
    k=${step%%:*}; step=${step#*:}                # clave:funcion:Nombre -> funcion:Nombre
    if proto_installed "$k"; then have+=("${step#*:}")
    elif [[ $k == ovpnudp && ! -c /dev/net/tun ]]; then notun=1   # sin TUN no puede funcionar: no se intenta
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
  cols "1:$(pcell SSH "$SSH_PORT")"     "21:$(pcell DROPBEAR "$PORT_DROPBEAR")"
  cols "1:$(pcell SSL "$PORT_SSL")"     "21:$(pcell WEBSOCKET "$PORT_WS")"
  cols "1:$(pcell SQUID "$PORT_SQUID")" "21:$(pcell UDPCUSTOM "$PORT_UDP")"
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
  while IFS='|' read -r u p e l; do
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
  menu_end1 VOLVER "$BTN_REDW"
  rd0 "NOMBRE DE LA CUENTA: " n || return 3
  [[ -n $n ]] || return 3
  valid_name "$n" || { err "Nombre invalido (3-31 caracteres: a-z 0-9 _ -)"; return 1; }
  if grep -q "^${n}|" "$V2DB"; then err "La cuenta ya existe"; return 1; fi
  rd_def0 "DIAS DE VALIDEZ [30]:" d 30 || return 3
  [[ $d =~ ^[0-9]+$ ]] || { err "Dias invalidos"; return 1; }
  id=$(cat /proc/sys/kernel/random/uuid)
  exp=$(date -d "+$d days" +%F)
  v2_edit --arg id "$id" --arg em "$n" \
    '.inbounds[0].settings.clients += [{"id":$id,"alterId":0,"email":$em}]' || return 1
  db_add "$V2DB" "$n|$id|$exp" || { err "No se pudo guardar la cuenta en v2ray.db"; return 1; }
  systemctl restart v2ray
  cls
  title "CUENTA V2RAY CREADA CON EXITO!" "$GRN"
  field "CUENTA:" "$n"
  field "EXPIRA EN:" "${exp:8:2}/${exp:5:2}/${exp:0:4}"
  field "PUERTO:" "$PORT_V2RAY"
  field "RED:" "ws"
  field "PATH:" "$V2PATH"
  line_eq
  printf ' %sUUID%s\n %s\n\n' "$BLU" "$RST" "$id"
  printf ' %sENLACE%s\n %s\n' "$BLU" "$RST" "$(v2_link "$n" "$id")"
}

v2_list() {
  local n id e c=0 d col now
  printf -v now '%(%s)T' -1
  while IFS='|' read -r n id e; do
    [[ -n $n ]] || continue
    days_left "$e" "$now"; d=$DL
    if (( d < 0 )); then col=$RED; else col=$GRN; fi
    printf ' %s%s%s   %sEXPIRA%s %s%s%s\n' "$WHT" "$n" "$RST" "$BLU" "$RST" "$col" "${e:8:2}/${e:5:2}/${e:0:4}" "$RST"
    printf ' %s\n\n' "$(v2_link "$n" "$id")"
    c=$(( c + 1 ))
  done < "$V2DB"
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
    menu_end VOLVER "$BTN_REDW"
    ask o u || return
    case $o in
      1) sub_header "NUEVA CUENTA V2RAY";        v2_create; [[ $? == 3 ]] && continue ;;
      2) sub_header "REMOVER CUENTA V2RAY";      v2_delete; [[ $? == 3 ]] && continue ;;
      3) sub_header "RENOVAR CUENTA V2RAY";      v2_renew;  [[ $? == 3 ]] && continue ;;
      4) sub_header "DETALLES DE CUENTAS V2RAY"; v2_list ;;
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
    openvpn)   [[ -n $(ovpn_conf_file) ]] ;;
    ovpnudp)   [[ -f $OVPN_DIR/server-udp.conf ]] ;;
    wireguard) [[ -f $WG_CONF ]] ;;
    *)         systemctl cat "${SVC[$1]}" >/dev/null 2>&1 ;;
  esac
}

save_ports() {
  local k
  {
    for k in "${PORT_KEYS[@]}"; do echo "${PVAR[$k]}=$(pget "$k")"; done
    echo "V2PATH=$V2PATH"
  } > "$BASE/ports.conf"
}

load_ports() {   # lee /etc/vpspanel/ports.conf validando cada linea
  local l k v
  if [[ -f $BASE/ports.conf ]]; then
    while IFS= read -r l; do
      k=${l%%=*}; v=${l#*=}
      case $k in
        PORT_DROPBEAR|PORT_SSL|PORT_BADVPN|PORT_WS|PORT_SQUID|PORT_V2RAY|PORT_UDP|PORT_SLOWDNS|\
        PORT_SOCKS|PORT_WSEPRO|PORT_OVPN|PORT_OVPNUDP|PORT_WG|PORT_PSIPHON)
          if [[ $v =~ ^[0-9]{1,5}$ ]] && (( 10#$v >= 1 && 10#$v <= 65535 )); then
            printf -v "$k" '%s' "$(( 10#$v ))"
          fi ;;
        V2PATH) [[ $v =~ ^/[A-Za-z0-9._~/-]{1,40}$ ]] && V2PATH=$v ;;
      esac
    done < "$BASE/ports.conf"
  fi
  # OpenVPN y WireGuard: manda el puerto que tiene su configuracion real
  [[ -n $(ovpn_conf_file) ]] && PORT_OVPN=$(ovpn_port)
  [[ -f $OVPN_DIR/server-udp.conf ]] && PORT_OVPNUDP=$(ovpnudp_port)
  [[ -f $WG_CONF ]] && PORT_WG=$(wg_port)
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
  for o in "${PORT_KEYS[@]}"; do
    [[ $o == "$k" ]] && continue
    if { is_udp_key "$o" && is_udp_key "$k"; } || { ! is_udp_key "$o" && ! is_udp_key "$k"; }; then
      for x in $(key_ports "$o"); do
        for q in $p $( [[ $k == psiphon ]] && echo $(( p + 1 )) ); do
          if (( x == q )); then MSG="Ya lo usa ${o^^} en este panel."; return 1; fi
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
  jq -e '.log.access != null and .policy != null' "$V2CFG" >/dev/null 2>&1 && return 1
  t=$(mktemp --suffix=.json) || return 1
  if jq '.log.access //= "none" | .policy //= {"levels":{"0":{"connIdle":900,"uplinkOnly":5,"downlinkOnly":10}}}' \
       "$V2CFG" > "$t" 2>/dev/null && [[ -s $t ]] && V2CFG=$t v2_test >/dev/null 2>&1; then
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
  svc_restart v2ray
  fw_sync
  verify v2ray V2Ray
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
  local k=$1 v cur; cur=$(pget "$k")
  rd0 "Nuevo puerto para ${k^^} [$cur]: " v || return 3
  [[ -z $v ]] && { info "Sin cambios"; return 0; }
  port_check "$k" "$v" || { err "$MSG"; return 1; }
  [[ $PCHK == "$cur" ]] && { info "Sin cambios"; return 0; }
  port_set "$k" "$PCHK"
  ok "Puerto de ${k^^}: $PCHK"
  if proto_installed "$k"; then info "Aplicando (se reinician los servicios afectados)..."; apply_chain "$k"; fi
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
        [[ $PCHK != "$cur" ]] && { was[$k]=$cur; port_set "$k" "$PCHK"; cur=$PCHK; ch+=("$k"); }
        break
      fi
      warn "$MSG"
    done
  done
  ok "Puertos guardados"
  for k in "${ch[@]}"; do apply_chain "$k"; done
  return 0
}

ports_reset() {
  local k c
  menu_end1
  rd "Restaurar los puertos por defecto? (s/N): " c
  [[ $c == [sS] ]] || return 3
  for k in "${PORT_KEYS[@]}"; do printf -v "${PVAR[$k]}" '%s' "${PDEF[$k]}"; done
  V2PATH=/v2ray
  save_ports
  ok "Puertos restaurados"
  for k in dropbear ws socks wsepro squid ssl v2ray badvpn openvpn ovpnudp wireguard slowdns udp psiphon; do apply_proto "$k"; done
  fw_sync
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
    [[ $k == v2ray ]]    && sub+="   PATH: $V2PATH"
    [[ $k == slowdns ]]  && sub+="   NS: $(cat "$BASE/slowdns/ns" 2>/dev/null || echo -)"
    [[ $k == psiphon ]]  && sub+=" (OSSH)  $(( PORT_PSIPHON + 1 )) (MEEK)"
    [[ $k == openvpn ]]  && sub+="/$(ovpn_proto)"
    [[ $k == ovpnudp ]]  && sub+="/udp"
    [[ $k == ovpnudp ]] && veil_installed && sub+="   VEIL: $(veil_win)/udp"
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
    [[ $k == slowdns ]] && pm_add "CAMBIAR NAMESERVER" ns
    if (( inst )); then
      case $k in
        openvpn|ovpnudp) pm_add "VER ARCHIVO .OVPN" ovpnfile ;;
        wireguard) pm_add "AGREGAR CLIENTE" wgadd; pm_add "ELIMINAR CLIENTE" wgdel; pm_add "VER CLIENTES / QR" wglist ;;
        psiphon)   pm_add "VER SERVER ENTRY" psientry ;;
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
      ns)        slowdns_ns ;;
      ovpnfile)  if [[ $k == ovpnudp ]]; then ovpnudp_show; else ovpn_show; fi ;;
      veilon)    inst_veil ;;
      veilfile)  veil_show ;;
      veildel)   veil_uninstall; [[ $? == 3 ]] && continue ;;
      wgadd)     wg_add ;;
      wgdel)     wg_del ;;
      wglist)    wg_list ;;
      psientry)  psi_show ;;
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
scell() {   # numero texto [clave de protocolo]  ->  " [1]> TEXTO         [ON]"
  local st=''
  [[ -n ${3:-} ]] && st=$(onoff is_on "$3")
  printf ' %s%4s%s%s>%s %s%-14s%s%s' "$GRN" "[$1]" "$RST" "$RED" "$RST" "$WHT" "$2" "$RST" "$st"
}

qcell() {   # numero texto [marca]  ->  " [11]> TEXTO  o"  (la marca va en la columna del estado)
  local pad
  printf ' %s%4s%s%s>%s %s%s%s' "$GRN" "[$1]" "$RST" "$RED" "$RST" "$WHT" "$2" "$RST"
  if [[ -n ${3:-} ]]; then
    pad=$(( 14 - ${#2} )); (( pad < 1 )) && pad=1
    printf '%*s%s' "$pad" '' "$3"
  fi
}

swap_on() { swapon --show --noheadings 2>/dev/null | grep -q .; }

mark() {   # comando [args]  ->  marca verde (activo) o roja (inactivo)
  if "$@"; then printf '%s%s%s' "$GRN" "$MK_ON" "$RST"; else printf '%s%s%s' "$RED" "$MK_OFF" "$RST"; fi
}

menu_system() {   # PREPARACION DEL SISTEMA: puertos activos, protocolos y configuraciones rapidas
  local o i h n
  while :; do
    svc_snapshot
    cls
    title "INFORMACION DEL SISTEMA Y PUERTOS ACTIVOS" "$YEL"
    ports_block
    section "MENU DE PROTOCOLOS"
    n=$MENU_N; h=$(( (n + 1) / 2 ))                  # izquierda 1..h, derecha h+1..n
    for (( i = 0; i < h; i++ )); do
      if (( i + h < n )); then
        cols "0:$(scell $(( i + 1 )) "${PROTO_NAMES[i]}" "${PROTO_KEYS[i]}")" \
             "26:$(scell $(( i + h + 1 )) "${PROTO_NAMES[i + h]}" "${PROTO_KEYS[i + h]}")"
      else                                           # ultima fila: el hueco de la derecha es de OPENVPN UDP
        cols "0:$(scell $(( i + 1 )) "${PROTO_NAMES[i]}" "${PROTO_KEYS[i]}")" \
             "26:$(scell 30 "OPENVPN UDP" ovpnudp)"
      fi
    done
    section "CONFIGURACIONES RAPIDAS"
    cols "0:$(qcell 14 'CAMBIAR PUERTOS')"      "26:$(qcell 19 'LIMPIAR CACHE/LOGS')"
    cols "0:$(qcell 15 'RESTAURAR PUERTOS')"    "26:$(qcell 20 'CONFIGURAR IP DNS')"
    cols "0:$(qcell 16 'BANNER SSH')"           "26:$(qcell 21 'GEN DOMI/CERT-SSL' "$(mark test -s "$DOMAIN_F")")"
    cols "0:$(qcell 17 'OPTIMIZAR RED' "$(mark netopt_on)")" "26:$(qcell 22 'CLAVE Y ACCESO ROOT')"
    cols "0:$(qcell 18 'MEMORIA SWAP' "$(mark swap_on)")" "26:$(qcell 23 'REINICIAR SERVICIOS')"
    line_eq
    item 24 "NOMBRE DEL VPS"  "$DBL"
    item 25 "VISTA DEL PANEL" "$BLU"
    line_eq
    printf ' %s%4s%s %s>%s    %s VOLVER %s        %s%4s%s %s>%s %sAUTO-INICIAR%s %s\n' \
      "$GRN" "[0]" "$RST" "$RED" "$RST" "$BTN_RED" "$RST" \
      "$GRN" "[26]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$(onoff autostart_on)"
    printf ' %26s%s%4s%s %s>%s %sAUTO-ELIMINAR%s %s\n' '' \
      "$GRN" "[27]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$(onoff autodel_on)"
    printf ' %26s%s%4s%s %s>%s %sAUTO-REPARAR%s %s\n' '' \
      "$GRN" "[28]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$(onoff watchdog_on)"
    printf ' %26s%s%4s%s %s>%s %sPAGINA WEB%s %s\n' '' \
      "$GRN" "[29]" "$RST" "$RED" "$RST" "$WHT" "$RST" "$(onoff web_on)"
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
      29) menu_web; continue ;;
      30) proto_menu ovpnudp "OPENVPN UDP"; continue ;;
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
fmt_mb() {   # MB -> 1.9Gi / 186Mi (redondeado como "free -h")
  local m=$1 t
  if (( m >= 1024 )); then t=$(( (m * 10 + 512) / 1024 )); printf '%d.%dGi' $(( t / 10 )) $(( t % 10 ))
  else printf '%dMi' "$m"; fi
}

sys_stats() {   # llena las variables de CPU y RAM que muestra header()
  local l1 a b c d mt=0 mu=0 mf=0 p
  read -r l1 _ < /proc/loadavg
  [[ -n ${CPU_N:-} ]] || CPU_N=$(nproc 2>/dev/null || echo 1)
  l1=${l1/./}; [[ $l1 =~ ^[0-9]+$ ]] || l1=0                  # carga en centesimas
  CPU_P=$(( 10#$l1 / CPU_N )); (( CPU_P > 100 )) && CPU_P=100
  while read -r a b c d _; do [[ $a == Mem: ]] && { mt=$b; mu=$c; mf=$d; }; done < <(free -m)
  RAM_T=$(fmt_mb "$mt"); RAM_U=$(fmt_mb "$mu"); RAM_F=$(fmt_mb "$mf")
  p=$(( mt > 0 ? (mu * 20000 / mt + 1) / 2 : 0 ))            # porcentaje con 2 decimales
  printf -v RAM_P '%d.%02d' $(( p / 100 )) $(( p % 100 ))
}

# Servicios del bloque de puertos (en este orden) y como se llaman ahi
SHOW_KEYS=(badvpn dropbear ssh ssl v2ray ws socks wsepro udp squid slowdns openvpn ovpnudp wireguard psiphon)
declare -A SHOW_LABEL=([badvpn]=BADVPN [dropbear]=DROPBEAR [ssh]=SSH [ssl]=SSL [v2ray]=V2RAY [ws]=WEBSOCKET
                       [socks]="SOCKS PY" [wsepro]=WS-EPRO [udp]=UDPCUSTOM [squid]=SQUID [slowdns]=SLOWDNS
                       [openvpn]=OPENVPN [ovpnudp]="OPENVPN UDP" [wireguard]=WIREGUARD [psiphon]=PSIPHON)

svc_port() {   # clave -> puerto que se muestra (openvpn, ovpnudp y wireguard lo leen de su configuracion)
  case $1 in
    ssh)       echo "$SSH_PORT" ;;
    openvpn)   ovpn_port ;;
    ovpnudp)   ovpnudp_port ;;
    wireguard) wg_port ;;
    *)         pget "$1" ;;
  esac
}

ports_block() {   # puertos de los servicios activos: ETIQUETA: puerto, en dos columnas
  local k p n=0 left=''
  for k in "${SHOW_KEYS[@]}"; do
    is_on "$k" || continue
    p=$(svc_port "$k"); p=${p:--}
    if (( n % 2 == 0 )); then
      left=$(pcell "${SHOW_LABEL[$k]}" "$p")
    else
      cols "1:$left" "21:$(pcell "${SHOW_LABEL[$k]}" "$p")"
    fi
    n=$(( n + 1 ))
  done
  (( n % 2 )) && cols "1:$left"
  (( n > 0 ))   # devuelve 0 solo si hay algo que mostrar
}

header() {
  local name hoy hora
  printf -v hoy '%(%D)T' -1; printf -v hora '%(%T)T' -1
  name=$(vps_name)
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
  panel_unlock
  web_refresh                     # si el panel trae una pagina web nueva, la actualiza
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


# ======================================================================================
#  PAGINA WEB DE CUENTAS  (PREPARACION DEL SISTEMA > [29] PAGINA WEB)
#
#  Una pagina web donde tus clientes crean su usuario y contrasena, los cambian y ven cuando
#  vence su cuenta. Es UNA sola pagina para todas tus VPS:
#    - En la VPS donde va la pagina:   [1] INSTALAR LA PAGINA   y   [3] CODIGO PARA OTRA VPS
#    - En cada VPS nueva:              [2] CONECTAR ESTA VPS A UNA PAGINA   (pega el codigo)
#  El visitante elige el servidor y la cuenta se crea en esa VPS, con los mismos archivos y el
#  mismo candado que usa este panel. La pagina corre como el usuario "vpsweb" (sin permisos) y solo
#  puede llamar por sudo al ayudante /usr/local/bin/vps-webctl, sin argumentos. Las VPS conectadas
#  son las que llaman a la pagina (no abren ningun puerto) y comprueban su certificado con la huella
#  que lleva el codigo antes de enviar nada. El codigo sirve una sola vez y vence solo.
#  Todo vive fuera de /etc/vpspanel: actualizar, reinstalar o restaurar el panel no lo toca. Al abrir
#  el panel, si trae una version nueva de la pagina, la actualiza sola (el servicio se reinicia).
# ======================================================================================
WEB_V=bb28a221e952               # version de los archivos de la pagina que trae este panel
WEB_USER=vpsweb
WEB_OPT=/opt/vpsweb
WEB_ETC=/etc/vpsweb
WEB_VAR=/var/lib/vpsweb
WEB_HELPER=/usr/local/bin/vps-webctl
WEB_FWTOOL=/usr/local/bin/vpsweb-fw
WEB_SUDOERS=/etc/sudoers.d/vpsweb
WEB_UNIT=/etc/systemd/system/vpsweb.service
WEB_NODE_UNIT=/etc/systemd/system/vpsweb-node.service
WEB_PORT_DEF=8443
WEB_PY=''

# ---- Estado ----------------------------------------------------------------------------
web_role() {   # central (la pagina esta en esta VPS) | node (esta VPS se conecta a una pagina) | nada
  local r=''
  { IFS= read -r r < "$WEB_ETC/role"; } 2>/dev/null
  case $r in central|node) printf '%s' "$r"; return 0 ;; esac
  # instalada antes con vpsweb-install.sh: es la pagina central
  if [[ -f $WEB_ETC/vpsweb.conf && -f $WEB_UNIT ]]; then printf 'central'; fi
  return 0
}

web_on() {   # 0 si la pagina (o la conexion con ella) esta funcionando
  case $(web_role) in
    central) systemctl is-active --quiet vpsweb ;;
    node)    systemctl is-active --quiet vpsweb-node ;;
    *)       return 1 ;;
  esac
}

web_py() {   # deja en WEB_PY la ruta de python3
  [[ -n $WEB_PY && -x $WEB_PY ]] && return 0
  WEB_PY=$(command -v python3) || { WEB_PY=''; return 1; }
  return 0
}

web_admin() { web_py && "$WEB_PY" -I "$WEB_OPT/server.py" admin "$@"; }   # ordenes de la pagina (como root; ella baja sus permisos)
web_node()  { web_py && "$WEB_PY" -I "$WEB_OPT/node.py" "$@"; }           # ordenes de la conexion con la pagina

web_conf_get() {   # CLAVE -> valor en /etc/vpsweb/vpsweb.conf
  local v
  v=$(sed -n "s/^$1=//p" "$WEB_ETC/vpsweb.conf" 2>/dev/null | head -n 1 | tr -d '\r')
  case $v in \"*\") v=${v#\"}; v=${v%\"} ;; \'*\') v=${v#\'}; v=${v%\'} ;; esac
  printf '%s' "$v"
}

web_conf_set() {   # CLAVE VALOR  (el valor puede llevar cualquier caracter menos saltos de linea)
  local k=$1 v=${2//[$'\r\n']/} f=$WEB_ETC/vpsweb.conf tmp l found=0
  tmp=$(mktemp "$f.tmp.XXXXXX") || return 1
  while IFS= read -r l || [[ -n $l ]]; do
    if [[ $l == "$k="* ]]; then
      (( found )) || printf '%s=%s\n' "$k" "$v"
      found=1
    else
      printf '%s\n' "$l"
    fi
  done < "$f" > "$tmp"
  (( found )) || printf '%s=%s\n' "$k" "$v" >> "$tmp"
  chmod 640 "$tmp" && chown "root:$WEB_USER" "$tmp" && mv -f "$tmp" "$f" || { rm -f "$tmp"; return 1; }
}

web_conf_ensure() {   # CLAVE VALOR  ->  agrega la clave si falta (no cambia la que ya esta)
  grep -q "^$1=" "$WEB_ETC/vpsweb.conf" 2>/dev/null && return 0
  web_conf_set "$1" "$2"
}

web_ago() {   # segundos desde 1970 -> "hace 5 min"
  local t=${1:-0} now d
  if ! [[ $t =~ ^[0-9]+$ ]] || (( t <= 0 )); then printf 'nunca'; return 0; fi
  printf -v now '%(%s)T' -1
  d=$(( now - t )); (( d < 0 )) && d=0
  if   (( d < 60 ));    then printf 'hace %d s' "$d"
  elif (( d < 3600 ));  then printf 'hace %d min' $(( d / 60 ))
  elif (( d < 86400 )); then printf 'hace %d h' $(( d / 3600 ))
  else                       printf 'hace %d d' $(( d / 86400 ))
  fi
}

# ---- Escritura de archivos -----------------------------------------------------------------
web_put() {   # RUTA MODO DUENO:GRUPO  (el contenido llega por la entrada estandar; escritura atomica)
  local dst=$1 mode=$2 own=$3 tmp
  mkdir -p "$(dirname "$dst")" || { err "No pude crear $(dirname "$dst")"; return 1; }
  tmp=$(mktemp "$dst.tmp.XXXXXX") || { err "No pude escribir en $(dirname "$dst")"; return 1; }
  cat > "$tmp" || { rm -f "$tmp"; err "Error al escribir $dst"; return 1; }
  chmod "$mode" "$tmp" && chown "$own" "$tmp" || { rm -f "$tmp"; err "No pude dar permisos a $dst"; return 1; }
  mv -f "$tmp" "$dst" || { rm -f "$tmp"; err "No pude dejar $dst en su lugar"; return 1; }
}

web_b64put() {   # igual que web_put, pero el contenido llega en base64
  local tmp rc
  tmp=$(mktemp) || { err "No pude crear un archivo temporal"; return 1; }
  if ! base64 -d > "$tmp" 2>/dev/null || [[ ! -s $tmp ]]; then
    rm -f "$tmp"; err "Archivo interno danado ($1): descarga el panel otra vez."; return 1
  fi
  web_put "$@" < "$tmp"; rc=$?
  rm -f "$tmp"
  return $rc
}

web_emit_node_py() {   # escribe en la salida el programa de la conexion (se usa para revisar el codigo y para instalarlo)
  cat <<'__VPSWEB_FILE_NODE_PY__'
#!/usr/bin/python3
# -*- coding: utf-8 -*-
# VPS WEB 1.1 - agente de una VPS conectada a la pagina (solo biblioteca estandar de Python 3.8 o mas nueva)
#
# Esta VPS NO abre ningun puerto para esto: es ella la que llama a la pagina (/node/poll, una espera larga),
# recibe una operacion de cuentas (crear, entrar, cambiar clave o usuario), la ejecuta con el ayudante
# /usr/local/bin/vps-webctl (por sudo, igual que la pagina local) y devuelve el resultado (/node/result).
# La conexion va por TLS y comprueba la huella del certificado de la pagina (la trae el codigo de conexion):
# nunca manda el token a un servidor que no sea el de la pagina.
#
#   node.py connect CODIGO [--name NOMBRE]   canjea el codigo de conexion (un solo uso) y guarda la conexion
#   node.py run                              servicio: espera trabajo de la pagina y lo ejecuta
#   node.py status                           CLAVE=valor con el estado de la conexion
#   node.py forget                           olvida la conexion (esta VPS deja de recibir trabajo)
import base64
import hashlib
import hmac
import http.client
import json
import os
import pwd
import re
import shlex
import socket
import ssl
import subprocess
import sys
import threading
import time

VERSION = "1.1"
SVC_USER = "vpsweb"
STATE_DIR = os.environ.get("VPSWEB_STATE", "/var/lib/vpsweb")
HELPER_CMD = shlex.split(os.environ.get("VPSWEB_HELPER", "sudo -n /usr/local/bin/vps-webctl"))
CFG_FILE = os.path.join(STATE_DIR, "node.json")
STATUS_FILE = os.path.join(STATE_DIR, "node.status")
POLL_SECS = 25

# Operaciones permitidas y los campos que se aceptan de cada una (s = texto, i = entero).
SCHEMA = {
    "create": {"user": "s", "pass": "s", "days": "i", "limit": "i"},
    "login": {"user": "s", "pass": "s"},
    "info": {"user": "s"},
    "passwd": {"user": "s", "pass": "s"},
    "rename": {"user": "s", "new": "s"},
}


class PinError(Exception):
    pass


class CodeError(Exception):
    pass


def log(msg):
    try:
        sys.stderr.write(re.sub(r"[^\x20-\x7e]", "?", str(msg)) + "\n")
        sys.stderr.flush()
    except Exception:
        pass


def b64d(s):
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def drop_privileges():
    if os.geteuid() != 0:
        return
    try:
        info = pwd.getpwnam(SVC_USER)
    except KeyError:
        return
    os.setgroups([])
    os.setgid(info.pw_gid)
    os.setuid(info.pw_uid)
    os.umask(0o077)


# ------------------------------------------------------------------ codigo de conexion y archivos
def parse_code(code):
    """VW1.<base64(direccion|puerto|huella|secreto)>.<4 hex de control>  ->  (direccion, puerto, huella, secreto)."""
    code = re.sub(r"\s+", "", code or "")
    m = re.fullmatch(r"VW1\.([A-Za-z0-9_-]{20,400})\.([0-9a-f]{4})", code)
    if not m:
        raise CodeError("formato")
    try:
        payload = b64d(m.group(1)).decode("ascii")
    except (ValueError, UnicodeDecodeError):
        raise CodeError("formato")
    if hashlib.sha256(payload.encode("ascii")).hexdigest()[:4] != m.group(2):
        raise CodeError("copia")           # faltan o sobran caracteres: se copio mal
    parts = payload.split("|")
    if len(parts) != 4:
        raise CodeError("formato")
    addr, port, fp, secret = parts
    if not (re.fullmatch(r"[A-Za-z0-9.:_-]{1,253}", addr) and port.isdigit() and 1 <= int(port) <= 65535
            and re.fullmatch(r"[0-9a-f]{32}", fp) and re.fullmatch(r"[A-Za-z0-9_-]{16,64}", secret)):
        raise CodeError("formato")
    return addr, int(port), fp, secret


def write_json(path, obj):
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    tmp = "%s.tmp%d" % (path, os.getpid())
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(obj, f, separators=(",", ":"))
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def read_json(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            obj = json.load(f)
        return obj if isinstance(obj, dict) else None
    except (OSError, ValueError):
        return None


def load_cfg():
    c = read_json(CFG_FILE)
    if not c:
        return None
    ok = (isinstance(c.get("a"), str) and isinstance(c.get("p"), int) and not isinstance(c.get("p"), bool)
          and isinstance(c.get("f"), str) and isinstance(c.get("id"), str) and isinstance(c.get("t"), str))
    return c if ok else None


# ------------------------------------------------------------------ conexion con la pagina
def open_conn(cfg, timeout):
    """Conexion TLS hacia la pagina. No usa autoridades de certificados: exige que la huella sea la del codigo."""
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    conn = http.client.HTTPSConnection(cfg["a"], cfg["p"], timeout=timeout, context=ctx)
    try:
        conn.connect()
        der = conn.sock.getpeercert(binary_form=True)
        if not der or not hmac.compare_digest(hashlib.sha256(der).hexdigest()[:32], cfg["f"]):
            raise PinError("la huella del certificado no coincide")
    except BaseException:
        conn.close()
        raise
    return conn


def call(cfg, path, body, timeout, token=None, on_connect=None):
    conn = open_conn(cfg, timeout)
    try:
        if on_connect is not None:
            on_connect()
        data = json.dumps(body, separators=(",", ":")).encode("utf-8")
        headers = {"Content-Type": "application/json", "Content-Length": str(len(data)), "Connection": "close"}
        if token:
            headers["Authorization"] = "Bearer " + token
        conn.request("POST", path, body=data, headers=headers)
        r = conn.getresponse()
        raw = r.read(65536)
        try:
            obj = json.loads(raw.decode("utf-8"))
        except ValueError:
            obj = {}
        return r.status, (obj if isinstance(obj, dict) else {}), r.getheader("Retry-After")
    finally:
        conn.close()


# ------------------------------------------------------------------ conectar
def opt(args, name, default=None):
    for i, a in enumerate(args):
        if a == name and i + 1 < len(args):
            return args[i + 1]
        if a.startswith(name + "="):
            return a[len(name) + 1:]
    return default


def code_arg(args):
    """El codigo va como argumento, o por la entrada estandar si el argumento es "-" (asi no se ve en la lista de procesos)."""
    code = [a for a in args if not a.startswith("--")]
    name = opt(args, "--name", "")
    if name:
        code = [a for a in code if a != name]
    if code and code[0] == "-":
        return sys.stdin.readline(1024).strip()
    return code[0] if code else ""


def cmd_connect(args):
    """Salida: CLAVE=valor. OK=1 si quedo conectada; si no, ERR=<motivo>."""
    drop_privileges()
    name = opt(args, "--name", "")
    try:
        addr, port, fp, secret = parse_code(code_arg(args))
    except CodeError as e:
        print("ERR=%s" % e)
        return 2
    cfg = {"a": addr, "p": port, "f": fp}
    try:
        status, obj, _ = call(cfg, "/node/register", {"code": secret, "name": name, "ver": VERSION}, 20)
    except PinError:
        print("ERR=huella")
        return 3
    except (OSError, ssl.SSLError, http.client.HTTPException) as e:
        print("ERR=red")
        print("MSG=%s" % re.sub(r"[^\x20-\x7e]", "?", str(e))[:160])
        return 4
    if status == 200 and obj.get("ok") is True and isinstance(obj.get("id"), str) and isinstance(obj.get("token"), str):
        cfg.update({"id": obj["id"], "t": obj["token"], "n": str(obj.get("name") or "")[:24]})
        try:
            write_json(CFG_FILE, cfg)
            write_json(STATUS_FILE, {"ts": int(time.time()), "state": "ok", "err": ""})
        except OSError as e:
            print("ERR=disco")
            print("MSG=%s" % e)
            return 6
        print("OK=1")
        print("ID=%s" % obj["id"])
        print("NAME=%s" % cfg["n"])
        return 0
    err = obj.get("error")
    if err == "node_code":
        print("ERR=codigo_vencido")
    elif err == "rate":
        print("ERR=limite")
    elif status == 404:
        print("ERR=sin_pagina")
    else:
        print("ERR=rechazado")
        print("MSG=%s %s" % (status, err))
    return 5


def cmd_show(args):
    """Revisa un codigo SIN conectar. Salida: ADDR= y PORT=, o ERR=<motivo> (formato, copia)."""
    try:
        addr, port, _fp, _secret = parse_code(code_arg(args))
    except CodeError as e:
        print("ERR=%s" % e)
        return 2
    print("ADDR=%s" % addr)
    print("PORT=%d" % port)
    return 0


def cmd_forget(args):
    drop_privileges()
    for p in (CFG_FILE, STATUS_FILE):
        try:
            os.unlink(p)
        except OSError:
            pass
    print("OK=1")
    return 0


def cmd_status(args):
    drop_privileges()
    cfg = load_cfg()
    if not cfg:
        print("CONFIGURED=0")
        return 0
    print("CONFIGURED=1")
    print("ADDR=%s" % re.sub(r"[^A-Za-z0-9.:_-]", "", cfg["a"]))
    print("PORT=%d" % cfg["p"])
    print("ID=%s" % re.sub(r"[^a-z0-9]", "", cfg["id"]))
    print("NAME=%s" % re.sub(r"[^\w .+()\-]", "", str(cfg.get("n", ""))))
    st = read_json(STATUS_FILE) or {}
    ts = st.get("ts") if isinstance(st.get("ts"), (int, float)) and not isinstance(st.get("ts"), bool) else 0
    print("STATE=%s" % (st.get("state") if st.get("state") in ("ok", "error", "revoked", "pin") else "unknown"))
    print("AGE=%d" % (int(time.time() - ts) if ts else -1))
    print("ERR=%s" % re.sub(r"[^\x20-\x7e]", "?", str(st.get("err") or ""))[:160])
    return 0


# ------------------------------------------------------------------ servicio
_last = {"state": None, "t": 0.0}


def set_status(state, err=""):
    """Deja el estado en un archivo para que el panel lo muestre (se reescribe si cambia o cada minuto)."""
    now = time.time()
    if _last["state"] == (state, err) and now - _last["t"] < 60:
        return
    _last["state"], _last["t"] = (state, err), now
    try:
        write_json(STATUS_FILE, {"ts": int(now), "state": state, "err": err})
    except OSError:
        pass


def clean_req(op, req):
    """Solo pasan los campos esperados de la operacion, con su tipo y tamano; todo lo demas se descarta."""
    schema = SCHEMA.get(op)
    if schema is None or not isinstance(req, dict) or req.get("op") != op:
        return None
    out = {"op": op}
    for k, kind in schema.items():
        if k not in req:
            continue
        v = req[k]
        if kind == "s":
            if not isinstance(v, str) or len(v) > 128 or "\x00" in v:
                return None
        else:
            if isinstance(v, bool) or not isinstance(v, int) or abs(v) > 10 ** 7:
                return None
        out[k] = v
    return out


def helper(req):
    try:
        p = subprocess.run(HELPER_CMD, input=json.dumps(req).encode("utf-8"), stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, timeout=45)
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "busy"}
    except OSError as e:
        log("ayudante: no se pudo ejecutar (%s)" % e)
        return {"ok": False, "error": "helper"}
    if p.stderr.strip():
        log("ayudante: " + p.stderr.decode("utf-8", "replace").strip()[:300].replace("\n", " | "))
    try:
        out = json.loads(p.stdout.decode("utf-8"))
        if isinstance(out, dict) and len(p.stdout) <= 8192:
            return out
    except ValueError:
        pass
    return {"ok": False, "error": "helper"}


def do_job(cfg, job, slot):
    try:
        jid, op = job.get("id"), job.get("op")
        if not (isinstance(jid, str) and re.fullmatch(r"[0-9a-f]{16}", jid)):
            return
        req = clean_req(op, job.get("req"))
        res = helper(req) if req is not None else {"ok": False, "error": "bad_request"}
        for attempt in range(3):
            try:
                call(cfg, "/node/result", {"id": jid, "res": res, "ver": VERSION}, 15, cfg["t"])
                return
            except (OSError, ssl.SSLError, http.client.HTTPException, PinError) as e:
                log("no se pudo entregar el resultado (%s)" % e)
                time.sleep(1)
    except Exception as e:                      # un trabajo con problemas nunca debe tumbar el servicio
        log("error en un trabajo: %r" % (e,))
    finally:
        slot.release()


def cmd_run(args):
    slots = threading.BoundedSemaphore(4)
    backoff = 1
    cfg = None
    while True:
        if cfg is None:
            cfg = load_cfg()
            if cfg is None:
                time.sleep(15)
                continue
            log("conectando con la pagina %s:%d como %s" % (cfg["a"], cfg["p"], cfg["id"]))
        slots.acquire()
        started = False
        try:
            status, obj, retry = call(cfg, "/node/poll", {"wait": POLL_SECS, "ver": VERSION}, POLL_SECS + 15, cfg["t"],
                                      on_connect=lambda: set_status("ok"))
            if status == 200 and obj.get("ok") is True:
                set_status("ok")
                backoff = 1
                job = obj.get("job")
                if isinstance(job, dict):
                    threading.Thread(target=do_job, args=(cfg, job, slots), daemon=True).start()
                    started = True
                continue
            if status == 401:
                set_status("revoked", "la pagina ya no reconoce esta VPS (la quitaron o cambiaron su configuracion)")
                log("la pagina rechazo el token: esta VPS fue quitada. Se vuelve a intentar en 5 minutos.")
                time.sleep(300)
                cfg = None
                continue
            wait = backoff
            if status == 429 and retry and str(retry).isdigit():
                wait = max(wait, min(int(retry), 600))
            set_status("error", "la pagina contesto %s" % status)
            time.sleep(wait)
            backoff = min(60, backoff * 2)
        except PinError:
            set_status("pin", "el certificado de la pagina cambio: hay que conectar de nuevo con un codigo nuevo")
            log("la huella del certificado no coincide con la del codigo; no se envia nada")
            time.sleep(60)
        except (OSError, ssl.SSLError, http.client.HTTPException, socket.timeout) as e:
            set_status("error", "sin conexion con la pagina")
            log("sin conexion con la pagina (%s)" % e)
            time.sleep(backoff)
            backoff = min(60, backoff * 2)
        finally:
            if not started:
                slots.release()


def main(argv):
    cmd = argv[0] if argv else ""
    if cmd == "connect":
        return cmd_connect(argv[1:])
    if cmd == "run":
        return cmd_run(argv[1:])
    if cmd == "status":
        return cmd_status(argv[1:])
    if cmd == "forget":
        return cmd_forget(argv[1:])
    if cmd == "show":
        return cmd_show(argv[1:])
    sys.stderr.write("uso: node.py connect CODIGO [--name NOMBRE] | show CODIGO | run | status | forget\n")
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(130)
__VPSWEB_FILE_NODE_PY__
}

web_deps() {   # python3 (3.8 o mas), sudo, openssl y base64: lo que falte se instala con apt
  local -a miss=()
  command -v python3 >/dev/null 2>&1 || miss+=(python3)
  { command -v sudo >/dev/null 2>&1 && command -v visudo >/dev/null 2>&1; } || miss+=(sudo)
  command -v openssl >/dev/null 2>&1 || miss+=(openssl)
  if (( ${#miss[@]} )); then
    apt_i "${miss[@]}" || { err "No pude instalar: ${miss[*]}"; return 1; }
  fi
  WEB_PY=''
  web_py || { err "No encuentro python3."; return 1; }
  "$WEB_PY" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' ||
    { err "Hace falta Python 3.8 o mas nuevo (aqui hay $("$WEB_PY" -V 2>&1))."; return 1; }
  command -v base64 >/dev/null 2>&1 || { err "Falta el programa base64 (paquete coreutils)."; return 1; }
  return 0
}

web_make_user() {
  local uid sh=/usr/sbin/nologin
  if id "$WEB_USER" >/dev/null 2>&1; then
    uid=$(id -u "$WEB_USER")
    if (( uid >= 1000 )); then
      err "El usuario $WEB_USER ya existe con UID $uid y el panel lo tomaria por una cuenta VPN. Borralo o renombralo y repite."
      return 1
    fi
    return 0
  fi
  [[ -x $sh ]] || sh=/bin/false
  getent group "$WEB_USER" >/dev/null 2>&1 || groupadd --system "$WEB_USER" 2>/dev/null || groupadd -r "$WEB_USER" ||
    { err "No pude crear el grupo $WEB_USER"; return 1; }
  useradd --system --gid "$WEB_USER" --no-create-home --home-dir "$WEB_VAR" --shell "$sh" "$WEB_USER" 2>/dev/null ||
    useradd -r -g "$WEB_USER" -M -d "$WEB_VAR" -s "$sh" "$WEB_USER" || { err "No pude crear el usuario $WEB_USER"; return 1; }
  return 0
}

web_make_dirs() {   # central | node
  install -d -m 755 -o root -g root "$WEB_OPT" || { err "No pude crear $WEB_OPT"; return 1; }
  install -d -m 750 -o root -g "$WEB_USER" "$WEB_ETC" || { err "No pude crear $WEB_ETC"; return 1; }
  install -d -m 700 -o "$WEB_USER" -g "$WEB_USER" "$WEB_VAR" || { err "No pude crear $WEB_VAR"; return 1; }
  if [[ $1 == central ]]; then
    install -d -m 755 -o root -g root "$WEB_OPT/static" "$WEB_OPT/static/fonts" || { err "No pude crear $WEB_OPT/static"; return 1; }
    install -d -m 750 -o root -g "$WEB_USER" "$WEB_ETC/tls" || { err "No pude crear $WEB_ETC/tls"; return 1; }
  fi
  return 0
}

web_write_conf() {   # PUERTO
  local fresh=0 nm
  if [[ ! -f $WEB_ETC/vpsweb.conf ]]; then
    fresh=1
    web_put "$WEB_ETC/vpsweb.conf" 640 "root:$WEB_USER" <<'__VPSWEB_FILE_CONF__' || return 1
# VPS WEB - configuración de la página de cuentas
# Después de cambiar algo, aplica los cambios con:  systemctl restart vpsweb

# Puerto donde atiende (HTTP y HTTPS en el MISMO puerto).
# Si tu dominio pasa por Cloudflare (nube naranja), usa un puerto que Cloudflare acepte para HTTPS:
# 443, 2053, 2083, 2087, 2096 u 8443.
PORT=8443

# Dirección donde escucha. 0.0.0.0 = IPv4. Usa :: para IPv4 e IPv6.
BIND=0.0.0.0

# Título de la página.
SITE_NAME=Cuenta VPN

# Los usuarios que se generan solos empiezan así (por ejemplo vpn48213).
USER_PREFIX=vpn

# Duración (días) y conexiones a la vez de las cuentas nuevas.
DEFAULT_DAYS=30
DEFAULT_LIMIT=1

# 1 = el formulario deja elegir usuario, contraseña, días y conexiones (modo prueba, sin restricciones).
# 0 = solo se pueden elegir usuario y contraseña; días y conexiones salen de los valores de arriba.
ALLOW_CHOOSE=1

# Máximo de días que se pueden pedir.
MAX_DAYS=3650

# Código de acceso para poder crear cuentas.
# Vacío = cualquiera que tenga el enlace puede crear cuentas.
REG_CODE=

# Cuentas que una misma IP puede crear por hora (0 = sin límite).
CREATE_PER_HOUR=60

# Horas que dura la sesión iniciada en la página.
SESSION_HOURS=168

# Nombre de ESTA VPS en la lista de servidores de la página (cuando hay más de una VPS conectada).
LOCAL_NAME=Servidor 1

# 1 = otras VPS se pueden conectar a esta página con un código (PREPARACIÓN DEL SISTEMA > PÁGINA WEB).
# 0 = la página solo maneja las cuentas de esta VPS.
NODES=1
__VPSWEB_FILE_CONF__
  fi
  nm=$(vps_name)
  if (( fresh )) && [[ -n $nm ]]; then web_conf_set LOCAL_NAME "$nm"; fi
  web_conf_ensure LOCAL_NAME "${nm:-Servidor 1}"
  web_conf_ensure NODES 1
  [[ $(web_conf_get PORT) == "$1" ]] || web_conf_set PORT "$1" || return 1
  chown "root:$WEB_USER" "$WEB_ETC/vpsweb.conf" && chmod 640 "$WEB_ETC/vpsweb.conf"
}

web_write_helper() {   # el ayudante que crea y cambia cuentas (root, por sudo)
  web_put "$WEB_HELPER" 755 root:root <<'__VPSWEB_FILE_HELPER_PY__' || return 1
#!/usr/bin/python3 -I
# -*- coding: utf-8 -*-
# vps-webctl - ayudante con permisos de root de la pagina web (VPS WEB 1.0)
#
# El servicio web (usuario "vpsweb") lo llama con sudo. Lee UNA peticion JSON por la entrada
# estandar y escribe UNA respuesta JSON por la salida estandar.
#
# Trabaja con los mismos archivos y el mismo candado que vps-panel.sh (users.db, users.exp y
# cleanup.lock): asi el panel, vps-cleanup, vps-limiter y la pagina nunca se pisan entre si.
# Solo toca cuentas "del estilo del panel": estan en users.db, tienen UID 1000-59999 y no tienen
# shell. Nunca toca root ni cuentas del sistema.
#
# Operaciones: create, login, info, passwd, rename
import datetime
import errno
import fcntl
import grp
import hmac
import json
import os
import pwd
import re
import signal
import subprocess
import sys
import tempfile
import time
import traceback

os.environ["PATH"] = "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
os.environ["LC_ALL"] = "C"
os.umask(0o077)

BASE = "/etc/vpspanel"
# Solo para pruebas: ejecutado directamente como root (nunca por sudo) acepta otra carpeta.
if os.geteuid() == 0 and not os.environ.get("SUDO_USER") and os.environ.get("VPSWEB_TEST_BASE"):
    BASE = os.environ["VPSWEB_TEST_BASE"]
USERDB = BASE + "/users.db"      # usuario|clave|vence(AAAA-MM-DD)|limite
PXDB = BASE + "/users.exp"       # usuario|segundos (vencimiento exacto de las cuentas de prueba)
LOCKF = BASE + "/cleanup.lock"   # el mismo candado que usa el panel para sus bases
SESSIONS = "/usr/local/bin/vps-sessions"

NAME_RE = re.compile(r"[a-z_][a-z0-9_-]{2,30}")                  # igual que valid_name del panel
PASS_RE = re.compile(r"[\x21-\x7b\x7d-\x7e]{4,64}")              # ASCII visible, sin espacios ni '|'
NOLOGIN = ("/bin/false", "/usr/bin/false", "/usr/sbin/nologin", "/sbin/nologin", "/bin/nologin")
MAX_DAYS = 3650


class Fail(Exception):
    def __init__(self, code, note=""):
        Exception.__init__(self, code)
        self.code = code
        self.note = note


def reply(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=True) + "\n")
    sys.stdout.flush()


def run(cmd, data=None, timeout=30):
    """Ejecuta un programa SIN shell. Devuelve (codigo, salida, errores)."""
    try:
        p = subprocess.run(cmd, input=(data or "").encode("utf-8"), stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, timeout=timeout)
        return (p.returncode, p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace"))
    except subprocess.TimeoutExpired:
        return (124, "", "tiempo agotado")
    except OSError as e:
        return (127, "", str(e))


# ---------------------------------------------------------------- candado de las bases
class DbLock(object):
    """flock exclusivo sobre cleanup.lock (el mismo que DB_LOCK del panel), espera hasta 30 s."""

    def __enter__(self):
        self.fd = os.open(LOCKF, os.O_RDWR | os.O_CREAT, 0o600)
        limit = time.time() + 30
        while True:
            try:
                fcntl.flock(self.fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                return self
            except OSError as e:
                if e.errno not in (errno.EAGAIN, errno.EACCES, errno.EWOULDBLOCK):
                    os.close(self.fd)
                    raise
                if time.time() > limit:
                    os.close(self.fd)
                    raise Fail("busy")
                time.sleep(0.05)

    def __exit__(self, *a):
        try:
            fcntl.flock(self.fd, fcntl.LOCK_UN)
        finally:
            os.close(self.fd)
        return False


# ---------------------------------------------------------------- bases de cuentas
def read_text(path):
    try:
        with open(path, "r", encoding="utf-8", errors="surrogateescape") as f:
            return f.read()
    except FileNotFoundError:
        return ""


def write_atomic(path, text):
    """Archivo temporal en la misma carpeta y reemplazo de una sola vez (como _db_filter del panel)."""
    fd, tmp = tempfile.mkstemp(prefix=".tmp-", dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", errors="surrogateescape") as f:
            f.write(text)
            f.flush()
            os.fsync(f.fileno())
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def db_lines():
    ls = read_text(USERDB).split("\n")
    if ls and ls[-1] == "":
        ls.pop()
    return ls


def save_db(lines):
    write_atomic(USERDB, "".join(l + "\n" for l in lines))


def find_row(lines, user):
    for i, l in enumerate(lines):
        p = l.split("|")
        if p[0] == user:
            return i, p
    return -1, None


def px_get(user):
    for l in read_text(PXDB).split("\n"):
        p = l.split("|")
        if len(p) >= 2 and p[0] == user and p[1].isdigit():
            return int(p[1])
    return None


def px_drop(user, rename_to=None):
    """Quita (o renombra) la hora exacta de vencimiento de una cuenta de prueba."""
    text = read_text(PXDB)
    if not text:
        return
    out, changed = [], False
    for l in text.split("\n"):
        if l == "":
            continue
        p = l.split("|")
        if p[0] == user:
            changed = True
            if rename_to:
                p[0] = rename_to
                out.append("|".join(p))
            continue
        out.append(l)
    if changed:
        write_atomic(PXDB, "".join(x + "\n" for x in out))


# ---------------------------------------------------------------- cuentas del sistema
def sys_user(name):
    try:
        return pwd.getpwnam(name)
    except KeyError:
        return None


def sys_group(name):
    try:
        return grp.getgrnam(name)
    except KeyError:
        return None


def is_panel_acct(name):
    """Igual que panel_acct del panel: UID normal y sin shell."""
    pw = sys_user(name)
    return bool(pw) and 1000 <= pw.pw_uid < 60000 and pw.pw_shell in NOLOGIN


def date_plus(days):
    """AAAA-MM-DD de hoy + dias, calculado con date igual que el panel."""
    rc, out, _ = run(["date", "-d", "+%d days" % days, "+%F"])
    out = out.strip()
    if rc == 0 and re.fullmatch(r"\d{4}-\d{2}-\d{2}", out):
        return out
    return (datetime.date.today() + datetime.timedelta(days=days)).isoformat()


def midnight_utc(datestr):
    try:
        y, m, d = [int(x) for x in datestr.split("-")]
        return int(datetime.datetime(y, m, d, tzinfo=datetime.timezone.utc).timestamp())
    except Exception:
        return None


def make_info(user, parts):
    """Datos de la cuenta. La cuenta vence a las 00:00 UTC de su fecha (como en el panel); las de
    prueba, a la hora exacta de users.exp."""
    pw = parts[1] if len(parts) > 1 else ""
    exp = parts[2] if len(parts) > 2 else ""
    lim = parts[3] if len(parts) > 3 else ""
    now = int(time.time())
    px = px_get(user)
    eff = px if px is not None else midnight_utc(exp)
    if eff is None:
        eff = 0
    return {
        "ok": True, "user": user, "pass": pw, "exp": exp, "exp_ts": eff,
        "exact": px is not None,
        "days_left": (eff - now) // 86400,          # hacia abajo, igual que days_left del panel
        "expired": now >= eff,
        "limit": int(lim) if lim.isdigit() else None,
    }


# ---------------------------------------------------------------- validaciones
def want_name(v):
    if not isinstance(v, str) or not NAME_RE.fullmatch(v):
        raise Fail("bad_user")
    return v


def want_pass(v):
    if not isinstance(v, str) or not PASS_RE.fullmatch(v):
        raise Fail("bad_pass")
    return v


def want_int(v, lo, hi, code):
    if isinstance(v, bool):
        raise Fail(code)
    if isinstance(v, str) and re.fullmatch(r"[0-9]{1,6}", v):
        v = int(v)
    if not isinstance(v, int) or v < lo or v > hi:
        raise Fail(code)
    return v


def need_account(user, lines):
    i, parts = find_row(lines, user)
    if parts is None or not is_panel_acct(user):
        raise Fail("not_found")
    return i, parts


def kill_sessions(user):
    """Corta las conexiones de la cuenta (SSH y Dropbear), como hace el panel al borrarla."""
    pids = set()
    if os.path.exists(SESSIONS):
        rc, out, _ = run([SESSIONS], timeout=25)
        for line in out.splitlines():
            f = line.split()
            if len(f) >= 2 and f[0] == user and f[1].isdigit() and int(f[1]) > 1 and int(f[1]) != os.getpid():
                pids.add(int(f[1]))
    for pid in pids:
        try:
            os.kill(pid, signal.SIGKILL)
        except OSError:
            pass
    run(["pkill", "-KILL", "-u", user])


# ---------------------------------------------------------------- operaciones
def op_create(r):
    user = want_name(r.get("user"))
    pw = want_pass(r.get("pass"))
    days = want_int(r.get("days", 30), 1, MAX_DAYS, "bad_days")
    limit = want_int(r.get("limit", 1), 1, 999, "bad_limit")
    with DbLock():
        lines = db_lines()
        if find_row(lines, user)[0] >= 0 or sys_user(user) or sys_group(user):
            raise Fail("exists")
        exp = date_plus(days)
        rc, _, err = run(["useradd", "-M", "-s", "/bin/false", "-e", exp, user])
        if rc != 0:
            raise Fail("exists" if rc == 9 else "create_failed", err)
        try:
            rc, _, err = run(["chpasswd"], "%s:%s\n" % (user, pw))
            if rc != 0:
                raise Fail("create_failed", err)
            px_drop(user)                       # una cuenta normal no tiene hora exacta de vencimiento
            lines.append("%s|%s|%s|%d" % (user, pw, exp, limit))
            save_db(lines)
        except BaseException:
            run(["userdel", "-f", user])
            raise
        return make_info(user, [user, pw, exp, str(limit)])


def op_login(r):
    user, pw = r.get("user"), r.get("pass")
    fmt_ok = (isinstance(user, str) and NAME_RE.fullmatch(user) is not None
              and isinstance(pw, str) and 0 < len(pw) <= 128)
    parts = None
    if fmt_ok:
        parts = find_row(db_lines(), user)[1]
    stored = parts[1] if parts is not None and len(parts) > 1 else "\x00sin-cuenta"
    given = pw if isinstance(pw, str) else ""
    same = hmac.compare_digest(stored.encode("utf-8", "surrogateescape"), given.encode("utf-8", "surrogateescape"))
    if not (fmt_ok and parts is not None and same and is_panel_acct(user)):
        raise Fail("bad_login")
    return make_info(user, parts)


def op_info(r):
    user = want_name(r.get("user"))
    parts = need_account(user, db_lines())[1]
    return make_info(user, parts)


def op_passwd(r):
    user = want_name(r.get("user"))
    pw = want_pass(r.get("pass"))
    with DbLock():
        lines = db_lines()
        i, parts = need_account(user, lines)
        old = parts[1] if len(parts) > 1 else ""
        rc, _, err = run(["chpasswd"], "%s:%s\n" % (user, pw))
        if rc != 0:
            raise Fail("passwd_failed", err)
        while len(parts) < 4:
            parts.append("")
        parts[1] = pw
        new_lines = list(lines)
        new_lines[i] = "|".join(parts)
        try:
            save_db(new_lines)
        except BaseException:
            if PASS_RE.fullmatch(old):          # la base no cambio: la clave del sistema vuelve a la anterior
                run(["chpasswd"], "%s:%s\n" % (user, old))
            raise
        return make_info(user, parts)


def rename_system(old, new):
    for _ in range(4):
        rc, _, err = run(["usermod", "-l", new, old])
        if rc == 0:
            return True
        if rc != 8:                              # 8 = la cuenta tiene procesos (conexiones) activos
            sys.stderr.write("usermod -l: %s\n" % err.strip()[:200])
            return False
        kill_sessions(old)
        time.sleep(0.4)
    return False


def op_rename(r):
    old = want_name(r.get("user"))
    new = want_name(r.get("new"))
    if old == new:
        raise Fail("same")
    with DbLock():
        lines = db_lines()
        i, parts = need_account(old, lines)
        if find_row(lines, new)[0] >= 0 or sys_user(new) or sys_group(new):
            raise Fail("exists")
        if not rename_system(old, new):
            raise Fail("rename_failed")
        grp_done = False
        g, pw_new = sys_group(old), sys_user(new)
        if g is not None and pw_new is not None and g.gr_gid == pw_new.pw_gid and not sys_group(new):
            grp_done = run(["groupmod", "-n", new, old])[0] == 0   # el grupo privado sigue al usuario
        steps = []
        try:
            new_parts = [new] + parts[1:]
            new_lines = list(lines)
            new_lines[i] = "|".join(new_parts)
            save_db(new_lines)
            steps.append("db")
            px_drop(old, rename_to=new)
            steps.append("px")
        except BaseException:
            try:                                  # volver atras todo lo que se alcanzo a cambiar
                if "px" in steps:
                    px_drop(new, rename_to=old)
                if "db" in steps:
                    save_db(lines)
            except Exception:
                pass
            if grp_done:
                run(["groupmod", "-n", old, new])
            run(["usermod", "-l", old, new])
            raise
        return make_info(new, new_parts)


OPS = {"create": op_create, "login": op_login, "info": op_info, "passwd": op_passwd, "rename": op_rename}


def main():
    raw = sys.stdin.buffer.read(8192)
    try:
        req = json.loads(raw.decode("utf-8"))
        if not isinstance(req, dict):
            raise ValueError("no es un objeto")
    except Exception:
        return reply({"ok": False, "error": "bad_request"})
    fn = OPS.get(req.get("op"))
    if fn is None:
        return reply({"ok": False, "error": "bad_request"})
    if os.geteuid() != 0:
        return reply({"ok": False, "error": "need_root"})
    if not os.path.isdir(BASE):
        return reply({"ok": False, "error": "no_panel"})
    try:
        out = fn(req)
    except Fail as e:
        if e.note:
            sys.stderr.write("%s: %s\n" % (e.code, e.note.strip()[:300]))
        out = {"ok": False, "error": e.code}
    except Exception:
        traceback.print_exc(file=sys.stderr)
        out = {"ok": False, "error": "internal"}
    reply(out)


if __name__ == "__main__":
    main()
__VPSWEB_FILE_HELPER_PY__
  sed -i "1s|^#!.*|#!$WEB_PY -I|" "$WEB_HELPER"
}

web_write_central_files() {
  web_put "$WEB_OPT/server.py" 755 root:root <<'__VPSWEB_FILE_SERVER_PY__' || return 1
#!/usr/bin/python3
# -*- coding: utf-8 -*-
# VPS WEB 1.1 - servidor de la pagina de cuentas (solo biblioteca estandar de Python 3.8 o mas nueva)
#
# Corre como el usuario "vpsweb" (sin permisos). Todo lo que toca cuentas del sistema lo pide al
# ayudante /usr/local/bin/vps-webctl (root) con sudo; este programa nunca lee users.db.
#
#   - HTTP y HTTPS en el MISMO puerto (se detecta si la conexion empieza con un saludo TLS).
#   - Sesion con cookie firmada (HttpOnly, SameSite=Strict); cambiar la clave cierra las demas sesiones.
#   - Limite de intentos fallidos por IP y por usuario, y de cuentas creadas por hora y por IP.
#   - Varias VPS: las VPS nuevas se conectan a esta pagina con un codigo de un solo uso. Ellas llaman
#     (long-poll, TLS fijado al certificado de esta pagina) y reciben las operaciones de cuentas; esta
#     pagina nunca abre conexiones hacia ellas. La VPS donde corre la pagina es el servidor "local".
#   - Administracion (la usa el panel, como root):  server.py admin code|nodes|remove|rename|fp|...
import base64
import fcntl
import hashlib
import hmac
import ipaddress
import json
import os
import pwd
import re
import secrets
import shlex
import socket
import ssl
import subprocess
import sys
import threading
import time
import traceback
from http.cookies import CookieError, SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

VERSION = "1.1"

CONF_FILE = os.environ.get("VPSWEB_CONF", "/etc/vpsweb/vpsweb.conf")
STATIC_DIR = os.environ.get("VPSWEB_STATIC", "/opt/vpsweb/static")
STATE_DIR = os.environ.get("VPSWEB_STATE", "/var/lib/vpsweb")
HELPER_CMD = shlex.split(os.environ.get("VPSWEB_HELPER", "sudo -n /usr/local/bin/vps-webctl"))

DEFAULTS = {
    "PORT": "8443",                 # puerto (HTTP y HTTPS a la vez)
    "BIND": "0.0.0.0",              # direccion; "::" para IPv4 e IPv6
    "SITE_NAME": "Cuenta VPN",      # titulo de la pagina
    "USER_PREFIX": "vpn",           # prefijo de los usuarios que se generan solos
    "DEFAULT_DAYS": "30",           # dias de validez por defecto
    "DEFAULT_LIMIT": "1",           # conexiones simultaneas por defecto
    "ALLOW_CHOOSE": "1",            # 1 = el formulario deja elegir dias y conexiones (prueba); 0 = no
    "MAX_DAYS": "3650",             # maximo de dias que se pueden pedir
    "REG_CODE": "",                 # vacio = cualquiera puede crear cuentas; con valor, pide ese codigo
    "CREATE_PER_HOUR": "60",        # cuentas que una misma IP puede crear por hora (0 = sin limite)
    "SESSION_HOURS": "168",         # duracion de la sesion
    "LOCAL_NAME": "Servidor 1",     # como se llama esta VPS en la lista de servidores de la pagina
    "NODES": "1",                   # 1 = acepta VPS conectadas con codigo; 0 = solo esta VPS
    "TLS_CERT": "/etc/vpsweb/tls/cert.pem",
    "TLS_KEY": "/etc/vpsweb/tls/key.pem",
}

# Rangos de IP de Cloudflare (https://www.cloudflare.com/ips). Solo si la conexion llega desde uno de
# ellos se cree en CF-Connecting-IP; si Cloudflare agrega rangos nuevos, simplemente se usa la IP directa.
CF_NETS = [ipaddress.ip_network(n) for n in (
    "173.245.48.0/20", "103.21.244.0/22", "103.22.200.0/22", "103.31.4.0/22", "141.101.64.0/18",
    "108.162.192.0/18", "190.93.240.0/20", "188.114.96.0/20", "197.234.240.0/22", "198.41.128.0/17",
    "162.158.0.0/15", "104.16.0.0/13", "104.24.0.0/14", "172.64.0.0/13", "131.0.72.0/22",
    "2400:cb00::/32", "2606:4700::/32", "2803:f800::/32", "2405:b500::/32", "2405:8100::/32",
    "2a06:98c0::/29", "2c0f:f248::/32")]

NAME_RE = re.compile(r"[a-z_][a-z0-9_-]{2,30}")                 # igual que valid_name del panel
PASS_RE = re.compile(r"[\x21-\x7b\x7d-\x7e]{4,64}")             # ASCII visible, sin espacios ni '|'
PW_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789"   # sin 0/O/1/l/I

STATUS = {
    "bad_request": 400, "bad_user": 400, "bad_pass": 400, "bad_days": 400, "bad_limit": 400, "same": 400,
    "bad_server": 400,
    "bad_login": 401, "no_session": 401, "not_found": 401, "node_auth": 401,
    "code": 403, "node_code": 403, "origin": 403, "page": 404, "method": 405, "exists": 409,
    "length": 411, "big": 413, "ctype": 415, "rate": 429,
    "internal": 500, "create_failed": 500, "passwd_failed": 500, "rename_failed": 500,
    "busy": 503, "helper": 503, "need_root": 503, "no_panel": 503, "node_offline": 503, "node_timeout": 504,
}
MSG = {
    "bad_request": "Solicitud no válida.",
    "bad_user": "Usuario no válido: usa de 3 a 31 caracteres (letras minúsculas, números, _ o -) y empieza con una letra o _.",
    "bad_pass": "Contraseña no válida: de 4 a 64 caracteres, sin espacios y sin el símbolo |.",
    "bad_days": "Días no válidos.",
    "bad_limit": "Conexiones no válidas (de 1 a 999).",
    "same": "El usuario nuevo es igual al actual.",
    "bad_login": "Usuario o contraseña incorrectos.",
    "no_session": "Inicia sesión para continuar.",
    "not_found": "Esa cuenta ya no existe.",
    "code": "Código de acceso incorrecto.",
    "origin": "Solicitud rechazada.",
    "page": "No encontrado.",
    "method": "Método no permitido.",
    "exists": "Ese usuario ya existe. Elige otro.",
    "length": "Solicitud no válida.",
    "big": "Solicitud demasiado grande.",
    "ctype": "Solicitud no válida.",
    "rate": "Demasiados intentos. Espera un momento y vuelve a intentar.",
    "internal": "Error interno. Intenta otra vez.",
    "create_failed": "No se pudo crear la cuenta en el servidor.",
    "passwd_failed": "No se pudo cambiar la contraseña en el servidor.",
    "rename_failed": "No se pudo cambiar el usuario (si estaba conectado, vuelve a intentar).",
    "busy": "El servidor está ocupado. Intenta otra vez en unos segundos.",
    "helper": "El servidor no pudo completar la operación. Revisa que VPS PANEL siga instalado.",
    "need_root": "El servidor no pudo completar la operación.",
    "no_panel": "VPS PANEL no está instalado en este servidor.",
    "bad_server": "Elige un servidor de la lista.",
    "node_auth": "No autorizado.",
    "node_code": "Código de conexión no válido o vencido.",
    "node_offline": "Ese servidor no está disponible ahora. Inténtalo de nuevo en unos minutos.",
    "node_timeout": "El servidor tardó demasiado en responder. Inténtalo otra vez.",
}

SEC_HEADERS = (
    ("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; "
                                "font-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'"),
    ("X-Content-Type-Options", "nosniff"),
    ("X-Frame-Options", "DENY"),
    ("Referrer-Policy", "no-referrer"),
    ("Permissions-Policy", "camera=(), microphone=(), geolocation=(), payment=()"),
    ("Cross-Origin-Opener-Policy", "same-origin"),
)

NOCACHE = "no-store"
LONGCACHE = "public, max-age=604800"
STATIC = {
    "/": ("index.html", "text/html; charset=utf-8", NOCACHE),
    "/index.html": ("index.html", "text/html; charset=utf-8", NOCACHE),
    "/app.css": ("app.css", "text/css; charset=utf-8", NOCACHE),
    "/app.js": ("app.js", "application/javascript; charset=utf-8", NOCACHE),
    "/favicon.svg": ("favicon.svg", "image/svg+xml", LONGCACHE),
    "/fonts/b612-400.woff2": ("fonts/b612-400.woff2", "font/woff2", LONGCACHE),
    "/fonts/b612-700.woff2": ("fonts/b612-700.woff2", "font/woff2", LONGCACHE),
    "/fonts/b612-mono-400.woff2": ("fonts/b612-mono-400.woff2", "font/woff2", LONGCACHE),
    "/fonts/b612-mono-700.woff2": ("fonts/b612-mono-700.woff2", "font/woff2", LONGCACHE),
}

CONF = dict(DEFAULTS)
SECRET = b""
TLS_CTX = None
SLOTS = threading.BoundedSemaphore(100)         # conexiones atendidas a la vez (cada VPS conectada ocupa una)
HELPER_SLOTS = threading.BoundedSemaphore(6)    # llamadas al ayudante a la vez
COOKIE = "vw_session"


def log(msg):
    try:
        sys.stderr.write(re.sub(r"[^\x20-\x7e -￿]", "?", str(msg)) + "\n")
        sys.stderr.flush()
    except Exception:
        pass


# ------------------------------------------------------------------ configuracion
def load_conf(path):
    conf = dict(DEFAULTS)
    try:
        with open(path, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                k, v = k.strip().upper(), v.strip()
                if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
                    v = v[1:-1]
                if k in DEFAULTS:
                    conf[k] = v
    except FileNotFoundError:
        pass
    return conf


def conf_int(key, lo, hi):
    try:
        v = int(CONF[key])
    except ValueError:
        v = int(DEFAULTS[key])
    return max(lo, min(hi, v))


def load_secret():
    path = os.path.join(STATE_DIR, "secret")
    try:
        with open(path, "rb") as f:
            s = f.read().strip()
            if len(s) >= 32:
                return s
    except OSError:
        pass
    s = secrets.token_hex(32).encode("ascii")
    try:
        os.makedirs(STATE_DIR, mode=0o700, exist_ok=True)
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "wb") as f:
            f.write(s + b"\n")
    except OSError:
        log("aviso: no se pudo guardar la clave de las sesiones; se cerraran al reiniciar el servicio")
    return s


def make_tls():
    cert, key = CONF["TLS_CERT"], CONF["TLS_KEY"]
    if cert and key and os.path.exists(cert) and os.path.exists(key):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.minimum_version = ssl.TLSVersion.TLSv1_2
        ctx.load_cert_chain(cert, key)
        try:
            ctx.set_alpn_protocols(["http/1.1"])
        except (NotImplementedError, ssl.SSLError):
            pass
        return ctx
    return None


# ------------------------------------------------------------------ red / limites
def parse_ip(s):
    try:
        ip = ipaddress.ip_address(str(s).split("%")[0])
    except ValueError:
        return None
    if ip.version == 6 and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    return ip


def from_cloudflare(peer):
    ip = parse_ip(peer)
    return ip is not None and any(ip.version == n.version and ip in n for n in CF_NETS)


class Window(object):
    """Cuenta eventos por clave en una ventana de tiempo (en memoria)."""

    def __init__(self, limit, seconds):
        self.limit, self.seconds = limit, seconds
        self.hits = {}
        self.lock = threading.Lock()

    def _prune(self, key, now):
        q = [t for t in self.hits.get(key, []) if now - t < self.seconds]
        if q:
            self.hits[key] = q
        else:
            self.hits.pop(key, None)
        return q

    def wait(self, key):
        """Segundos que faltan para poder volver a intentar (0 = libre)."""
        if self.limit <= 0:
            return 0
        now = time.time()
        with self.lock:
            q = self._prune(key, now)
            if len(q) < self.limit:
                return 0
            return int(self.seconds - (now - q[0])) + 1

    def add(self, key):
        if self.limit <= 0:
            return
        now = time.time()
        with self.lock:
            q = self._prune(key, now)
            q.append(now)
            self.hits[key] = q
            if len(self.hits) > 20000:
                for k in list(self.hits)[:10000]:
                    self._prune(k, now)

    def reset(self, key):
        with self.lock:
            self.hits.pop(key, None)


FAIL_IP = Window(30, 600)       # 30 intentos fallidos por IP en 10 minutos
FAIL_USER = Window(10, 600)     # 10 intentos fallidos por usuario en 10 minutos
CREATE_WIN = Window(60, 3600)   # se ajusta al arrancar con CREATE_PER_HOUR


# ------------------------------------------------------------------ sesion
def b64e(b):
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode("ascii")


def b64d(s):
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def fingerprint(user, pw):
    return hmac.new(SECRET, ("pw\x00%s\x00%s" % (user, pw)).encode("utf-8"), hashlib.sha256).hexdigest()[:24]


def make_token(user, pw, ttl, node=None):
    body = json.dumps({"u": user, "n": node or LOCAL, "pf": fingerprint(user, pw), "exp": int(time.time()) + ttl},
                      separators=(",", ":")).encode("utf-8")
    return b64e(body) + "." + b64e(hmac.new(SECRET, body, hashlib.sha256).digest())


def read_token(tok):
    try:
        body_b64, sig_b64 = tok.split(".", 1)
        body, sig = b64d(body_b64), b64d(sig_b64)
        if not hmac.compare_digest(sig, hmac.new(SECRET, body, hashlib.sha256).digest()):
            return None
        data = json.loads(body.decode("utf-8"))
        if (not isinstance(data, dict) or not isinstance(data.get("u"), str)
                or not isinstance(data.get("pf"), str) or int(data.get("exp", 0)) < time.time()):
            return None
        if not isinstance(data.get("n", LOCAL), str):
            return None
        data["n"] = data.get("n", LOCAL)          # las sesiones de la version 1.0 no traen servidor: eran de la local
        return data
    except Exception:
        return None


# ------------------------------------------------------------------ ayudante root
def helper(req):
    with HELPER_SLOTS:
        try:
            p = subprocess.run(HELPER_CMD, input=json.dumps(req).encode("utf-8"), stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, timeout=45)
        except subprocess.TimeoutExpired:
            return {"ok": False, "error": "busy"}
        except OSError as e:
            log("ayudante: no se pudo ejecutar (%s)" % e)
            return {"ok": False, "error": "helper"}
    if p.stderr.strip():
        log("ayudante: " + p.stderr.decode("utf-8", "replace").strip()[:300].replace("\n", " | "))
    try:
        out = json.loads(p.stdout.decode("utf-8"))
        if isinstance(out, dict):
            return out
    except ValueError:
        pass
    return {"ok": False, "error": "helper"}


def public(acc, node=None):
    out = dict((k, acc.get(k)) for k in ("user", "pass", "exp", "exp_ts", "exact", "days_left", "expired"))
    out["server"] = server_name(node or acc.get("node"))
    return out


def gen_password(n=10):
    return "".join(secrets.choice(PW_ALPHABET) for _ in range(n))


def gen_username():
    return "%s%05d" % (CONF["USER_PREFIX"], secrets.randbelow(100000))


class ApiError(Exception):
    def __init__(self, code, status=None, retry=None):
        Exception.__init__(self, code)
        self.code = code if code in MSG else "internal"
        self.status = status or STATUS.get(self.code, 400)
        self.retry = retry


def from_helper(res):
    return ApiError(res.get("error") if isinstance(res.get("error"), str) else "helper")


def sget(b, key, maxlen):
    v = b.get(key, "")
    if v is None:
        return ""
    if not isinstance(v, str) or len(v) > maxlen:
        raise ApiError("bad_request")
    return v


def to_int(v, default, lo, hi, code):
    if v is None or v == "":
        return default
    if isinstance(v, bool):
        raise ApiError(code)
    if isinstance(v, str) and re.fullmatch(r"[0-9]{1,6}", v):
        v = int(v)
    if not isinstance(v, int) or v < lo or v > hi:
        raise ApiError(code)
    return v


# ------------------------------------------------------------------ servidores (varias VPS)
LOCAL = "local"                 # id de la VPS donde corre la pagina
SVC_USER = "vpsweb"
NODE_ID_RE = re.compile(r"n[0-9a-f]{8}")
NODE_TOKEN_RE = re.compile(r"(n[0-9a-f]{8})\.([A-Za-z0-9_-]{20,64})")
NODE_OPS = ("create", "login", "info", "passwd", "rename")
def _env_secs(name, default):       # las variables VPSWEB_* de tiempos son solo para pruebas
    try:
        return max(1, min(600, int(os.environ.get(name, default))))
    except ValueError:
        return default


ONLINE_SECS = _env_secs("VPSWEB_ONLINE_SECS", 35)   # una VPS cuenta como conectada si llamo hace menos de esto
MAX_NODES = 30                  # VPS conectadas como maximo
MAX_CODES = 20                  # codigos de conexion pendientes como maximo
CODE_HOURS = 24                 # validez de un codigo de conexion
JOB_SECS = _env_secs("VPSWEB_JOB_SECS", 12)         # cuanto espera la pagina la respuesta de una VPS (el navegador corta a los 15 s)
POLL_SECS = _env_secs("VPSWEB_POLL_SECS", 25)       # cuanto espera una VPS por trabajo antes de volver a llamar
MAX_QUEUE = 40                  # operaciones en espera por VPS
NOSAVE = object()
NODES_FILE = os.path.join(STATE_DIR, "nodes.json")
USERMAP_FILE = os.path.join(STATE_DIR, "users.map")
NODE_FAIL = None                # se crea mas abajo (Window)


def sha(s):
    return hashlib.sha256(s.encode("utf-8")).hexdigest()


def num(v, default=0):
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return default
    return v


def clean_name(v, fallback):
    s = re.sub(r"[^\w .+()\-]", "", str(v if v is not None else ""))
    s = re.sub(r" +", " ", s).strip()[:24].strip()
    return s or fallback


def clean_ver(v):
    return re.sub(r"[^0-9A-Za-z._-]", "", str(v if v is not None else ""))[:12]


def clean_ip(v):
    return re.sub(r"[^0-9A-Fa-f.:]", "", str(v if v is not None else ""))[:45]


def unique_name(nodes, want, reserved=()):
    taken = set(str(v.get("name", "")).lower() for v in nodes.values() if isinstance(v, dict))
    taken.update(str(r).lower() for r in reserved)
    if want.lower() not in taken:
        return want
    for i in range(2, 100):
        cand = "%s %d" % (want[:20].strip(), i)
        if cand.lower() not in taken:
            return cand
    return want


class Registry(object):
    """VPS conectadas y codigos de conexion pendientes. Es un archivo JSON compartido con "server.py admin"
    (candado flock + escritura atomica); solo se vuelve a leer cuando cambia."""

    def __init__(self, path):
        self.path = path
        self.lock = threading.RLock()
        self.data = {"nodes": {}, "codes": {}}
        self.sig = None
        self.seen = {}              # id -> ultima vez que llamo (en memoria; al archivo va cada minuto)

    def _read(self):
        try:
            st = os.stat(self.path)
        except OSError:
            if self.sig is not None:
                self.data, self.sig = {"nodes": {}, "codes": {}}, None
            return
        sig = (st.st_mtime_ns, st.st_size)
        if sig == self.sig:
            return
        try:
            with open(self.path, "r", encoding="utf-8") as f:
                d = json.load(f)
            if not (isinstance(d, dict) and isinstance(d.get("nodes"), dict) and isinstance(d.get("codes"), dict)):
                raise ValueError("formato")
        except (OSError, ValueError) as e:
            log("aviso: no se pudo leer %s (%s); se sigue con lo que habia en memoria" % (self.path, e))
            self.sig = sig
            return
        self.data, self.sig = d, sig

    def _write(self):
        os.makedirs(os.path.dirname(self.path), mode=0o700, exist_ok=True)
        tmp = "%s.tmp%d" % (self.path, os.getpid())
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(self.data, f, separators=(",", ":"), sort_keys=True)
                f.flush()
                os.fsync(f.fileno())
            os.replace(tmp, self.path)
        except BaseException:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
        st = os.stat(self.path)
        self.sig = (st.st_mtime_ns, st.st_size)

    def mutate(self, fn):
        """Lee el archivo con candado, aplica fn(data) y lo guarda. fn puede devolver NOSAVE para no escribir."""
        with self.lock:
            os.makedirs(os.path.dirname(self.path), mode=0o700, exist_ok=True)
            fd = os.open(self.path + ".lock", os.O_RDWR | os.O_CREAT, 0o600)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX)
                self.sig = None
                self._read()
                out = fn(self.data)
                if out is not NOSAVE:
                    self._write()
                    return out
                return None
            finally:
                os.close(fd)

    # --- consulta
    def nodes(self):
        with self.lock:
            self._read()
            items = [(k, dict(v)) for k, v in self.data["nodes"].items()
                     if NODE_ID_RE.fullmatch(k) and isinstance(v, dict) and isinstance(v.get("tok"), str)]
        items.sort(key=lambda kv: (num(kv[1].get("added")), kv[0]))
        return items

    def get(self, nid):
        with self.lock:
            self._read()
            v = self.data["nodes"].get(nid) if isinstance(nid, str) else None
            if isinstance(v, dict) and isinstance(v.get("tok"), str):
                return dict(v)
        return None

    def name(self, nid):
        n = self.get(nid)
        return clean_name(n.get("name"), "Servidor") if n else "Servidor"

    def auth(self, token):
        """id de la VPS dueña del token, o None."""
        m = NODE_TOKEN_RE.fullmatch(token or "")
        if not m:
            return None
        n = self.get(m.group(1))
        if n is not None and hmac.compare_digest(n["tok"], sha(token)):
            return m.group(1)
        return None

    def pending_codes(self):
        now = time.time()
        with self.lock:
            self._read()
            return sorted(int(num(c.get("exp"))) for c in self.data["codes"].values()
                          if isinstance(c, dict) and num(c.get("exp")) > now)

    # --- cambios
    def touch(self, nid, ip, ver):
        now = time.time()
        self.seen[nid] = now
        with self.lock:
            self._read()
            n = self.data["nodes"].get(nid)
            if not isinstance(n, dict):
                return
            stale = now - num(n.get("seen")) >= 60 or n.get("ip") != ip or n.get("ver") != ver
        if not stale:
            return

        def fn(d):
            m = d["nodes"].get(nid)
            if not isinstance(m, dict):
                return NOSAVE
            m["seen"], m["ip"], m["ver"] = int(now), ip, ver

        try:
            self.mutate(fn)
        except OSError as e:
            log("aviso: no se pudo guardar el estado de una VPS (%s)" % e)

    def enroll(self, secret, name, ip, ver, reserved=()):
        """Canjea un codigo de un solo uso por una VPS nueva. Devuelve (id, token, nombre) o None."""
        h = sha(secret)
        now = int(time.time())

        def fn(d):
            codes = d["codes"]
            for k in [k for k, c in codes.items() if not isinstance(c, dict) or num(c.get("exp")) < now]:
                del codes[k]
            if h not in codes or len(d["nodes"]) >= MAX_NODES:
                return None
            del codes[h]
            nid = "n" + secrets.token_hex(4)
            while nid in d["nodes"]:
                nid = "n" + secrets.token_hex(4)
            token = "%s.%s" % (nid, secrets.token_urlsafe(32))
            nm = unique_name(d["nodes"], clean_name(name, "VPS %d" % (len(d["nodes"]) + 2)), reserved)
            d["nodes"][nid] = {"name": nm, "tok": sha(token), "added": round(time.time(), 3), "seen": now, "ip": ip, "ver": ver}
            return (nid, token, nm)

        return self.mutate(fn)

    def new_code(self, hours):
        secret = secrets.token_urlsafe(18)
        now = int(time.time())
        exp = now + int(hours * 3600)

        def fn(d):
            codes = d["codes"]
            for k in [k for k, c in codes.items() if not isinstance(c, dict) or num(c.get("exp")) < now]:
                del codes[k]
            while len(codes) >= MAX_CODES:
                del codes[min(codes, key=lambda k: num(codes[k].get("exp")))]
            codes[sha(secret)] = {"exp": exp}

        self.mutate(fn)
        return secret, exp

    def drop_codes(self):
        self.mutate(lambda d: d["codes"].clear())

    def remove(self, nid):
        def fn(d):
            return True if d["nodes"].pop(nid, None) is not None else NOSAVE
        done = bool(self.mutate(fn))
        self.seen.pop(nid, None)
        return done

    def rename(self, nid, name, reserved=()):
        def fn(d):
            n = d["nodes"].get(nid)
            if not isinstance(n, dict):
                return NOSAVE
            others = dict((k, v) for k, v in d["nodes"].items() if k != nid)
            n["name"] = unique_name(others, name, reserved)
            return n["name"]
        return self.mutate(fn)


class UserMap(object):
    """usuario -> servidor donde se creo la cuenta. Archivo de lineas "usuario|servidor" (la ultima gana;
    "usuario|" borra). Solo escribe este programa."""

    def __init__(self, path):
        self.path = path
        self.lock = threading.Lock()
        self.map = {}
        self.loaded = False

    def load(self):
        with self.lock:
            self.map, lines = {}, 0
            try:
                with open(self.path, "r", encoding="utf-8") as f:
                    for line in f:
                        lines += 1
                        u, _, n = line.rstrip("\n").partition("|")
                        if not NAME_RE.fullmatch(u):
                            continue
                        if n == LOCAL or NODE_ID_RE.fullmatch(n):
                            self.map[u] = n
                        else:
                            self.map.pop(u, None)
            except OSError:
                pass
            self.loaded = True
            if lines > 2 * len(self.map) + 200:
                self._rewrite()

    def _rewrite(self):
        tmp = "%s.tmp%d" % (self.path, os.getpid())
        try:
            os.makedirs(os.path.dirname(self.path), mode=0o700, exist_ok=True)
            fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                for u, n in sorted(self.map.items()):
                    f.write("%s|%s\n" % (u, n))
            os.replace(tmp, self.path)
        except OSError as e:
            log("aviso: no se pudo compactar %s (%s)" % (self.path, e))

    def _append(self, line):
        try:
            os.makedirs(os.path.dirname(self.path), mode=0o700, exist_ok=True)
            fd = os.open(self.path, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
            with os.fdopen(fd, "a", encoding="utf-8") as f:
                f.write(line)
        except OSError as e:
            log("aviso: no se pudo guardar %s (%s)" % (self.path, e))

    def get(self, user):
        with self.lock:
            return self.map.get(user)

    def set(self, user, node):
        if not NAME_RE.fullmatch(user or ""):
            return
        with self.lock:
            if self.map.get(user) == node:
                return
            self.map[user] = node
            self._append("%s|%s\n" % (user, node))

    def delete(self, user):
        with self.lock:
            if self.map.pop(user, None) is not None:
                self._append("%s|\n" % user)


class Job(object):
    __slots__ = ("id", "node", "op", "req", "ev", "res", "taken")

    def __init__(self, node, op, req):
        self.id = secrets.token_hex(8)
        self.node, self.op, self.req = node, op, req
        self.ev = threading.Event()
        self.res = None
        self.taken = False


class Hub(object):
    """Cola de operaciones por VPS. La pagina deja la operacion aqui; la VPS la recoge con /node/poll y
    devuelve el resultado con /node/result."""

    def __init__(self):
        self.cond = threading.Condition()
        self.queues = {}            # id de VPS -> [Job] (aun sin recoger)
        self.waiting = {}           # id de trabajo -> Job (esperando respuesta)
        self.polls = {}             # id de VPS -> llamadas esperando trabajo ahora mismo

    def active(self, nid):
        with self.cond:
            return self.polls.get(nid, 0) > 0

    def enter(self, nid):
        with self.cond:
            self.polls[nid] = self.polls.get(nid, 0) + 1

    def leave(self, nid):
        with self.cond:
            n = self.polls.get(nid, 0) - 1
            if n > 0:
                self.polls[nid] = n
            else:
                self.polls.pop(nid, None)

    def submit(self, nid, op, req, timeout):
        job = Job(nid, op, req)
        with self.cond:
            q = self.queues.setdefault(nid, [])
            if len(q) >= MAX_QUEUE:
                raise ApiError("busy")
            q.append(job)
            self.waiting[job.id] = job
            self.cond.notify_all()
        got = job.ev.wait(timeout)
        with self.cond:
            self.waiting.pop(job.id, None)
            q = self.queues.get(nid, [])
            if job in q:
                q.remove(job)
        if not got:
            raise ApiError("node_timeout")
        return job.res

    def poll(self, nid, wait):
        end = time.time() + wait
        with self.cond:
            while True:
                q = self.queues.get(nid)
                if q:
                    job = q.pop(0)
                    job.taken = True
                    return job
                left = end - time.time()
                if left <= 0:
                    return None
                self.cond.wait(left)

    def requeue(self, job):
        """La respuesta no llego a la VPS: el trabajo vuelve al principio de la cola."""
        with self.cond:
            if job.id in self.waiting and not job.ev.is_set():
                job.taken = False
                self.queues.setdefault(job.node, []).insert(0, job)
                self.cond.notify_all()

    def finish(self, nid, job_id, res):
        with self.cond:
            job = self.waiting.get(job_id)
            if job is None or job.node != nid or not job.taken or job.ev.is_set():
                return False
            job.res = res
        job.ev.set()
        return True


REG = Registry(NODES_FILE)
HUB = Hub()
USERS = UserMap(USERMAP_FILE)
NODE_FAIL = Window(20, 600)     # 20 intentos fallidos de una VPS por IP en 10 minutos


def local_name():
    return clean_name(CONF.get("LOCAL_NAME"), "Servidor 1")


def node_online(nid):
    if nid == LOCAL:
        return True
    return HUB.active(nid) or time.time() - REG.seen.get(nid, 0) < ONLINE_SECS


def servers():
    """[(id, nombre, conectada)] con la VPS local primero."""
    out = [(LOCAL, local_name(), True)]
    for nid, n in REG.nodes():
        out.append((nid, clean_name(n.get("name"), "Servidor"), node_online(nid)))
    return out


def server_name(nid):
    return local_name() if nid in (None, LOCAL) else REG.name(nid)


def valid_server(nid):
    return nid == LOCAL or (isinstance(nid, str) and REG.get(nid) is not None)


def clean_res(res):
    """Las respuestas de otras VPS no son de fiar: solo pasan los campos esperados, con su tipo."""
    if not isinstance(res, dict):
        return {"ok": False, "error": "helper"}
    if res.get("ok") is True:
        u, p = res.get("user"), res.get("pass")
        if not (isinstance(u, str) and 0 < len(u) <= 64 and "\x00" not in u
                and isinstance(p, str) and 0 < len(p) <= 128 and "\x00" not in p):
            return {"ok": False, "error": "helper"}
        exp = res.get("exp")
        ts, dl = res.get("exp_ts"), res.get("days_left")
        return {
            "ok": True, "user": u, "pass": p,
            "exp": exp if isinstance(exp, str) and re.fullmatch(r"\d{4}-\d{2}-\d{2}", exp) else "",
            "exp_ts": ts if isinstance(ts, int) and not isinstance(ts, bool) and 0 <= ts <= 4102444800 else 0,
            "exact": res.get("exact") is True,
            "days_left": dl if isinstance(dl, int) and not isinstance(dl, bool) and -100000 <= dl <= 100000 else 0,
            "expired": res.get("expired") is True,
        }
    err = res.get("error")
    return {"ok": False, "error": err if isinstance(err, str) and err in MSG else "helper"}


def backend(node, req):
    """Ejecuta una operacion de cuentas en la VPS indicada (la local o una conectada)."""
    if node == LOCAL:
        return clean_res(helper(req))
    if REG.get(node) is None:
        raise ApiError("bad_server")
    if not node_online(node):
        raise ApiError("node_offline")
    return clean_res(HUB.submit(node, req["op"], req, JOB_SECS))


def name_taken(user, node):
    """Otro servidor (no el elegido) ya tiene una cuenta con ese nombre, creada desde la pagina. Se comprueba
    con el servidor dueño: si la cuenta ya no existe (vencio y la borraron), el nombre vuelve a estar libre."""
    other = USERS.get(user)
    if other is None or other == node or not valid_server(other):
        return False
    try:
        res = backend(other, {"op": "info", "user": user})
    except ApiError:
        return True                 # no se puede comprobar ahora: mejor evitar el choque
    if res.get("ok"):
        return True
    if res.get("error") in ("not_found", "bad_user"):
        USERS.delete(user)
        return False
    return True


def login_any(user, pw):
    """Busca la cuenta: en su servidor si ya se sabe cual es; si no, en cada VPS conectada. (servidor, cuenta)."""
    mapped = USERS.get(user)
    if mapped is not None and not valid_server(mapped):
        mapped = None
    if mapped is not None:
        order = [mapped]
    else:
        order = [LOCAL] + [nid for nid, _ in REG.nodes() if node_online(nid)]
    req = {"op": "login", "user": user, "pass": pw}
    for n in order:
        try:
            res = backend(n, req)
        except ApiError as e:
            if e.code in ("node_offline", "node_timeout", "busy") and mapped is None:
                continue
            raise
        if res.get("ok"):
            USERS.set(res["user"], n)
            return n, res
        if res.get("error") != "bad_login":
            raise from_helper(res)
    raise ApiError("bad_login")


# ------------------------------------------------------------------ HTTP
class Handler(BaseHTTPRequestHandler):
    server_version = "vpsweb"
    sys_version = ""
    protocol_version = "HTTP/1.1"
    timeout = 20
    is_tls = False
    _timer = None
    _body_read = False

    # --- conexion: HTTP o HTTPS segun el primer byte
    def setup(self):
        conn = self.request
        conn.settimeout(10)
        try:
            first = conn.recv(1, socket.MSG_PEEK)
        except OSError:
            first = b""
        if not first:
            raise ConnectionError("conexion vacia")
        if first == b"\x16":
            if TLS_CTX is None:
                raise ConnectionError("HTTPS no esta activado")
            conn = TLS_CTX.wrap_socket(conn, server_side=True)
            self.request = conn
            self.is_tls = True
        # una conexion no puede vivir mas de 60 s (frena conexiones lentas que ocupan un lugar)
        self._timer = threading.Timer(60, self._cut)
        self._timer.daemon = True
        self._timer.start()
        BaseHTTPRequestHandler.setup(self)

    def _cut(self):
        for fn in (lambda: self.request.shutdown(socket.SHUT_RDWR), lambda: self.request.close()):
            try:
                fn()
            except Exception:
                pass

    def finish(self):
        if self._timer is not None:
            self._timer.cancel()
        try:
            BaseHTTPRequestHandler.finish(self)
        finally:
            try:
                self.connection.close()
            except Exception:
                pass

    # --- datos del cliente
    def get_ip(self):
        peer = self.client_address[0]
        if from_cloudflare(peer):
            ip = parse_ip((self.headers.get("CF-Connecting-IP") or "").strip())
            if ip is not None:
                return str(ip)
        p = parse_ip(peer)
        return str(p) if p is not None else str(peer)

    def is_secure(self):
        if self.is_tls:
            return True
        if from_cloudflare(self.client_address[0]):
            if (self.headers.get("X-Forwarded-Proto") or "").lower() == "https":
                return True
            if '"https"' in (self.headers.get("CF-Visitor") or ""):
                return True
        return False

    def log_message(self, fmt, *args):
        try:
            ip = self.get_ip()
        except Exception:
            ip = self.client_address[0]
        log("%s %s" % (ip, fmt % args))

    # --- respuestas
    def _send(self, status, body, ctype, extra=None, head=False, cache=NOCACHE):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", cache)
        for k, v in SEC_HEADERS:
            self.send_header(k, v)
        for k, v in (extra or []):
            self.send_header(k, v)
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        if not head and body:
            self.wfile.write(body)

    def send_json(self, status, obj, extra=None, head=False):
        self._send(status, json.dumps(obj, ensure_ascii=False).encode("utf-8"), "application/json; charset=utf-8", extra, head)

    def send_error(self, code, message=None, explain=None):
        self._send(code, ("error %d\n" % code).encode("ascii"), "text/plain; charset=utf-8",
                   head=(getattr(self, "command", None) == "HEAD"))

    def drain(self):
        """Descarta el cuerpo que no se alcanzo a leer: si se cierra con datos pendientes, el cliente puede
        recibir un reinicio de conexion en vez de ver el mensaje de error."""
        if self._body_read:
            return
        try:
            n = int(self.headers.get("Content-Length") or 0)
            if 0 < n <= 65536:
                self.rfile.read(n)
            self._body_read = True
        except (ValueError, OSError):
            pass

    def fail(self, e, head=False):
        extra = [("Retry-After", str(e.retry))] if e.retry else None
        out = {"ok": False, "error": e.code, "message": MSG.get(e.code, MSG["internal"])}
        if e.retry:
            out["retry"] = e.retry
        self.send_json(e.status, out, extra, head)

    def cookie(self, token, max_age):
        parts = ["%s=%s" % (COOKIE, token), "Path=/", "HttpOnly", "SameSite=Strict", "Max-Age=%d" % max_age]
        if self.is_secure():
            parts.append("Secure")
        return ("Set-Cookie", "; ".join(parts))

    def session_reply(self, status, acc, node, **more):
        ttl = conf_int("SESSION_HOURS", 1, 24 * 90) * 3600
        out = {"ok": True, "account": public(acc, node)}
        out.update(more)
        self.send_json(status, out, [self.cookie(make_token(acc["user"], acc["pass"], ttl, node), ttl)])

    # --- sesion actual
    def session_account(self):
        raw = self.headers.get("Cookie") or ""
        try:
            ck = SimpleCookie()
            ck.load(raw)
        except CookieError:
            return None
        m = ck.get(COOKIE)
        data = read_token(m.value) if m else None
        if not data:
            return None
        try:
            res = backend(data["n"], {"op": "info", "user": data["u"]})
        except ApiError as e:
            if e.code == "bad_server":          # esa VPS ya no esta conectada: la sesion no sirve
                return None
            raise
        if res.get("ok"):
            if hmac.compare_digest(fingerprint(res["user"], res["pass"]), data["pf"]):
                res["node"] = data["n"]
                return res
            return None
        if res.get("error") in ("not_found", "bad_user"):
            return None
        raise from_helper(res)

    # --- entrada
    def do_GET(self):
        self.dispatch("GET")

    def do_HEAD(self):
        self.dispatch("HEAD")

    def do_POST(self):
        self.dispatch("POST")

    def do_PUT(self):
        self.dispatch("OTHER")

    do_DELETE = do_PATCH = do_OPTIONS = do_PUT

    def dispatch(self, method):
        try:
            path = urlsplit(self.path).path
            if method == "OTHER":
                raise ApiError("method")
            if method == "POST":
                self.handle_post(path)
            else:
                self.handle_get(path, method == "HEAD")
        except ApiError as e:
            self.drain()
            self.fail(e, head=(method == "HEAD"))
        except (ConnectionError, socket.timeout, ssl.SSLError):
            self.close_connection = True
        except Exception:
            log(traceback.format_exc())
            try:
                self.fail(ApiError("internal"))
            except Exception:
                self.close_connection = True

    def handle_get(self, path, head):
        if path in STATIC:
            name, ctype, cache = STATIC[path]
            try:
                with open(os.path.join(STATIC_DIR, name), "rb") as f:
                    body = f.read()
            except OSError:
                raise ApiError("page")
            return self._send(200, body, ctype, head=head, cache=cache)
        if path == "/healthz":
            return self._send(200, b"ok\n", "text/plain; charset=utf-8", head=head)
        if path == "/api/config":
            return self.send_json(200, {
                "ok": True, "site": CONF["SITE_NAME"], "needs_code": bool(CONF["REG_CODE"]),
                "allow_choose": CONF["ALLOW_CHOOSE"] == "1",
                "default_days": conf_int("DEFAULT_DAYS", 1, conf_int("MAX_DAYS", 1, 3650)),
                "default_limit": conf_int("DEFAULT_LIMIT", 1, 999),
                "max_days": conf_int("MAX_DAYS", 1, 3650),
                "servers": [{"id": i, "name": n, "online": o} for i, n, o in servers()],
            }, head=head)
        if path == "/api/me":
            acc = self.session_account()
            if acc is None:
                raise ApiError("no_session")
            return self.send_json(200, {"ok": True, "account": public(acc, acc["node"])}, head=head)
        raise ApiError("page")

    ROUTES = {"/api/create": "api_create", "/api/login": "api_login", "/api/logout": "api_logout",
              "/api/password": "api_password", "/api/username": "api_username"}
    NODE_ROUTES = {"/node/register": "node_register", "/node/poll": "node_poll", "/node/result": "node_result"}

    def handle_post(self, path):
        name = self.NODE_ROUTES.get(path)
        if name is not None:
            if CONF["NODES"] != "1":
                raise ApiError("page")
            return getattr(self, name)(self.read_json(8192))
        name = self.ROUTES.get(path)
        if name is None:
            raise ApiError("page")
        self.check_origin()
        getattr(self, name)(self.read_json())

    def check_origin(self):
        origin = self.headers.get("Origin")
        if origin is None:
            return
        host = (self.headers.get("Host") or "").lower()
        try:
            same = urlsplit(origin).netloc.lower() == host and origin != "null"
        except ValueError:
            same = False
        if not same:
            raise ApiError("origin")

    def read_json(self, limit=4096):
        ctype = (self.headers.get("Content-Type") or "").split(";")[0].strip().lower()
        if ctype != "application/json":
            raise ApiError("ctype")
        try:
            n = int(self.headers.get("Content-Length") or "-1")
        except ValueError:
            n = -1
        if n < 0:
            raise ApiError("length")
        if n > limit:
            raise ApiError("big")
        try:
            raw = self.rfile.read(n)
            self._body_read = True
            obj = json.loads(raw.decode("utf-8"))
        except (ValueError, UnicodeDecodeError):
            raise ApiError("bad_request")
        if not isinstance(obj, dict):
            raise ApiError("bad_request")
        return obj

    # --- acciones
    def api_create(self, b):
        ip = self.get_ip()
        w = max(CREATE_WIN.wait(ip), FAIL_IP.wait(ip))
        if w:
            raise ApiError("rate", retry=w)
        CREATE_WIN.add(ip)
        if CONF["REG_CODE"]:
            code = sget(b, "code", 128)
            if not hmac.compare_digest(code.encode("utf-8"), CONF["REG_CODE"].encode("utf-8")):
                FAIL_IP.add(ip)
                raise ApiError("code")
        node = self.pick_server(b)
        user = sget(b, "user", 64).strip().lower()
        pw = sget(b, "pass", 128)
        auto_user = (user == "")
        if CONF["ALLOW_CHOOSE"] == "1":
            max_days = conf_int("MAX_DAYS", 1, 3650)
            days = to_int(b.get("days"), conf_int("DEFAULT_DAYS", 1, max_days), 1, max_days, "bad_days")
            limit = to_int(b.get("limit"), conf_int("DEFAULT_LIMIT", 1, 999), 1, 999, "bad_limit")
        else:
            days = conf_int("DEFAULT_DAYS", 1, 3650)
            limit = conf_int("DEFAULT_LIMIT", 1, 999)
        generated_pass = (pw == "")
        if generated_pass:
            pw = gen_password()
        if not auto_user and not NAME_RE.fullmatch(user):
            raise ApiError("bad_user")
        if not PASS_RE.fullmatch(pw):
            raise ApiError("bad_pass")
        if not auto_user and name_taken(user, node):
            raise ApiError("exists")
        res = {}
        for _ in range(8 if auto_user else 1):
            if auto_user:
                user = gen_username()
                if name_taken(user, node):
                    continue
            res = backend(node, {"op": "create", "user": user, "pass": pw, "days": days, "limit": limit})
            if res.get("ok") or res.get("error") != "exists" or not auto_user:
                break
        if not res.get("ok"):
            raise from_helper(res)
        USERS.set(res["user"], node)
        self.session_reply(200, res, node, created=True, generated_user=auto_user, generated_pass=generated_pass)

    def pick_server(self, b):
        """Servidor elegido en el formulario (o el primero conectado). Falla si no existe o esta desconectado."""
        sid = sget(b, "server", 16)
        if sid == "":
            for i, _, online in servers():
                if online:
                    return i
            raise ApiError("node_offline")
        if sid != LOCAL and not (NODE_ID_RE.fullmatch(sid) and REG.get(sid) is not None):
            raise ApiError("bad_server")
        if not node_online(sid):
            raise ApiError("node_offline")
        return sid


    def api_login(self, b):
        ip = self.get_ip()
        user = sget(b, "user", 64).strip().lower()
        pw = sget(b, "pass", 128)
        w = max(FAIL_IP.wait(ip), FAIL_USER.wait(user))
        if w:
            raise ApiError("rate", retry=w)
        try:
            node, res = login_any(user, pw)
        except ApiError as e:
            if e.code == "bad_login":
                FAIL_IP.add(ip)
                FAIL_USER.add(user)
                time.sleep(0.4)
            raise
        FAIL_USER.reset(user)
        self.session_reply(200, res, node)

    def api_logout(self, b):
        self.send_json(200, {"ok": True}, [("Set-Cookie", "%s=; Path=/; HttpOnly; SameSite=Strict; Max-Age=0" % COOKIE)])

    def api_password(self, b):
        acc = self.session_account()
        if acc is None:
            raise ApiError("no_session")
        pw = sget(b, "new_pass", 128)
        generated = (pw == "")
        if generated:
            pw = gen_password()
        if not PASS_RE.fullmatch(pw):
            raise ApiError("bad_pass")
        res = backend(acc["node"], {"op": "passwd", "user": acc["user"], "pass": pw})
        if not res.get("ok"):
            raise from_helper(res)
        self.session_reply(200, res, acc["node"], generated_pass=generated)

    def api_username(self, b):
        acc = self.session_account()
        if acc is None:
            raise ApiError("no_session")
        new = sget(b, "new_user", 64).strip().lower()
        if not NAME_RE.fullmatch(new):
            raise ApiError("bad_user")
        if new != acc["user"] and name_taken(new, acc["node"]):
            raise ApiError("exists")
        res = backend(acc["node"], {"op": "rename", "user": acc["user"], "new": new})
        if not res.get("ok"):
            raise from_helper(res)
        USERS.delete(acc["user"])
        USERS.set(res["user"], acc["node"])
        self.session_reply(200, res, acc["node"])


    # --- VPS conectadas (no son para navegadores: llevan el codigo o el token en el cuerpo / cabecera)
    def node_auth(self):
        ip = self.get_ip()
        w = NODE_FAIL.wait(ip)
        if w:
            raise ApiError("rate", retry=w)
        h = self.headers.get("Authorization") or ""
        nid = REG.auth(h[7:].strip()) if h[:7].lower() == "bearer " else None
        if nid is None:
            NODE_FAIL.add(ip)
            raise ApiError("node_auth")
        return nid

    def node_register(self, b):
        ip = self.get_ip()
        w = NODE_FAIL.wait(ip)
        if w:
            raise ApiError("rate", retry=w)
        code = sget(b, "code", 64)
        got = REG.enroll(code, sget(b, "name", 80), ip, clean_ver(b.get("ver")), [local_name()]) if code else None
        if got is None:
            NODE_FAIL.add(ip)
            raise ApiError("node_code")
        nid, token, name = got
        REG.touch(nid, ip, clean_ver(b.get("ver")))
        log("VPS conectada: %s (%s) desde %s" % (name, nid, ip))
        self.send_json(200, {"ok": True, "id": nid, "token": token, "name": name})

    def node_poll(self, b):
        nid = self.node_auth()
        wait = min(to_int(b.get("wait"), POLL_SECS, 1, 60, "bad_request"), POLL_SECS)
        ip, ver = self.get_ip(), clean_ver(b.get("ver"))
        REG.touch(nid, ip, ver)
        HUB.enter(nid)
        try:
            job = HUB.poll(nid, wait)
        finally:
            HUB.leave(nid)
        REG.touch(nid, ip, ver)
        if job is None:
            return self.send_json(200, {"ok": True, "job": None})
        try:
            self.send_json(200, {"ok": True, "job": {"id": job.id, "op": job.op, "req": job.req}})
        except BaseException:
            HUB.requeue(job)
            raise

    def node_result(self, b):
        nid = self.node_auth()
        jid = sget(b, "id", 32)
        res = b.get("res")          # cualquier cosa: clean_res() se encarga de lo que no sea una respuesta valida
        REG.touch(nid, self.get_ip(), clean_ver(b.get("ver")))
        self.send_json(200, {"ok": True, "used": HUB.finish(nid, jid, res)})


class Server(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 64

    def __init__(self, addr, handler):
        if ":" in addr[0]:
            self.address_family = socket.AF_INET6
        ThreadingHTTPServer.__init__(self, addr, handler)

    def server_bind(self):
        if self.address_family == socket.AF_INET6:
            try:
                self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
            except OSError:
                pass
        ThreadingHTTPServer.server_bind(self)

    def process_request(self, request, client_address):
        if not SLOTS.acquire(blocking=False):       # demasiadas conexiones a la vez: se corta la nueva
            self.shutdown_request(request)
            return
        try:
            ThreadingHTTPServer.process_request(self, request, client_address)
        except BaseException:
            SLOTS.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            ThreadingHTTPServer.process_request_thread(self, request, client_address)
        finally:
            SLOTS.release()

    def handle_error(self, request, client_address):
        exc = sys.exc_info()[1]
        if isinstance(exc, (OSError, ssl.SSLError, ConnectionError)):
            log("%s conexion terminada: %s" % (client_address[0], exc))
        else:
            log(traceback.format_exc())


def main():
    global CONF, SECRET, TLS_CTX
    CONF = load_conf(CONF_FILE)
    if not re.fullmatch(r"[a-z_][a-z0-9_-]{0,20}", CONF["USER_PREFIX"]):
        CONF["USER_PREFIX"] = "vpn"
    CREATE_WIN.limit = conf_int("CREATE_PER_HOUR", 0, 100000)
    SECRET = load_secret()
    USERS.load()
    try:
        TLS_CTX = make_tls()
    except (OSError, ssl.SSLError) as e:
        log("aviso: no se pudo cargar el certificado, solo HTTP (%s)" % e)
        TLS_CTX = None
    port = conf_int("PORT", 1, 65535)
    srv = Server((CONF["BIND"], port), Handler)
    log("VPS WEB %s en %s:%d (%s)" % (VERSION, CONF["BIND"], port, "HTTP y HTTPS" if TLS_CTX else "solo HTTP"))
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


# ------------------------------------------------------------------ administracion (la usa el panel, como root)
def drop_privileges():
    """Si lo ejecuta root, pasa al usuario del servicio: asi los archivos de estado siempre quedan suyos."""
    if os.geteuid() != 0:
        return
    try:
        info = pwd.getpwnam(SVC_USER)
    except KeyError:
        return
    os.setgroups([])
    os.setgid(info.pw_gid)
    os.setuid(info.pw_uid)
    os.umask(0o077)


def cert_fingerprint():
    """Huella (32 caracteres hex) del certificado de esta pagina: las VPS que se conectan la comprueban."""
    with open(CONF["TLS_CERT"], "r", encoding="ascii", errors="replace") as f:
        pem = f.read()
    m = re.search(r"-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----", pem, re.S)
    if not m:
        raise ValueError("el certificado no tiene el formato esperado")
    return hashlib.sha256(ssl.PEM_cert_to_DER_cert(m.group(0))).hexdigest()[:32]


def make_code(addr, port, fp, secret):
    """Codigo de conexion: VW1.<base64(direccion|puerto|huella|secreto)>.<4 hex de control>."""
    payload = "%s|%d|%s|%s" % (addr, port, fp, secret)
    return "VW1.%s.%s" % (b64e(payload.encode("ascii")), sha(payload)[:4])


def admin_opt(args, name, default=None):
    for i, a in enumerate(args):
        if a == name and i + 1 < len(args):
            return args[i + 1]
        if a.startswith(name + "="):
            return a[len(name) + 1:]
    return default


def admin_find(ref):
    """Un id (n1234abcd) o un nombre -> id."""
    nodes = REG.nodes()
    for nid, n in nodes:
        if nid == ref:
            return nid
    for nid, n in nodes:
        if clean_name(n.get("name"), "").lower() == str(ref).strip().lower():
            return nid
    return None


def admin(argv):
    """server.py admin <orden>. Escribe resultados simples (CLAVE=valor o lineas con |) y devuelve 0 si salio bien."""
    global CONF
    drop_privileges()
    CONF = load_conf(CONF_FILE)
    reserved = [local_name()]
    cmd, args = (argv[0] if argv else ""), argv[1:]
    try:
        if cmd == "code":
            addr = admin_opt(args, "--addr", "")
            if not re.fullmatch(r"[A-Za-z0-9.:_-]{1,253}", addr or ""):
                sys.stderr.write("falta --addr con la direccion de esta VPS (IP o dominio)\n")
                return 2
            try:
                hours = float(admin_opt(args, "--hours", CODE_HOURS))
            except ValueError:
                hours = CODE_HOURS
            hours = max(0.1, min(24 * 30, hours))
            fp = cert_fingerprint()
            secret, exp = REG.new_code(hours)
            print("CODE=" + make_code(addr, conf_int("PORT", 1, 65535), fp, secret))
            print("EXP=%d" % exp)
            return 0
        if cmd == "nodes":
            now = time.time()
            for nid, n in REG.nodes():
                online = 1 if now - num(n.get("seen")) < 150 else 0
                print("%s|%s|%d|%d|%d|%s|%s" % (nid, clean_name(n.get("name"), "Servidor"), online, int(num(n.get("seen"))),
                                                int(num(n.get("added"))), clean_ip(n.get("ip")), clean_ver(n.get("ver"))))
            return 0
        if cmd == "remove":
            nid = admin_find(args[0]) if args else None
            if nid is None or not REG.remove(nid):
                sys.stderr.write("no existe esa VPS\n")
                return 1
            print("OK")
            return 0
        if cmd == "rename":
            nid = admin_find(args[0]) if len(args) >= 2 else None
            if nid is None:
                sys.stderr.write("no existe esa VPS\n")
                return 1
            name = clean_name(" ".join(args[1:]), "")
            if not name:
                sys.stderr.write("nombre no valido\n")
                return 2
            print("NAME=" + str(REG.rename(nid, name, reserved)))
            return 0
        if cmd == "codes":
            pend = REG.pending_codes()
            print("COUNT=%d" % len(pend))
            print("NEXT_EXP=%d" % (pend[0] if pend else 0))
            return 0
        if cmd == "reset-codes":
            REG.drop_codes()
            print("OK")
            return 0
        if cmd == "fp":
            print("FP=" + cert_fingerprint())
            return 0
    except (OSError, ValueError) as e:
        sys.stderr.write("error: %s\n" % e)
        return 1
    sys.stderr.write("uso: server.py admin code --addr IP [--hours N] | nodes | remove ID | rename ID NOMBRE | "
                     "codes | reset-codes | fp\n")
    return 2


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "admin":
        sys.exit(admin(sys.argv[2:]))
    main()
__VPSWEB_FILE_SERVER_PY__
  sed -i "1s|^#!.*|#!$WEB_PY|" "$WEB_OPT/server.py"
  web_write_helper || return 1
  web_put "$WEB_FWTOOL" 755 root:root <<'__VPSWEB_FILE_FW__' || return 1
#!/bin/bash
# vpsweb-fw - abre (o con --remove cierra) el puerto de la página web en el firewall del VPS.
# Lo ejecuta el servicio antes de arrancar. Nunca falla: si no hay firewall o no se puede, sigue.
# Las reglas se marcan con el comentario "vpsweb" para no mezclarse con las de VPS PANEL
# (que reescribe las suyas desde cero cada vez).
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export LC_ALL=C
CONF=/etc/vpsweb/vpsweb.conf
LAST=/etc/vpsweb/fw.last
TAG=vpsweb

remove=0
[ "${1:-}" = "--remove" ] && remove=1

port=$(sed -n 's/^PORT=//p' "$CONF" 2>/dev/null | head -n 1 | tr -cd '0-9')
[ -n "$port" ] || port=8443
last=$(tr -cd '0-9' 2>/dev/null < "$LAST")      # (2>/dev/null va antes: si el archivo no existe, el aviso es del shell)

# --- iptables / ip6tables
for bin in iptables ip6tables; do
  command -v "$bin" >/dev/null 2>&1 || continue
  # -w: espera si otro programa (VPS PANEL) está usando iptables en ese momento
  W=""
  "$bin" -w -S INPUT >/dev/null 2>&1 && W="-w"
  # shellcheck disable=SC2086
  "$bin" $W -S INPUT >/dev/null 2>&1 || continue
  # quita las reglas anteriores de esta página (por si cambió el puerto) y pone la nueva primero
  # shellcheck disable=SC2086
  "$bin" $W -S INPUT 2>/dev/null | grep -E -- "--comment \"?$TAG\"? " | while read -r rule; do
    # shellcheck disable=SC2086
    "$bin" $W ${rule/#-A/-D} >/dev/null 2>&1
  done
  if [ "$remove" = 0 ]; then
    # shellcheck disable=SC2086
    "$bin" $W -I INPUT 1 -p tcp --dport "$port" -m comment --comment "$TAG" -j ACCEPT >/dev/null 2>&1
  fi
done

# --- ufw
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q '^Status: active'; then
  if [ -n "$last" ] && { [ "$remove" = 1 ] || [ "$last" != "$port" ]; }; then
    ufw delete allow "$last/tcp" >/dev/null 2>&1
  fi
  if [ "$remove" = 0 ]; then
    ufw allow "$port/tcp" comment "$TAG" >/dev/null 2>&1 || ufw allow "$port/tcp" >/dev/null 2>&1
  fi
fi

# --- firewalld
if command -v firewall-cmd >/dev/null 2>&1 && [ "$(firewall-cmd --state 2>/dev/null)" = running ]; then
  if [ -n "$last" ] && { [ "$remove" = 1 ] || [ "$last" != "$port" ]; }; then
    firewall-cmd --permanent --remove-port="$last/tcp" >/dev/null 2>&1
    firewall-cmd --remove-port="$last/tcp" >/dev/null 2>&1
  fi
  if [ "$remove" = 0 ]; then
    firewall-cmd --permanent --add-port="$port/tcp" >/dev/null 2>&1
    firewall-cmd --add-port="$port/tcp" >/dev/null 2>&1
  fi
fi

if [ "$remove" = 1 ]; then
  rm -f "$LAST"
else
  { echo "$port" > "$LAST"; } 2>/dev/null
fi
exit 0
__VPSWEB_FILE_FW__
  web_put "$WEB_OPT/static/index.html" 644 root:root <<'__VPSWEB_FILE_INDEX_HTML__' || return 1
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="color-scheme" content="light">
<meta name="theme-color" content="#E8EEF2">
<title>Cuenta VPN</title>
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="preload" href="/fonts/b612-mono-700.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="/fonts/b612-400.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/app.css">
<script src="/app.js" defer></script>
</head>
<body>
<div class="page">

  <header class="top">
    <h1 class="brand" id="brand">Cuenta VPN</h1>
    <button class="link" id="btn-logout" type="button" hidden>Salir</button>
  </header>

  <main id="main">
    <noscript><p class="msg">Activa JavaScript en tu navegador para crear tu cuenta o ver tus datos.</p></noscript>

    <section class="offline" id="offline" hidden>
      <p class="msg" id="offline-msg" role="alert"></p>
      <button class="btn btn-line" id="btn-retry" type="button">Reintentar</button>
    </section>

    <section class="pass is-empty" id="pass" aria-label="Datos de tu cuenta" tabindex="-1" hidden>
      <dl class="pass-body">
        <div class="field">
          <dt class="field-label">Usuario</dt>
          <dd class="field-row">
            <span class="value" id="v-user">se crea al instante</span>
            <button class="chip" id="b-copy-user" type="button" aria-label="Copiar usuario" hidden>Copiar</button>
          </dd>
        </div>
        <div class="field">
          <dt class="field-label">Contraseña</dt>
          <dd class="field-row">
            <span class="value" id="v-pass"></span>
            <button class="chip" id="b-reveal" type="button" aria-controls="v-pass" hidden>Ver</button>
            <button class="chip" id="b-copy-pass" type="button" aria-label="Copiar contraseña" hidden>Copiar</button>
          </dd>
        </div>
        <div class="field" id="f-server" hidden>
          <dt class="field-label">Servidor</dt>
          <dd class="field-row">
            <span class="value value-plain" id="v-server"></span>
          </dd>
        </div>
      </dl>
      <div class="perf" aria-hidden="true"></div>
      <div class="pass-stub">
        <p class="stub-label" id="s-label">Duración</p>
        <p class="stub-date" id="s-date">30 días</p>
        <p class="stub-time" id="s-time" hidden></p>
        <div class="gauge" id="gauge" aria-hidden="true"></div>
        <p class="stub-left" id="s-left"></p>
      </div>
    </section>

    <section class="guest" id="guest" hidden>
      <div class="tabs" role="tablist" aria-label="Elige una opción">
        <button class="tab" id="tab-create" type="button" role="tab" aria-selected="true" aria-controls="panel-create">Crear cuenta</button>
        <button class="tab" id="tab-login" type="button" role="tab" aria-selected="false" aria-controls="panel-login" tabindex="-1">Ingresar</button>
      </div>

      <div class="panel" id="panel-create" role="tabpanel" aria-labelledby="tab-create">
        <form id="form-create" novalidate>
          <div class="block" id="code-block" hidden>
            <label class="label" for="in-code">Código de acceso</label>
            <input class="input" id="in-code" name="code" type="password" maxlength="128" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false">
          </div>

          <fieldset class="servers" id="servers-block" hidden>
            <legend class="label">Servidor</legend>
            <div class="server-list" id="server-list"></div>
          </fieldset>

          <details class="opts" id="opts">
            <summary class="opts-sum" id="opts-sum">Elegir usuario, contraseña y duración</summary>
            <div class="opts-body">
              <div class="block">
                <label class="label" for="in-user">Usuario</label>
                <input class="input input-mono" id="in-user" name="user" type="text" maxlength="31" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" aria-describedby="h-user">
                <p class="hint" id="h-user">Opcional. De 3 a 31 caracteres: minúsculas, números, - y _.</p>
              </div>
              <div class="block">
                <label class="label" for="in-pass">Contraseña</label>
                <input class="input input-mono" id="in-pass" name="pass" type="text" maxlength="64" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" aria-describedby="h-pass">
                <p class="hint" id="h-pass">Opcional. De 4 a 64 caracteres, sin espacios.</p>
              </div>
              <div class="pair" id="choose-block">
                <div class="block">
                  <label class="label" for="in-days">Días</label>
                  <input class="input" id="in-days" name="days" type="number" inputmode="numeric" min="1" max="3650" step="1" aria-describedby="h-days">
                  <p class="hint" id="h-days">De 1 a 3650.</p>
                </div>
                <div class="block">
                  <label class="label" for="in-limit">Conexiones</label>
                  <input class="input" id="in-limit" name="limit" type="number" inputmode="numeric" min="1" max="999" step="1" aria-describedby="h-limit">
                  <p class="hint" id="h-limit">A la vez, de 1 a 999.</p>
                </div>
              </div>
            </div>
          </details>

          <p class="msg" id="msg-create" role="alert" hidden></p>
          <button class="btn btn-signal" id="btn-create" type="submit">Crear mi cuenta</button>
          <p class="fine">Se genera un usuario y una contraseña. Después puedes cambiarlos aquí.</p>
        </form>
      </div>

      <div class="panel" id="panel-login" role="tabpanel" aria-labelledby="tab-login" hidden>
        <form id="form-login" novalidate>
          <div class="block">
            <label class="label" for="in-login-user">Usuario</label>
            <input class="input input-mono" id="in-login-user" name="username" type="text" maxlength="64" autocomplete="username" autocapitalize="none" autocorrect="off" spellcheck="false">
          </div>
          <div class="block">
            <label class="label" for="in-login-pass">Contraseña</label>
            <div class="pw">
              <input class="input input-mono" id="in-login-pass" name="password" type="password" maxlength="128" autocomplete="current-password" autocapitalize="none" autocorrect="off" spellcheck="false">
              <button class="pw-toggle" id="b-login-reveal" type="button" aria-controls="in-login-pass">Ver</button>
            </div>
          </div>
          <p class="msg" id="msg-login" role="alert" hidden></p>
          <button class="btn btn-signal" id="btn-login" type="submit">Ingresar</button>
        </form>
      </div>
    </section>

    <section class="tools" id="tools" hidden aria-label="Cambiar datos">
      <p class="notice" id="notice" role="status" hidden></p>

      <form class="tool" id="form-user" novalidate>
        <h2 class="tool-title">Cambiar usuario</h2>
        <label class="label" for="new-user">Nuevo usuario</label>
        <input class="input input-mono" id="new-user" name="new_user" type="text" maxlength="31" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" aria-describedby="h-new-user">
        <p class="hint" id="h-new-user">De 3 a 31 caracteres: minúsculas, números, - y _.</p>
        <p class="msg" id="msg-user" role="alert" hidden></p>
        <button class="btn btn-ink" id="btn-user" type="submit">Guardar usuario</button>
      </form>

      <form class="tool" id="form-pass" novalidate>
        <h2 class="tool-title">Cambiar contraseña</h2>
        <label class="label" for="new-pass">Nueva contraseña</label>
        <input class="input input-mono" id="new-pass" name="new_pass" type="text" maxlength="64" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" aria-describedby="h-new-pass">
        <p class="hint" id="h-new-pass">De 4 a 64 caracteres, sin espacios. Con Generar se crea una al azar.</p>
        <p class="msg" id="msg-pass" role="alert" hidden></p>
        <div class="btn-row">
          <button class="btn btn-line" id="btn-gen" type="button">Generar</button>
          <button class="btn btn-ink" id="btn-pass" type="submit">Guardar contraseña</button>
        </div>
      </form>
    </section>
  </main>

</div>

<div class="toast" id="toast" role="status" aria-live="polite"></div>
<div class="sr-only" id="live" role="status" aria-live="polite"></div>
</body>
</html>
__VPSWEB_FILE_INDEX_HTML__
  web_put "$WEB_OPT/static/app.css" 644 root:root <<'__VPSWEB_FILE_APP_CSS__' || return 1
/* Cuenta VPN: un pase de acceso.
   Tipografía B612 y B612 Mono (diseñadas para pantallas de cabina: 0/O y 1/l/I se distinguen). Licencia OFL en /fonts. */

@font-face { font-family: "B612"; font-style: normal; font-weight: 400; font-display: swap; src: url("/fonts/b612-400.woff2") format("woff2"); }
@font-face { font-family: "B612"; font-style: normal; font-weight: 700; font-display: swap; src: url("/fonts/b612-700.woff2") format("woff2"); }
@font-face { font-family: "B612 Mono"; font-style: normal; font-weight: 400; font-display: swap; src: url("/fonts/b612-mono-400.woff2") format("woff2"); }
@font-face { font-family: "B612 Mono"; font-style: normal; font-weight: 700; font-display: swap; src: url("/fonts/b612-mono-700.woff2") format("woff2"); }

:root {
  --hielo: #E8EEF2;    /* fondo de la página */
  --tinta: #0D2B45;    /* texto y botones oscuros */
  --cabina: #123A5C;   /* cuerpo del pase */
  --senal: #FF8A1F;    /* talón del pase y acción principal */
  --niebla: #4A6073;   /* texto secundario */
  --papel: #F4F8FB;    /* texto sobre el pase */
  --linea: #9DB1C0;    /* borde de los campos */
  --error: #B3261E;

  --font: "B612", ui-sans-serif, system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
  --mono: "B612 Mono", ui-monospace, "SF Mono", SFMono-Regular, Menlo, Consolas, "Liberation Mono", monospace;

  --r-pass: 20px;
  --r-ctl: 12px;
  --r-chip: 9px;
  --notch: 12px;
}

[hidden] { display: none !important; }
*, *::before, *::after { box-sizing: border-box; }

html {
  -webkit-text-size-adjust: 100%;
  text-size-adjust: 100%;
  background: var(--hielo);
}

body {
  margin: 0;
  min-height: 100vh;
  background: var(--hielo);
  color: var(--tinta);
  font: 400 1rem/1.5 var(--font);
  -webkit-font-smoothing: antialiased;
  -webkit-tap-highlight-color: rgba(13, 43, 69, .12);
}

button, input { font: inherit; color: inherit; }

.sr-only {
  position: absolute;
  width: 1px;
  height: 1px;
  margin: -1px;
  padding: 0;
  overflow: hidden;
  clip: rect(0 0 0 0);
  white-space: nowrap;
  border: 0;
}

/* ---------- estructura ---------- */

.page {
  width: calc(100% - 2.5rem);
  max-width: 28rem;
  margin: 0 auto;
  padding: 1.25rem 0 3rem;
  padding-top: max(1.25rem, env(safe-area-inset-top));
  padding-bottom: max(3rem, env(safe-area-inset-bottom));
}

.top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  min-height: 2.75rem;
  margin-bottom: 1.25rem;
}

.brand {
  margin: 0;
  font-size: 1.125rem;
  line-height: 1.2;
  font-weight: 700;
}

.link {
  min-height: 2.75rem;
  margin-right: -.5rem;
  padding: 0 .5rem;
  border: 0;
  background: none;
  font-size: .9375rem;
  font-weight: 700;
  text-decoration: underline;
  text-underline-offset: .22em;
  cursor: pointer;
}

/* ---------- el pase ---------- */

.pass { position: relative; margin: 0 0 1.75rem; color: var(--papel); }
.pass:focus { outline: none; }

.pass-body {
  margin: 0;
  padding: 1.25rem 1.25rem 1.5rem;
  background: var(--cabina);
  border-radius: var(--r-pass) var(--r-pass) 0 0;
}

.field { margin: 0; }
.field + .field { margin-top: 1.125rem; }

.field-label {
  margin: 0 0 .25rem;
  font-size: .875rem;
  line-height: 1.3;
  color: #AFC6DA;
}

.field-row { display: flex; align-items: center; margin: 0; }
.field-row > * + * { margin-left: .5rem; }

.value {
  flex: 1 1 auto;
  min-width: 0;
  font-family: var(--mono);
  font-weight: 700;
  font-size: 1.1875rem;
  font-size: clamp(1.1875rem, 5.6vw, 1.5rem);
  line-height: 1.3;
  letter-spacing: .02em;
  overflow-wrap: anywhere;
  word-break: break-all;
  -webkit-user-select: all;
  user-select: all;
}

.chip {
  flex: none;
  min-width: 4.25rem;
  min-height: 2.5rem;
  padding: 0 .75rem;
  border: 0;
  border-radius: var(--r-chip);
  background: rgba(244, 248, 251, .15);
  color: var(--papel);
  font-size: .875rem;
  font-weight: 700;
  line-height: 1;
  cursor: pointer;
}
.chip:hover { background: rgba(244, 248, 251, .26); }
.chip:active { transform: translateY(1px); }
.chip:focus { outline: 3px solid var(--papel); outline-offset: 2px; }
.chip:focus:not(:focus-visible) { outline: none; }

/* línea de perforación: agujeros entre el cuerpo y el talón */
.perf {
  position: relative;
  z-index: 1;
  height: 4px;
  margin: -2px calc(var(--notch) + .5rem);
  pointer-events: none;
  background: radial-gradient(circle at 50% 50%, var(--hielo) 0, var(--hielo) 1.5px, transparent 2px) 0 0 / 10px 4px repeat-x;
}

.pass-stub {
  position: relative;
  padding: 1.25rem 1.25rem 1.375rem;
  background: var(--senal);
  color: var(--tinta);
  border-radius: 0 0 var(--r-pass) var(--r-pass);
}

/* muescas laterales */
.pass-stub::before,
.pass-stub::after {
  content: "";
  position: absolute;
  top: calc(var(--notch) * -1);
  width: calc(var(--notch) * 2);
  height: calc(var(--notch) * 2);
  border-radius: 50%;
  background: var(--hielo);
}
.pass-stub::before { left: calc(var(--notch) * -1); }
.pass-stub::after { right: calc(var(--notch) * -1); }

.stub-label { margin: 0; font-size: .875rem; line-height: 1.3; font-weight: 700; }

.stub-date {
  margin: .125rem 0 0;
  font-size: 1.1875rem;
  font-size: clamp(1.1875rem, 5.6vw, 1.375rem);
  line-height: 1.25;
  font-weight: 700;
  text-wrap: balance;
}

.stub-time { margin: .125rem 0 0; font-size: .9375rem; line-height: 1.35; }

.gauge {
  display: grid;
  grid-template-columns: repeat(30, 1fr);
  grid-gap: 3px;
  gap: 3px;
  margin: 1rem 0 .75rem;
}
.gauge i {
  display: block;
  height: 1.125rem;
  border-radius: 2px;
  background: rgba(13, 43, 69, .2);
  transform-origin: 50% 100%;
}
.gauge i.on { background: var(--tinta); }

.stub-left { margin: 0; font-size: 1rem; line-height: 1.35; font-weight: 700; }

/* el nombre del servidor va en letra normal: no es un dato que se copie */
.value-plain {
  font-family: var(--font);
  font-size: 1.0625rem;
  font-size: clamp(1.0625rem, 4.8vw, 1.25rem);
  letter-spacing: 0;
  word-break: normal;
}

/* pase vacío: vista previa antes de crear la cuenta */
.pass.is-empty .pass-body { background: rgba(18, 58, 92, .09); color: var(--tinta); }
.pass.is-empty .field-label { color: var(--niebla); }
.pass.is-empty .value {
  font-weight: 400;
  font-size: 1.0625rem;
  color: rgba(13, 43, 69, .6);
  -webkit-user-select: none;
  user-select: none;
}
.pass.is-empty .value-plain { font-family: var(--font); }
.pass.is-empty .pass-stub { background: rgba(255, 138, 31, .3); }
.pass.is-empty .gauge i { background: rgba(13, 43, 69, .1); }
.pass.is-empty .gauge i.on { background: rgba(13, 43, 69, .26); }
.pass.is-empty .stub-left { font-weight: 400; }

/* pase vencido */
.pass.is-expired .pass-stub { background: #C3CFD9; }

/* único movimiento de la página: el medidor se llena al mostrar el pase */
@media (prefers-reduced-motion: no-preference) {
  .pass.is-fresh .gauge i.on {
    animation: tick .34s cubic-bezier(.2, .8, .2, 1) both;
    animation-delay: calc(var(--i, 0) * 14ms);
  }
}
@keyframes tick {
  from { transform: scaleY(.15); opacity: 0; }
  to { transform: none; opacity: 1; }
}

/* ---------- formularios ---------- */

.tabs {
  display: grid;
  grid-template-columns: 1fr 1fr;
  grid-gap: .25rem;
  gap: .25rem;
  margin: 0 0 1.375rem;
  padding: .25rem;
  border-radius: var(--r-ctl);
  background: rgba(13, 43, 69, .09);
}
.tab {
  min-height: 2.75rem;
  border: 0;
  border-radius: 9px;
  background: transparent;
  color: var(--tinta);
  font-size: .9375rem;
  font-weight: 700;
  line-height: 1.1;
  cursor: pointer;
}
.tab[aria-selected="true"] { background: var(--tinta); color: var(--papel); }
.tab:focus { outline: 3px solid var(--tinta); outline-offset: 2px; }
.tab:focus:not(:focus-visible) { outline: none; }

.block { margin: 0 0 1.125rem; }
.pair { display: grid; grid-template-columns: 1fr 1fr; grid-gap: .875rem; gap: .875rem; }
.pair .block { margin-bottom: 1.125rem; min-width: 0; }

.label { display: block; margin: 0 0 .375rem; font-size: .9375rem; line-height: 1.3; font-weight: 700; }

.input {
  display: block;
  width: 100%;
  min-height: 3.25rem;
  padding: .5rem .875rem;
  border: 2px solid var(--linea);
  border-radius: var(--r-ctl);
  background: #fff;
  color: var(--tinta);
  font-size: 1rem;
  line-height: 1.4;
  -webkit-appearance: none;
  appearance: none;
}
.input-mono { font-family: var(--mono); font-size: 1.0625rem; letter-spacing: .02em; }
.input::placeholder { color: #6B7F90; opacity: 1; }
.input:focus { outline: 3px solid var(--tinta); outline-offset: 1px; border-color: var(--tinta); }
.input[aria-invalid="true"] { border-color: var(--error); }
.input[aria-invalid="true"]:focus { outline-color: var(--error); }

.hint { margin: .375rem 0 0; font-size: .875rem; line-height: 1.4; color: var(--niebla); }
.fine { margin: .875rem 0 0; font-size: .875rem; line-height: 1.45; color: var(--niebla); }

.pw { position: relative; }
.pw .input { padding-right: 4.5rem; }
.pw-toggle {
  position: absolute;
  top: 50%;
  right: .375rem;
  min-width: 3.75rem;
  min-height: 2.5rem;
  margin-top: -1.25rem;
  padding: 0 .5rem;
  border: 0;
  border-radius: 8px;
  background: rgba(13, 43, 69, .09);
  font-size: .875rem;
  font-weight: 700;
  cursor: pointer;
}
.pw-toggle:hover { background: rgba(13, 43, 69, .16); }
.pw-toggle:focus { outline: 3px solid var(--tinta); outline-offset: 1px; }
.pw-toggle:focus:not(:focus-visible) { outline: none; }

/* "Elegir usuario, contraseña y duración" */
/* elegir el servidor (solo cuando hay dos o más) */
.servers { margin: 0 0 1.125rem; padding: 0; border: 0; min-width: 0; }
.servers .label { padding: 0; }
.server-list { display: grid; grid-gap: .5rem; gap: .5rem; }
.server { position: relative; display: block; cursor: pointer; }
.server-input { position: absolute; width: 1px; height: 1px; margin: 0; opacity: 0; }
.server-box {
  display: flex;
  align-items: center;
  justify-content: space-between;
  min-height: 3.25rem;
  padding: .5rem .875rem;
  border: 2px solid var(--linea);
  border-radius: var(--r-ctl);
  background: #fff;
  color: var(--tinta);
}
.server-name { min-width: 0; font-weight: 700; line-height: 1.3; overflow-wrap: anywhere; }
.server-state { flex: none; display: flex; align-items: center; margin-left: .75rem; font-size: .875rem; color: var(--niebla); }
.server-state::before {
  content: "";
  width: .5rem;
  height: .5rem;
  margin-right: .4rem;
  border-radius: 50%;
  background: #2E8B57;
}
.server-input:checked + .server-box { border-color: var(--tinta); background: var(--tinta); color: var(--papel); }
.server-input:checked + .server-box .server-state { color: #C9DAE8; }
.server-input:focus + .server-box { outline: 3px solid var(--tinta); outline-offset: 2px; }
.server-input:focus:not(:focus-visible) + .server-box { outline: none; }
.server-input:disabled + .server-box { background: transparent; color: var(--niebla); border-style: dashed; cursor: not-allowed; }
.server-input:disabled + .server-box .server-state::before { background: var(--linea); }
.server.is-off { cursor: not-allowed; }

.opts { margin: 0 0 1.125rem; border-top: 2px solid rgba(13, 43, 69, .14); border-bottom: 2px solid rgba(13, 43, 69, .14); }
.opts-sum {
  display: flex;
  align-items: center;
  justify-content: space-between;
  min-height: 3rem;
  font-size: .9375rem;
  font-weight: 700;
  cursor: pointer;
  list-style: none;
}
.opts-sum::-webkit-details-marker { display: none; }
.opts-sum::after {
  content: "";
  flex: none;
  width: .5rem;
  height: .5rem;
  margin: 0 .25rem 0 .75rem;
  border-right: 2px solid currentColor;
  border-bottom: 2px solid currentColor;
  transform: rotate(45deg) translate(-2px, -2px);
}
.opts[open] .opts-sum::after { transform: rotate(-135deg) translate(-2px, -2px); }
.opts-sum:focus { outline: 3px solid var(--tinta); outline-offset: 2px; }
.opts-sum:focus:not(:focus-visible) { outline: none; }
.opts-body { padding: .5rem 0 0; }

.btn {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  min-height: 3.25rem;
  padding: .5rem 1.25rem;
  border: 2px solid transparent;
  border-radius: var(--r-ctl);
  font-size: 1rem;
  font-weight: 700;
  line-height: 1.2;
  text-align: center;
  cursor: pointer;
}
.btn:active { transform: translateY(1px); }
.btn:focus { outline: 3px solid var(--tinta); outline-offset: 3px; }
.btn:focus:not(:focus-visible) { outline: none; }
.btn:disabled { opacity: .65; cursor: progress; }

.btn-signal { background: var(--senal); color: var(--tinta); }
.btn-signal:hover { background: #FF9A3D; }
.btn-ink { background: var(--tinta); color: var(--papel); }
.btn-ink:hover { background: #18405F; }
.btn-line { background: transparent; border-color: var(--tinta); color: var(--tinta); }
.btn-line:hover { background: rgba(13, 43, 69, .08); }

.btn-row { display: grid; grid-template-columns: auto 1fr; grid-gap: .75rem; gap: .75rem; }

/* ---------- mensajes ---------- */

.msg {
  margin: 0 0 1rem;
  padding: .625rem .75rem;
  border-left: 4px solid var(--error);
  background: #fff;
  color: var(--error);
  font-size: .9375rem;
  line-height: 1.4;
  font-weight: 700;
}

.notice {
  margin: 0 0 .5rem;
  padding: .625rem .75rem;
  border-left: 4px solid var(--senal);
  background: #fff;
  font-size: .9375rem;
  line-height: 1.45;
}

.offline { margin-top: 1.5rem; }

/* ---------- cambiar datos ---------- */

.tool { margin-top: 1.75rem; padding-top: 1.5rem; border-top: 2px solid rgba(13, 43, 69, .14); }
.notice + .tool { margin-top: 1.25rem; }
.tool-title { margin: 0 0 1rem; font-size: 1.125rem; line-height: 1.25; font-weight: 700; }
.tool .hint { margin-bottom: 1rem; }

/* ---------- avisos flotantes ---------- */

.toast {
  position: fixed;
  left: 50%;
  bottom: 1.25rem;
  bottom: max(1.25rem, env(safe-area-inset-bottom));
  z-index: 10;
  width: max-content;
  max-width: calc(100% - 2rem);
  max-width: min(26rem, calc(100% - 2rem));
  padding: .75rem 1rem;
  border-radius: var(--r-ctl);
  background: var(--tinta);
  color: var(--papel);
  font-size: .9375rem;
  line-height: 1.4;
  text-align: center;
  opacity: 0;
  pointer-events: none;
  transform: translate(-50%, .5rem);
}
.toast.show { opacity: 1; transform: translate(-50%, 0); }
@media (prefers-reduced-motion: no-preference) {
  .toast { transition: opacity .2s ease, transform .2s ease; }
}

.clip {
  position: fixed;
  top: 0;
  left: 0;
  width: 1px;
  height: 1px;
  padding: 0;
  border: 0;
  opacity: 0;
  font-size: 16px;
  pointer-events: none;
}

/* ---------- pantallas amplias y muy pequeñas ---------- */

@media (min-width: 40rem) {
  .page { padding-top: 3rem; }
  .top { margin-bottom: 1.75rem; }
  .pass-body { padding: 1.5rem 1.5rem 1.75rem; }
  .pass-stub { padding: 1.5rem 1.5rem 1.625rem; }
}

@media (max-width: 22rem) {
  .page { width: calc(100% - 1.75rem); }
  .pass-body, .pass-stub { padding-left: 1rem; padding-right: 1rem; }
  .chip { min-width: 3.5rem; padding: 0 .5rem; }
  .pair { grid-template-columns: 1fr; }
}
__VPSWEB_FILE_APP_CSS__
  web_put "$WEB_OPT/static/app.js" 644 root:root <<'__VPSWEB_FILE_APP_JS__' || return 1
(function () {
  "use strict";

  var MONTHS = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
  var TICKS = 30;
  var ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
  var NBSP = " ";
  var MASK = "••••••••••";
  var NOTICE_NEW = "Tu cuenta está lista. Guarda tu usuario y contraseña: los necesitas para volver a entrar.";

  var cfg = { site: "Cuenta VPN", needs_code: false, allow_choose: true, default_days: 30, default_limit: 1, max_days: 3650, servers: [] };
  var state = { account: null, revealed: false, busy: false, notice: "", loadedAt: 0 };
  var ticks = [];
  var toastTimer = 0;
  var liveTimer = 0;

  function $(id) { return document.getElementById(id); }
  function show(node, on) { node.hidden = !on; }
  function two(n) { return n < 10 ? "0" + n : String(n); }
  function reduceMotion() {
    return !!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  }

  /* ---------- fechas ---------- */

  function dayText(d) {
    return d.getDate() + " de " + MONTHS[d.getMonth()] + " de " + d.getFullYear();
  }

  function clockText(d) {
    var h = d.getHours();
    var suffix = h >= 12 ? "p." + NBSP + "m." : "a." + NBSP + "m.";
    h = h % 12;
    if (h === 0) { h = 12; }
    return h + ":" + two(d.getMinutes()) + NBSP + suffix;
  }

  // Muestra el momento real del corte en la zona horaria del dispositivo.
  function expiryOf(a) {
    var ts = Number(a.exp_ts);
    if (isFinite(ts) && ts > 0) {
      var d = new Date(ts * 1000);
      return { date: dayText(d), time: clockText(d) };
    }
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(a.exp || ""));
    if (m) { return { date: dayText(new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]))), time: "" }; }
    return { date: String(a.exp || "Sin fecha"), time: "" };
  }

  function leftText(a) {
    if (a.expired) { return "Esta cuenta ya no funciona."; }
    var n = Number(a.days_left);
    if (n >= 2) { return "Faltan " + n + " días"; }
    if (n === 1) { return "Falta 1 día"; }
    return "Queda menos de un día";
  }

  /* ---------- red ---------- */

  function api(method, path, body) {
    var opts = { method: method, credentials: "same-origin", cache: "no-store", headers: {} };
    var timer = 0;
    if (typeof AbortController === "function") {
      var ctl = new AbortController();
      opts.signal = ctl.signal;
      timer = setTimeout(function () { ctl.abort(); }, 15000);
    }
    if (body !== undefined) {
      opts.headers["Content-Type"] = "application/json";
      opts.body = JSON.stringify(body);
    }
    return fetch(path, opts).then(function (r) {
      return r.text().then(function (t) {
        var data = {};
        try { data = JSON.parse(t) || {}; } catch (e) { data = {}; }
        return { status: r.status, data: data };
      });
    }).catch(function () {
      return { status: 0, data: { ok: false, error: "network" } };
    }).then(function (res) {
      if (timer) { clearTimeout(timer); }
      return res;
    });
  }

  function waitText(s) {
    s = Math.max(1, Math.ceil(Number(s) || 30));
    if (s < 60) { return "en " + s + (s === 1 ? " segundo" : " segundos"); }
    var m = Math.ceil(s / 60);
    return "en " + m + (m === 1 ? " minuto" : " minutos");
  }

  function errorText(res) {
    var d = res.data || {};
    if (res.status === 0) { return "No se pudo conectar con el servidor. Revisa tu conexión e inténtalo de nuevo."; }
    if (d.error === "rate") { return "Demasiados intentos. Vuelve a intentarlo " + waitText(d.retry) + "."; }
    if (d.error === "bad_days") { return "Elige una duración de 1 a " + cfg.max_days + " días."; }
    if (typeof d.message === "string" && d.message) { return d.message; }
    return "Algo salió mal. Inténtalo de nuevo.";
  }

  /* ---------- servidores ---------- */

  function cleanServers(list) {
    var out = [];
    if (!Array.isArray(list)) { return out; }
    for (var i = 0; i < list.length && out.length < 30; i++) {
      var s = list[i];
      if (s && typeof s.id === "string" && typeof s.name === "string" && s.id && s.name) {
        out.push({ id: s.id, name: s.name, online: s.online !== false });
      }
    }
    return out;
  }

  function multi() { return cfg.servers.length >= 2; }

  function selectedServer() {
    var r = document.querySelector("#server-list input[name=server]:checked");
    return r ? r.value : "";
  }

  function serverLabel(id) {
    for (var i = 0; i < cfg.servers.length; i++) {
      if (cfg.servers[i].id === id) { return cfg.servers[i].name; }
    }
    return "";
  }

  // Dibuja la lista de servidores (solo si hay dos o más). Conserva la elección si sigue disponible.
  function buildServers(keep) {
    var box = $("server-list");
    box.textContent = "";
    show($("servers-block"), multi());
    if (!multi()) { return; }
    var pick = "";
    var i;
    for (i = 0; i < cfg.servers.length; i++) {
      if (cfg.servers[i].id === keep && cfg.servers[i].online) { pick = keep; }
    }
    if (!pick) {
      for (i = 0; i < cfg.servers.length; i++) {
        if (cfg.servers[i].online) { pick = cfg.servers[i].id; break; }
      }
    }
    for (i = 0; i < cfg.servers.length; i++) {
      var sv = cfg.servers[i];
      var label = document.createElement("label");
      label.className = sv.online ? "server" : "server is-off";
      var input = document.createElement("input");
      input.type = "radio";
      input.name = "server";
      input.className = "server-input";
      input.value = sv.id;
      input.disabled = !sv.online;
      input.defaultChecked = input.checked = (sv.id === pick);
      input.addEventListener("change", function () { if (!state.account) { paintPass(false); } });
      var face = document.createElement("span");
      face.className = "server-box";
      var nm = document.createElement("span");
      nm.className = "server-name";
      nm.textContent = sv.name;
      var st = document.createElement("span");
      st.className = "server-state";
      st.textContent = sv.online ? "En línea" : "Sin conexión";
      face.appendChild(nm);
      face.appendChild(st);
      label.appendChild(input);
      label.appendChild(face);
      box.appendChild(label);
    }
  }

  function reloadServers() {
    api("GET", "/api/config").then(function (res) {
      if (res.status === 200 && res.data && res.data.ok) {
        cfg.servers = cleanServers(res.data.servers);
        buildServers(selectedServer());
        if (!state.account) { paintPass(false); }
      }
    });
  }

  /* ---------- pintar el pase ---------- */

  function buildGauge() {
    var g = $("gauge");
    for (var i = 0; i < TICKS; i++) {
      var t = document.createElement("i");
      t.style.setProperty("--i", String(i));
      g.appendChild(t);
      ticks.push(t);
    }
  }

  function setGauge(n) {
    for (var i = 0; i < TICKS; i++) { ticks[i].classList.toggle("on", i < n); }
  }

  function setMask(node, srText) {
    node.textContent = "";
    var m = document.createElement("span");
    m.setAttribute("aria-hidden", "true");
    m.textContent = MASK;
    var s = document.createElement("span");
    s.className = "sr-only";
    s.textContent = srText;
    node.appendChild(m);
    node.appendChild(s);
  }

  function paintSecret() {
    var a = state.account;
    var vp = $("v-pass");
    if (a && state.revealed) {
      vp.textContent = a.pass;
      $("b-reveal").textContent = "Ocultar";
    } else {
      setMask(vp, a ? "Contraseña oculta" : "Se genera al crear la cuenta");
      $("b-reveal").textContent = "Ver";
    }
  }

  function paintPass(fresh) {
    var a = state.account;
    var pass = $("pass");
    pass.classList.toggle("is-empty", !a);
    pass.classList.toggle("is-expired", !!(a && a.expired));
    pass.classList.remove("is-fresh");
    show($("b-copy-user"), !!a);
    show($("b-copy-pass"), !!a);
    show($("b-reveal"), !!a);

    var time = $("s-time");
    var fs = $("f-server");
    if (!a) {
      var dd = Number(cfg.default_days) || 30;
      show(fs, multi());
      $("v-server").textContent = serverLabel(selectedServer());
      $("v-user").textContent = "se crea al instante";
      $("s-label").textContent = "Duración";
      $("s-date").textContent = dd + (dd === 1 ? " día" : " días");
      time.textContent = "";
      show(time, false);
      $("s-left").textContent = "Empieza a contar cuando la creas";
      setGauge(Math.min(TICKS, dd));
      paintSecret();
      return;
    }

    var when = expiryOf(a);
    show(fs, multi() && !!a.server);
    $("v-server").textContent = a.server || "";
    $("v-user").textContent = a.user;
    $("s-label").textContent = a.expired ? "Venció" : "Vence";
    $("s-date").textContent = when.date;
    time.textContent = when.time ? "a las " + when.time : "";
    show(time, !!when.time);
    $("s-left").textContent = leftText(a);
    setGauge(a.expired ? 0 : Math.max(1, Math.min(TICKS, Number(a.days_left) || 0)));
    paintSecret();

    if (fresh) {
      void pass.offsetWidth;
      pass.classList.add("is-fresh");
    }
  }

  function render(o) {
    var a = state.account;
    show($("offline"), false);
    show($("pass"), true);
    show($("guest"), !a);
    show($("tools"), !!a);
    show($("btn-logout"), !!a);
    paintPass(!!(o && o.fresh));
    var n = $("notice");
    n.textContent = a ? state.notice : "";
    show(n, !!(a && state.notice));
  }

  function offline(text) {
    show($("pass"), false);
    show($("guest"), false);
    show($("tools"), false);
    show($("btn-logout"), false);
    $("offline-msg").textContent = text;
    show($("offline"), true);
  }

  function applyConfig(c) {
    if (typeof c.site === "string" && c.site) { cfg.site = c.site; }
    cfg.needs_code = !!c.needs_code;
    cfg.allow_choose = !!c.allow_choose;
    cfg.default_days = Number(c.default_days) || 30;
    cfg.default_limit = Number(c.default_limit) || 1;
    cfg.max_days = Number(c.max_days) || 3650;
    cfg.servers = cleanServers(c.servers);
    buildServers(selectedServer());

    $("brand").textContent = cfg.site;
    document.title = cfg.site;
    show($("code-block"), cfg.needs_code);
    show($("choose-block"), cfg.allow_choose);
    $("opts-sum").textContent = cfg.allow_choose ? "Elegir usuario, contraseña y duración" : "Elegir usuario y contraseña";
    var days = $("in-days");
    days.max = String(cfg.max_days);
    days.placeholder = String(cfg.default_days);
    $("h-days").textContent = "De 1 a " + cfg.max_days + ". Vacío: " + cfg.default_days + ".";
    $("in-limit").placeholder = String(cfg.default_limit);
    $("h-limit").textContent = "A la vez, de 1 a 999. Vacío: " + cfg.default_limit + ".";
  }

  /* ---------- mensajes y estados ---------- */

  function showMsg(node, text) {
    node.textContent = text || "";
    node.hidden = !text;
  }

  function markInvalid(input) {
    var det = input.closest ? input.closest("details") : null;
    if (det) { det.open = true; }
    input.setAttribute("aria-invalid", "true");
    input.focus();
  }

  function clearInvalid(form) {
    var list = form.querySelectorAll("[aria-invalid]");
    for (var i = 0; i < list.length; i++) { list[i].removeAttribute("aria-invalid"); }
  }

  function failLocal(msgNode, text, fieldId) {
    showMsg(msgNode, text);
    if (fieldId) { markInvalid($(fieldId)); }
  }

  function failForm(res, msgNode, fields) {
    showMsg(msgNode, errorText(res));
    var id = fields && res.data ? fields[res.data.error] : "";
    if (id) { markInvalid($(id)); }
  }

  function busy(btn, on, text) {
    state.busy = on;
    if (on) {
      btn.setAttribute("data-label", btn.textContent);
      btn.textContent = text;
      btn.disabled = true;
      btn.setAttribute("aria-busy", "true");
    } else {
      btn.textContent = btn.getAttribute("data-label") || btn.textContent;
      btn.disabled = false;
      btn.removeAttribute("aria-busy");
    }
  }

  function toast(text) {
    var t = $("toast");
    t.textContent = text;
    t.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.classList.remove("show"); }, 4500);
  }

  function announce(text) {
    var live = $("live");
    live.textContent = "";
    clearTimeout(liveTimer);
    liveTimer = setTimeout(function () { live.textContent = text; }, 40);
  }

  function flash(btn, text) {
    if (!btn.getAttribute("data-label")) { btn.setAttribute("data-label", btn.textContent); }
    btn.textContent = text;
    clearTimeout(btn._t);
    btn._t = setTimeout(function () { btn.textContent = btn.getAttribute("data-label"); }, 1600);
  }

  function toTop() {
    try { window.scrollTo({ top: 0, behavior: reduceMotion() ? "auto" : "smooth" }); }
    catch (e) { window.scrollTo(0, 0); }
  }

  /* ---------- copiar ---------- */

  function legacyCopy(text) {
    var ta = document.createElement("textarea");
    ta.value = text;
    ta.setAttribute("readonly", "");
    ta.className = "clip";
    document.body.appendChild(ta);
    ta.select();
    try { ta.setSelectionRange(0, text.length); } catch (e) { /* nada */ }
    var ok = false;
    try { ok = document.execCommand("copy"); } catch (e2) { ok = false; }
    document.body.removeChild(ta);
    return ok;
  }

  function copyText(text) {
    if (navigator.clipboard && window.isSecureContext) {
      return navigator.clipboard.writeText(text).then(function () { return true; }, function () { return legacyCopy(text); });
    }
    return Promise.resolve(legacyCopy(text));
  }

  function wireCopy(btnId, getText, what) {
    var btn = $(btnId);
    btn.addEventListener("click", function () {
      var text = getText();
      if (!text) { return; }
      copyText(text).then(function (ok) {
        if (ok) {
          flash(btn, "Copiado");
          announce(what + " copiado");
        } else {
          flash(btn, "No se pudo");
          announce("No se pudo copiar. Toca el texto para seleccionarlo y cópialo a mano.");
        }
      });
    });
  }

  /* ---------- contraseña al azar ---------- */

  function randomPassword(n) {
    var out = "";
    var len = ALPHABET.length;
    var limit = 256 - (256 % len);
    var rng = window.crypto || window.msCrypto;
    while (out.length < n) {
      var buf = new Uint8Array(n * 2);
      if (rng && rng.getRandomValues) {
        rng.getRandomValues(buf);
      } else {
        for (var i = 0; i < buf.length; i++) { buf[i] = Math.floor(Math.random() * 256); }
      }
      for (var j = 0; j < buf.length && out.length < n; j++) {
        if (buf[j] < limit) { out += ALPHABET.charAt(buf[j] % len); }
      }
    }
    return out;
  }

  /* ---------- sesión ---------- */

  function onSession(account, o) {
    o = o || {};
    state.account = account;
    state.revealed = !!o.revealed;
    state.notice = o.notice || "";
    state.loadedAt = Date.now();
    render({ fresh: true });
    if (!o.quiet) {
      toTop();
      try { $("pass").focus({ preventScroll: true }); } catch (e) { $("pass").focus(); }
    }
  }

  function sessionLost(text) {
    state.account = null;
    state.revealed = false;
    state.notice = "";
    selectTab("login", false);
    render();
    showMsg($("msg-login"), text || "Tu sesión terminó. Ingresa otra vez.");
  }

  function afterChange(account, message) {
    state.account = account;
    state.loadedAt = Date.now();
    paintPass(false);
    toast(message);
    announce(message);
    var r = $("pass").getBoundingClientRect();
    if (r.top < 0) { toTop(); }
  }

  function refresh() {
    api("GET", "/api/me").then(function (res) {
      if (res.status === 200 && res.data.ok) {
        state.account = res.data.account;
        state.loadedAt = Date.now();
        paintPass(false);
      } else if (res.status === 401) {
        sessionLost("Tu sesión terminó. Ingresa otra vez.");
      }
    });
  }

  /* ---------- pestañas ---------- */

  var tabs = [$("tab-create"), $("tab-login")];

  function selectTab(name, focus) {
    for (var i = 0; i < tabs.length; i++) {
      var t = tabs[i];
      var on = t.id === "tab-" + name;
      t.setAttribute("aria-selected", on ? "true" : "false");
      t.tabIndex = on ? 0 : -1;
      $(t.getAttribute("aria-controls")).hidden = !on;
      if (on && focus) { t.focus(); }
    }
  }

  function wireTab(t, i) {
    t.addEventListener("click", function () { selectTab(t.id.slice(4), false); });
    t.addEventListener("keydown", function (e) {
      var k = e.key;
      var j = -1;
      if (k === "ArrowRight" || k === "ArrowDown") { j = (i + 1) % tabs.length; }
      else if (k === "ArrowLeft" || k === "ArrowUp") { j = (i + tabs.length - 1) % tabs.length; }
      else if (k === "Home") { j = 0; }
      else if (k === "End") { j = tabs.length - 1; }
      if (j >= 0) {
        e.preventDefault();
        selectTab(tabs[j].id.slice(4), true);
      }
    });
  }

  /* ---------- formularios ---------- */

  function wireCreate() {
    var form = $("form-create");
    var btn = $("btn-create");
    var msg = $("msg-create");
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (state.busy) { return; }
      showMsg(msg, "");
      clearInvalid(form);
      var body = {};

      if (cfg.needs_code) {
        var code = $("in-code").value.trim();
        if (!code) { return failLocal(msg, "Escribe el código de acceso.", "in-code"); }
        body.code = code;
      }
      if (multi()) {
        var sv = selectedServer();
        if (!sv) { return failLocal(msg, "Elige un servidor.", ""); }
        body.server = sv;
      }
      var user = $("in-user").value.trim();
      if (user) { body.user = user; }
      var pw = $("in-pass").value;
      if (pw) { body.pass = pw; }

      if (cfg.allow_choose) {
        var d = $("in-days").value.trim();
        if (d) {
          var nd = Number(d);
          if (!isFinite(nd) || nd < 1 || nd > cfg.max_days || Math.floor(nd) !== nd) {
            return failLocal(msg, "Elige una duración de 1 a " + cfg.max_days + " días.", "in-days");
          }
          body.days = nd;
        }
        var l = $("in-limit").value.trim();
        if (l) {
          var nl = Number(l);
          if (!isFinite(nl) || nl < 1 || nl > 999 || Math.floor(nl) !== nl) {
            return failLocal(msg, "Elige de 1 a 999 conexiones.", "in-limit");
          }
          body.limit = nl;
        }
      }

      busy(btn, true, "Creando…");
      api("POST", "/api/create", body).then(function (res) {
        busy(btn, false);
        if (res.data && res.data.ok) {
          form.reset();
          $("opts").open = false;
          onSession(res.data.account, { revealed: true, notice: NOTICE_NEW });
          return;
        }
        failForm(res, msg, { bad_user: "in-user", exists: "in-user", bad_pass: "in-pass", bad_days: "in-days", bad_limit: "in-limit", code: "in-code" });
        var err = res.data && res.data.error;
        if (err === "node_offline" || err === "node_timeout" || err === "bad_server") {
          if (multi() && err !== "bad_server") { msg.textContent += " Prueba con otro servidor."; }
          reloadServers();
        }
      });
    });
  }

  function wireLogin() {
    var form = $("form-login");
    var btn = $("btn-login");
    var msg = $("msg-login");
    var passIn = $("in-login-pass");
    var toggle = $("b-login-reveal");

    toggle.addEventListener("click", function () {
      var hidden = passIn.type === "password";
      passIn.type = hidden ? "text" : "password";
      toggle.textContent = hidden ? "Ocultar" : "Ver";
    });

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (state.busy) { return; }
      showMsg(msg, "");
      clearInvalid(form);
      var user = $("in-login-user").value.trim();
      var pw = passIn.value;
      if (!user) { return failLocal(msg, "Escribe tu usuario.", "in-login-user"); }
      if (!pw) { return failLocal(msg, "Escribe tu contraseña.", "in-login-pass"); }

      busy(btn, true, "Ingresando…");
      api("POST", "/api/login", { user: user, pass: pw }).then(function (res) {
        busy(btn, false);
        if (res.data && res.data.ok) {
          form.reset();
          passIn.type = "password";
          toggle.textContent = "Ver";
          onSession(res.data.account, { revealed: false });
          return;
        }
        showMsg(msg, errorText(res));
        if (res.data && res.data.error === "bad_login") { markInvalid(passIn); passIn.select(); }
      });
    });
  }

  function wireUserForm() {
    var form = $("form-user");
    var btn = $("btn-user");
    var msg = $("msg-user");
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (state.busy || !state.account) { return; }
      showMsg(msg, "");
      clearInvalid(form);
      var v = $("new-user").value.trim();
      if (!v) { return failLocal(msg, "Escribe el nuevo usuario.", "new-user"); }
      if (v.toLowerCase() === state.account.user) { return failLocal(msg, "Ese ya es tu usuario.", "new-user"); }

      busy(btn, true, "Guardando…");
      api("POST", "/api/username", { new_user: v }).then(function (res) {
        busy(btn, false);
        if (res.data && res.data.ok) {
          form.reset();
          afterChange(res.data.account, "Usuario cambiado. Actualízalo también en tu app.");
        } else if (res.status === 401) {
          sessionLost();
        } else {
          failForm(res, msg, { bad_user: "new-user", exists: "new-user", same: "new-user" });
        }
      });
    });
  }

  function wirePassForm() {
    var form = $("form-pass");
    var btn = $("btn-pass");
    var msg = $("msg-pass");
    var input = $("new-pass");

    $("btn-gen").addEventListener("click", function () {
      input.value = randomPassword(10);
      input.removeAttribute("aria-invalid");
      showMsg(msg, "");
      input.focus();
      announce("Contraseña generada: " + input.value.split("").join(" "));
    });

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (state.busy || !state.account) { return; }
      showMsg(msg, "");
      clearInvalid(form);
      var v = input.value;
      if (!v) { return failLocal(msg, "Escribe la nueva contraseña o toca Generar.", "new-pass"); }

      busy(btn, true, "Guardando…");
      api("POST", "/api/password", { new_pass: v }).then(function (res) {
        busy(btn, false);
        if (res.data && res.data.ok) {
          form.reset();
          afterChange(res.data.account, "Contraseña cambiada. Actualízala también en tu app.");
        } else if (res.status === 401) {
          sessionLost();
        } else {
          failForm(res, msg, { bad_pass: "new-pass" });
        }
      });
    });
  }

  function wireLogout() {
    $("btn-logout").addEventListener("click", function () {
      api("POST", "/api/logout", {}).then(function (res) {
        if (!(res.data && res.data.ok)) {
          toast("No se pudo cerrar la sesión. Inténtalo de nuevo.");
          return;
        }
        state.account = null;
        state.revealed = false;
        state.notice = "";
        selectTab("login", false);
        render();
        showMsg($("msg-login"), "");
        $("tab-login").focus();
        toast("Sesión cerrada");
      });
    });
  }

  /* ---------- arranque ---------- */

  function boot() {
    show($("offline"), false);
    Promise.all([api("GET", "/api/config"), api("GET", "/api/me")]).then(function (r) {
      var c = r[0];
      var me = r[1];
      if (c.status !== 200 || !c.data || !c.data.ok) { return offline(errorText(c)); }
      applyConfig(c.data);
      if (me.status === 200 && me.data && me.data.ok) { return onSession(me.data.account, { quiet: true }); }
      if (me.status === 401) { return render(); }
      offline(errorText(me));
    });
  }

  function init() {
    buildGauge();
    for (var i = 0; i < tabs.length; i++) { wireTab(tabs[i], i); }

    var inputs = document.querySelectorAll(".input");
    for (var k = 0; k < inputs.length; k++) {
      inputs[k].addEventListener("input", function () { this.removeAttribute("aria-invalid"); });
    }

    $("b-reveal").addEventListener("click", function () {
      state.revealed = !state.revealed;
      paintSecret();
    });
    wireCopy("b-copy-user", function () { return state.account && state.account.user; }, "Usuario");
    wireCopy("b-copy-pass", function () { return state.account && state.account.pass; }, "Contraseña");

    wireCreate();
    wireLogin();
    wireUserForm();
    wirePassForm();
    wireLogout();
    $("btn-retry").addEventListener("click", boot);

    document.addEventListener("visibilitychange", function () {
      if (document.visibilityState === "visible" && state.account && Date.now() - state.loadedAt > 60000) { refresh(); }
    });

    boot();
  }

  init();
})();
__VPSWEB_FILE_APP_JS__
  web_put "$WEB_OPT/static/favicon.svg" 644 root:root <<'__VPSWEB_FILE_FAVICON__' || return 1
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" role="img" aria-label="Cuenta VPN">
  <rect width="64" height="64" rx="14" fill="#123A5C"/>
  <path d="M18 12h28a6 6 0 0 1 6 6v28a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6V18a6 6 0 0 1 6-6z" fill="#F4F8FB"/>
  <path d="M12 38h40v8a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6z" fill="#FF8A1F"/>
  <circle cx="12" cy="38" r="4.5" fill="#123A5C"/>
  <circle cx="52" cy="38" r="4.5" fill="#123A5C"/>
  <rect x="19" y="20" width="18" height="4" rx="2" fill="#123A5C"/>
  <rect x="19" y="28" width="26" height="4" rx="2" fill="#123A5C" opacity=".35"/>
</svg>
__VPSWEB_FILE_FAVICON__
  web_put "$WEB_OPT/static/fonts/LICENSE-B612.txt" 644 root:root <<'__VPSWEB_FILE_LICENSE__' || return 1
Copyright 2012 The B612 Project Authors (https://github.com/polarsys/b612) B612-Italic.ttf: Copyright 2012 The B612 Project Authors (https://github.com/polarsys/b612) B612-Bold.ttf: Copyright 2012 The B612 Project Authors (https://github.com/polarsys/b612) B612-BoldItalic.ttf: Copyright 2012 The B612 Project Authors (https://github.com/polarsys/b612)

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
http://scripts.sil.org/OFL


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded,
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
__VPSWEB_FILE_LICENSE__
  web_b64put "$WEB_OPT/static/fonts/b612-400.woff2" 644 root:root <<'__VPSWEB_FILE_FONT1__' || return 1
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
i43ggLngHUK4fkIdAA==
__VPSWEB_FILE_FONT1__
  web_b64put "$WEB_OPT/static/fonts/b612-700.woff2" 644 root:root <<'__VPSWEB_FILE_FONT2__' || return 1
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
NDOrK0tsO/A/ekofM/va+TGkHwA=
__VPSWEB_FILE_FONT2__
  web_b64put "$WEB_OPT/static/fonts/b612-mono-400.woff2" 644 root:root <<'__VPSWEB_FILE_FONT3__' || return 1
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
O4OB/02E7UEXAA==
__VPSWEB_FILE_FONT3__
  web_b64put "$WEB_OPT/static/fonts/b612-mono-700.woff2" 644 root:root <<'__VPSWEB_FILE_FONT4__' || return 1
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
AAAA
__VPSWEB_FILE_FONT4__
  "$WEB_PY" -I -m py_compile "$WEB_OPT/server.py" 2>/dev/null ||
    { err "El programa de la pagina no compila con este Python."; return 1; }
  rm -rf "$WEB_OPT/__pycache__"
  return 0
}

web_write_node_files() {
  web_emit_node_py | web_put "$WEB_OPT/node.py" 755 root:root || return 1
  sed -i "1s|^#!.*|#!$WEB_PY|" "$WEB_OPT/node.py"
  web_write_helper || return 1
  "$WEB_PY" -I -m py_compile "$WEB_OPT/node.py" 2>/dev/null ||
    { err "El programa de la conexion no compila con este Python."; return 1; }
  rm -rf "$WEB_OPT/__pycache__"
  return 0
}

web_make_cert() {   # certificado propio de la pagina (10 anos): la huella que va en los codigos
  local host=''
  [[ -s $WEB_ETC/tls/cert.pem && -s $WEB_ETC/tls/key.pem ]] && return 0
  { IFS= read -r host < "$DOMAIN_F"; } 2>/dev/null
  host=${host//[^A-Za-z0-9.-]/}
  [[ -n $host ]] || host=vpsweb
  openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 -subj "/CN=$host" \
    -keyout "$WEB_ETC/tls/key.pem" -out "$WEB_ETC/tls/cert.pem" >/dev/null 2>&1 ||
    { err "No pude crear el certificado propio con openssl."; return 1; }
  chown "root:$WEB_USER" "$WEB_ETC/tls/key.pem" "$WEB_ETC/tls/cert.pem"
  chmod 640 "$WEB_ETC/tls/key.pem"
  chmod 644 "$WEB_ETC/tls/cert.pem"
  return 0
}

web_write_sudoers() {   # la pagina puede ejecutar SOLO el ayudante, sin argumentos y sin contrasena
  local tmp
  tmp=$(mktemp) || { err "No pude crear un archivo temporal"; return 1; }
  cat > "$tmp" <<'__VPSWEB_FILE_SUDOERS__'
# VPS WEB: la pagina puede ejecutar SOLO el ayudante, sin argumentos y sin contrasena.
Defaults:vpsweb !requiretty
vpsweb ALL=(root) NOPASSWD: /usr/local/bin/vps-webctl ""
__VPSWEB_FILE_SUDOERS__
  if ! visudo -cf "$tmp" >/dev/null 2>&1; then
    rm -f "$tmp"; err "El permiso de sudo no paso la revision de visudo; no se instalo."; return 1
  fi
  mkdir -p /etc/sudoers.d
  install -m 440 -o root -g root "$tmp" "$WEB_SUDOERS" || { rm -f "$tmp"; err "No pude instalar $WEB_SUDOERS"; return 1; }
  rm -f "$tmp"
  return 0
}

web_write_unit() {   # central | node
  local sdv pre=''
  if [[ $1 == central ]]; then
    sdv=$(systemctl --version 2>/dev/null | sed -n '1s/^systemd \([0-9][0-9]*\).*/\1/p')
    if (( ${sdv:-0} >= 231 )); then
      pre="ExecStartPre=+$WEB_FWTOOL"
    else
      pre="PermissionsStartOnly=true
ExecStartPre=$WEB_FWTOOL"
    fi
    # No se usan NoNewPrivileges ni ProtectSystem: impedirian que el ayudante funcione con sudo.
    web_put "$WEB_UNIT" 644 root:root <<EOF
[Unit]
Description=VPS WEB - pagina de cuentas del VPS
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$WEB_USER
Group=$WEB_USER
$pre
ExecStart=$WEB_PY $WEB_OPT/server.py
Restart=always
RestartSec=3
UMask=0077
LimitNOFILE=8192
PrivateTmp=true
Environment=PYTHONUNBUFFERED=1
Environment=PYTHONDONTWRITEBYTECODE=1

[Install]
WantedBy=multi-user.target
EOF
  else
    web_put "$WEB_NODE_UNIT" 644 root:root <<EOF
[Unit]
Description=VPS WEB - conexion de esta VPS con la pagina de cuentas
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$WEB_USER
Group=$WEB_USER
ExecStart=$WEB_PY $WEB_OPT/node.py run
Restart=always
RestartSec=5
UMask=0077
LimitNOFILE=1024
PrivateTmp=true
Environment=PYTHONUNBUFFERED=1
Environment=PYTHONDONTWRITEBYTECODE=1

[Install]
WantedBy=multi-user.target
EOF
  fi
}

web_stamp() {   # role  ->  deja escritos el tipo de instalacion y la version de los archivos
  printf '%s\n' "$1" | web_put "$WEB_ETC/role" 640 "root:$WEB_USER" || return 1
  printf '%s\n' "$WEB_V" | web_put "$WEB_ETC/.v" 640 "root:$WEB_USER"
}

# ---- Pruebas ---------------------------------------------------------------------------------
web_http_ok() {   # PUERTO  ->  0 si la pagina contesta
  web_py || return 1
  "$WEB_PY" - "$1" <<'PYEOF' >/dev/null 2>&1
import sys, urllib.request
sys.exit(0 if urllib.request.urlopen("http://127.0.0.1:%s/healthz" % sys.argv[1], timeout=3).read().strip() == b"ok" else 1)
PYEOF
}

web_wait_http() {   # PUERTO  ->  espera hasta 20 s a que la pagina conteste
  local i
  for i in {1..20}; do
    web_http_ok "$1" && return 0
    sleep 1
  done
  return 1
}

web_sudo_test() {   # 0 si el usuario de la pagina puede llamar al ayudante con sudo
  local out
  out=$(printf '{"op":"info","user":"zz_instalacion"}' | su -s /bin/sh -c "sudo -n $WEB_HELPER" "$WEB_USER" 2>&1)
  case $out in *'"error"'*) return 0 ;; esac
  printf '%s\n' "$out" | head -n 5 >&2
  return 1
}

web_chain_test() {   # PUERTO  ->  pide entrar con un usuario que no existe: debe contestar "usuario o contrasena incorrectos"
  web_py || return 1
  "$WEB_PY" - "$1" <<'PYEOF'
import json, sys, urllib.request, urllib.error
req = urllib.request.Request("http://127.0.0.1:%s/api/login" % sys.argv[1],
                             data=json.dumps({"user": "zz_instalacion", "pass": "x1234"}).encode(),
                             headers={"Content-Type": "application/json"})
try:
    urllib.request.urlopen(req, timeout=20)
    sys.exit(2)
except urllib.error.HTTPError as e:
    body = e.read().decode("utf-8", "replace")
    sys.exit(0 if (e.code == 401 and "bad_login" in body) else 1)
except Exception:
    sys.exit(1)
PYEOF
}

web_port_valid() { [[ $1 =~ ^[0-9]{1,5}$ ]] && (( 10#$1 >= 1024 && 10#$1 <= 65535 )); }

web_port_busy() {   # 0 si algun programa ya usa ese puerto
  web_py || return 1
  "$WEB_PY" - "$1" <<'PYEOF'
import socket, sys
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
try:
    s.bind(("0.0.0.0", int(sys.argv[1])))
except OSError:
    sys.exit(0)
sys.exit(1)
PYEOF
}

web_port_check() {   # PUERTO  ->  0 si se puede usar (si no, dice por que)
  local p=$1 k
  if [[ $p == "${SSH_PORT:-22}" ]]; then err "El puerto $p es el de SSH."; return 1; fi
  for k in "${PORT_KEYS[@]}"; do
    if [[ $(pget "$k") == "$p" ]]; then err "El puerto $p ya esta asignado a un protocolo del panel ($k)."; return 1; fi
  done
  if [[ $(web_role) == central && $(web_conf_get PORT) == "$p" ]] && systemctl is-active --quiet vpsweb 2>/dev/null; then
    return 0                                  # es el puerto de la propia pagina: se reinicia mas abajo
  fi
  if web_port_busy "$p"; then err "El puerto $p ya lo usa otro programa. Elige otro."; return 1; fi
  return 0
}

web_urls() {   # PUERTO  ->  direcciones para abrir la pagina
  local port=$1 ip='' dom='' FW=10
  ip=$(public_ip) || ip=''
  { IFS= read -r dom < "$DOMAIN_F"; } 2>/dev/null
  dom=${dom//[^A-Za-z0-9._-]/}
  echo
  info "Abre la pagina en cualquiera de estas direcciones:"
  if [[ -n $ip ]]; then
    field "HTTP"  "http://$ip:$port"  "$PNK"
    field "HTTPS" "https://$ip:$port" "$PNK"
  fi
  if [[ -n $dom ]]; then field "DOMINIO" "https://$dom:$port" "$PNK"; fi
  info "Con la IP, HTTPS usa un certificado propio: el navegador avisara; acepta la excepcion."
  return 0
}

# ---- Instalar la pagina en esta VPS ----------------------------------------------------------------
web_setup_central() {   # PUERTO  (corre dentro de "run": todo lo que escribe va al registro)
  web_make_user && web_make_dirs central && web_write_conf "$1" && web_write_central_files &&
    web_make_cert && web_write_sudoers && web_write_unit central || return 1
  systemctl daemon-reload || { err "systemctl daemon-reload fallo."; return 1; }
  systemctl enable vpsweb >/dev/null 2>&1
  web_stamp central || return 1
  if ! systemctl restart vpsweb; then
    journalctl -u vpsweb -n 20 --no-pager 2>/dev/null >&2
    err "El servicio no arranco."
    return 1
  fi
  return 0
}

web_install_central() {
  local role port cur was=0
  role=$(web_role)
  if [[ $role == node ]]; then
    err "Esta VPS esta conectada a otra pagina. Primero desconectala (opcion 7)."
    return 1
  fi
  [[ $role == central ]] && was=1
  cur=$(web_conf_get PORT); cur=${cur:-$WEB_PORT_DEF}
  if (( was )); then info "La pagina ya esta instalada: se actualiza y se conservan sus datos."; fi
  info "Con Cloudflare (nube naranja) usa 8443, 2053, 2083, 2087 o 2096."
  menu_end1
  rd_def0 "PUERTO DE LA PAGINA [$cur]:" port "$cur" || return 3
  web_port_valid "$port" || { err "Puerto no valido: $port (usa de 1024 a 65535)."; return 1; }
  port=$(( 10#$port ))
  web_deps || return 1
  web_port_check "$port" || return 1
  { : >> "$LOG"; } 2>/dev/null                  # el registro del panel debe existir antes de usar "run"
  run "Instalando la pagina" web_setup_central "$port" || return 1
  if ! spin "Esperando a la pagina" web_wait_http "$port"; then
    err "El servicio arranco pero no responde en el puerto $port."
    journalctl -u vpsweb -n 20 --no-pager 2>/dev/null | gray_lines 12
    return 1
  fi
  ok "La pagina responde en el puerto $port"
  if web_sudo_test; then ok "La pagina puede hablar con el panel (sudo + ayudante)"
  else warn "El usuario $WEB_USER no puede llamar al ayudante con sudo (revisa /etc/sudoers y /etc/sudoers.d)."; fi
  if web_chain_test "$port"; then ok "Prueba completa pagina > ayudante > panel: bien"
  else warn "La prueba completa fallo. Mira: journalctl -u vpsweb -n 30"; fi
  echo
  ok "La pagina esta funcionando."
  web_urls "$port"
  if [[ -z $(web_conf_get REG_CODE) ]]; then
    info "Ahora cualquiera con el enlace puede crear cuentas (REG_CODE en la configuracion pide un codigo)."
  fi
  info "Para conectar otra VPS: aqui la opcion 3 (codigo) y en la otra VPS la opcion 2."
  warn "Si tu proveedor tiene firewall propio, abre el puerto $port (TCP)."
  return 0
}

# ---- Conectar esta VPS a una pagina -------------------------------------------------------------
web_setup_node() {   # corre dentro de "run"
  web_make_user && web_make_dirs node && web_write_node_files && web_write_sudoers && web_write_unit node
}

web_connect_err() {   # motivo [detalle] [direccion] [puerto]
  case $1 in
    formato)  err "El codigo no tiene el formato correcto. Copialo completo (empieza con VW1.)." ;;
    copia)    err "El codigo se copio mal (faltan o sobran letras). Copialo otra vez, completo." ;;
    huella)   err "La pagina mostro un certificado distinto al del codigo."
              info "Genera un codigo nuevo en la VPS de la pagina y vuelve a intentar." ;;
    red)      err "No pude comunicarme con la pagina (${3:-?}:${4:-?})."
              if [[ -n ${2:-} ]]; then info "Detalle: $2"; fi
              info "Revisa que la pagina este encendida y que su puerto este abierto en el firewall del proveedor." ;;
    codigo_vencido)
              err "El codigo ya se uso o vencio (sirve una sola vez)."
              info "Genera uno nuevo en la VPS de la pagina (opcion 3)." ;;
    limite)   err "Demasiados intentos seguidos. Espera unos minutos y vuelve a intentar." ;;
    sin_pagina)
              err "Esa direccion no acepta VPS conectadas (NODES=0) o no es una pagina de este panel." ;;
    disco)    err "No pude guardar la conexion en esta VPS${2:+: $2}." ;;
    *)        err "La pagina rechazo la conexion${2:+ ($2)}." ;;
  esac
}

web_connect_node() {
  local role code='' name out='' k v c='' addr='' port='' ecode='' emsg='' nname='' good=0 chk
  role=$(web_role)
  if [[ $role == central ]]; then
    err "En esta VPS esta instalada la pagina: no puede conectarse a otra."
    info "Para conectarla a otra pagina, primero desinstala esta (opcion 7)."
    return 1
  fi
  if [[ $role == node ]]; then
    warn "Esta VPS ya esta conectada a una pagina. Si sigues, esa conexion se reemplaza."
    menu_end1
    rd0 "CONTINUAR? (s/N):" c || return 3
    [[ $c == [sS]* ]] || return 3
    echo
  fi
  info "El codigo se genera en la VPS donde esta la pagina:"
  info "PREPARACION DEL SISTEMA > PAGINA WEB > CODIGO PARA OTRA VPS"
  menu_end1
  rd0 "CODIGO DE CONEXION:" code || return 3
  code=${code//[[:space:]]/}
  if ! [[ $code =~ ^VW1\.[A-Za-z0-9_-]{20,400}\.[0-9a-f]{4}$ ]]; then
    err "Eso no parece un codigo de conexion (empieza con VW1. y es largo). Copialo completo."
    return 1
  fi
  web_deps || return 1
  chk=$(mktemp) || { err "No pude crear un archivo temporal"; return 1; }
  web_emit_node_py > "$chk"
  out=$(printf '%s\n' "$code" | "$WEB_PY" -I "$chk" show - 2>/dev/null)    # el codigo va por la entrada estandar: no se ve en "ps"
  rm -f "$chk"
  while IFS='=' read -r k v; do
    case $k in ADDR) addr=$v ;; PORT) port=$v ;; ERR) ecode=$v ;; esac
  done <<< "$out"
  if [[ -n $ecode || -z $addr ]]; then web_connect_err "${ecode:-formato}"; return 1; fi
  name=$(vps_name)
  [[ -n $name ]] || name=$(hostname 2>/dev/null)
  { : >> "$LOG"; } 2>/dev/null
  run "Preparando esta VPS" web_setup_node || return 1
  info "Conectando con $addr:$port ..."
  out=$(printf '%s\n' "$code" | "$WEB_PY" -I "$WEB_OPT/node.py" connect - --name "$name" 2>/dev/null)
  while IFS='=' read -r k v; do
    case $k in OK) good=1 ;; NAME) nname=$v ;; ERR) ecode=$v ;; MSG) emsg=$v ;; esac
  done <<< "$out"
  if (( ! good )); then
    web_connect_err "${ecode:-rechazado}" "$emsg" "$addr" "$port"
    [[ $role == node ]] || web_wipe             # una VPS que no estaba conectada queda limpia
    return 1
  fi
  web_stamp node || { err "No pude guardar el estado de la conexion."; return 1; }
  systemctl daemon-reload
  systemctl enable vpsweb-node >/dev/null 2>&1
  if ! systemctl restart vpsweb-node; then
    journalctl -u vpsweb-node -n 20 --no-pager 2>/dev/null | gray_lines 12
    err "El servicio de la conexion no arranco."
    return 1
  fi
  sleep 1
  if ! systemctl is-active --quiet vpsweb-node; then
    journalctl -u vpsweb-node -n 20 --no-pager 2>/dev/null | gray_lines 12
    err "El servicio de la conexion se detuvo."
    return 1
  fi
  echo
  ok "Esta VPS quedo conectada a la pagina ($addr:$port)."
  info "En la pagina aparece como: ${nname:-$name}"
  info "Desde ahora la pagina puede crear cuentas en esta VPS."
  if [[ $role == node ]]; then info "La conexion anterior sigue en la lista de la pagina: quitala alli (opcion 5)."; fi
  return 0
}

# ---- Codigo, servidores y estado -------------------------------------------------------------------
web_need_central() {
  [[ $(web_role) == central ]] && return 0
  err "Primero instala la pagina en esta VPS (opcion 1)."
  return 1
}

web_new_code() {
  local addr='' hours='' out k v code='' exp='' port
  web_need_central || return 1
  if [[ $(web_conf_get NODES) == 0 ]]; then
    err "Esta pagina no acepta VPS conectadas (NODES=0 en /etc/vpsweb/vpsweb.conf)."
    return 1
  fi
  web_py || { err "No encuentro python3."; return 1; }
  addr=$(public_ip) || addr=''
  info "El codigo sirve una sola vez, para conectar UNA VPS."
  if [[ -z $addr ]]; then warn "No pude saber la IP de esta VPS: escribela."; fi
  menu_end1
  rd_def0 "DIRECCION DE ESTA VPS [$addr]:" addr "$addr" || return 3
  if ! [[ $addr =~ ^[A-Za-z0-9.:_-]{1,253}$ ]]; then err "Direccion no valida."; return 1; fi
  rd_def0 "VALIDEZ DEL CODIGO EN HORAS [24]:" hours 24 || return 3
  if ! [[ $hours =~ ^[0-9]{1,3}$ ]] || (( 10#$hours < 1 || 10#$hours > 720 )); then
    err "Horas no validas (de 1 a 720)."; return 1
  fi
  out=$(web_admin code --addr "$addr" --hours "$(( 10#$hours ))" 2>&1) || { err "No pude crear el codigo: $out"; return 1; }
  while IFS='=' read -r k v; do
    case $k in CODE) code=$v ;; EXP) exp=$v ;; esac
  done <<< "$out"
  [[ $code == VW1.* ]] || { err "La pagina no devolvio un codigo valido."; return 1; }
  port=$(web_conf_get PORT); port=${port:-$WEB_PORT_DEF}
  echo
  ok "Codigo de conexion (vale una sola vez; vence el $(date -d "@$exp" '+%d/%m/%Y %H:%M' 2>/dev/null)):"
  echo
  printf '%s%s%s\n' "$YEL" "$code" "$RST"
  echo
  info "En la otra VPS: panel > PREPARACION DEL SISTEMA > PAGINA WEB >"
  info "CONECTAR ESTA VPS A UNA PAGINA, y pega el codigo."
  info "Esa VPS debe poder llegar a $addr:$port."
  if ! systemctl is-active --quiet vpsweb 2>/dev/null; then warn "El servicio de la pagina esta detenido: systemctl start vpsweb"; fi
  return 0
}

declare -a WN_IDS=() WN_NAMES=() WN_ON=() WN_SEEN=()
web_nodes_load() {   # llena WN_* con las VPS conectadas a esta pagina
  local out id nm on seen _
  WN_IDS=(); WN_NAMES=(); WN_ON=(); WN_SEEN=()
  out=$(web_admin nodes 2>/dev/null) || return 1
  while IFS='|' read -r id nm on seen _; do
    [[ -n $id ]] || continue
    WN_IDS+=("$id"); WN_NAMES+=("$nm"); WN_ON+=("$on"); WN_SEEN+=("$seen")
  done <<< "$out"
  return 0
}

web_nodes_table() {   # tabla de servidores (esta VPS y las conectadas); usa WN_*
  local i st ln
  ln=$(web_conf_get LOCAL_NAME); ln=${ln:-Servidor 1}
  cols "1:${GRY}NOMBRE${RST}" "27:${GRY}ESTADO${RST}" "42:${GRY}VISTO${RST}"
  line_dash
  if systemctl is-active --quiet vpsweb 2>/dev/null; then st="${GRN}${MK_ON} en linea${RST}"; else st="${RED}${MK_OFF} detenida${RST}"; fi
  cols "1:${WHT}${ln:0:24}${RST}" "27:$st" "42:${GRY}esta VPS${RST}"
  for i in "${!WN_IDS[@]}"; do
    if [[ ${WN_ON[i]} == 1 ]]; then st="${GRN}${MK_ON} en linea${RST}"; else st="${RED}${MK_OFF} sin conexion${RST}"; fi
    cols "1:${WHT}${WN_NAMES[i]:0:24}${RST}" "27:$st" "42:${GRY}$(web_ago "${WN_SEEN[i]}")${RST}"
  done
  return 0
}

web_list_nodes() {
  local out k v cnt=0 nxt=0
  web_need_central || return 1
  web_nodes_load || { err "No pude leer la lista de servidores."; return 1; }
  web_nodes_table
  line_dash
  if (( ${#WN_IDS[@]} == 0 )); then info "Todavia no hay otras VPS conectadas. Usa la opcion 3 para conectar una."; fi
  out=$(web_admin codes 2>/dev/null)
  while IFS='=' read -r k v; do
    case $k in COUNT) cnt=$v ;; NEXT_EXP) nxt=$v ;; esac
  done <<< "$out"
  if [[ $cnt =~ ^[0-9]+$ ]] && (( cnt > 0 )); then
    info "Codigos sin usar: $cnt (el primero vence el $(date -d "@$nxt" '+%d/%m/%Y %H:%M' 2>/dev/null))."
  fi
  return 0
}

web_remove_node() {
  local n='' c='' i
  web_need_central || return 1
  web_nodes_load || { err "No pude leer la lista de servidores."; return 1; }
  if (( ${#WN_IDS[@]} == 0 )); then info "No hay VPS conectadas que quitar."; return 0; fi
  for i in "${!WN_IDS[@]}"; do
    item $(( i + 1 )) "${WN_NAMES[i]:0:24}  $([[ ${WN_ON[i]} == 1 ]] && echo '(en linea)' || echo '(sin conexion)')"
  done
  info "Las cuentas de esa VPS siguen en ella: solo deja de aparecer en la pagina."
  menu_end1
  rd0 "NUMERO DE LA VPS A QUITAR:" n || return 3
  if ! [[ $n =~ ^[0-9]+$ ]] || (( 10#$n < 1 || 10#$n > ${#WN_IDS[@]} )); then err "Numero no valido."; return 1; fi
  n=$(( 10#$n - 1 ))
  rd0 "QUITAR \"${WN_NAMES[n]:0:24}\"? (s/N):" c || return 3
  [[ $c == [sS]* ]] || return 3
  if web_admin remove "${WN_IDS[n]}" >/dev/null 2>&1; then
    ok "\"${WN_NAMES[n]:0:24}\" ya no esta en la pagina."
    info "Para volver a conectarla, genera un codigo nuevo (opcion 3) y usalo en esa VPS."
    return 0
  fi
  err "No pude quitarla (quiza ya no estaba en la lista)."
  return 1
}

declare WN_CONF=0 WN_ADDR='' WN_PORT='' WN_NAME='' WN_STATE='' WN_ERR=''
web_node_info() {   # lee la conexion de esta VPS y deja WN_* (0 si esta conectada a una pagina)
  local out k v
  WN_CONF=0; WN_ADDR=''; WN_PORT=''; WN_NAME=''; WN_STATE=''; WN_ERR=''
  out=$(web_node status 2>/dev/null) || return 1
  while IFS='=' read -r k v; do
    case $k in
      CONFIGURED) WN_CONF=$v ;; ADDR) WN_ADDR=$v ;; PORT) WN_PORT=$v ;;
      NAME) WN_NAME=$v ;; STATE) WN_STATE=$v ;; ERR) WN_ERR=$v ;;
    esac
  done <<< "$out"
  [[ $WN_CONF == 1 ]]
}

web_node_state() {   # texto y color del estado de la conexion (deja WN_TXT y WN_COL)
  WN_TXT='SIN DATOS'; WN_COL=$YEL
  if ! systemctl is-active --quiet vpsweb-node 2>/dev/null; then
    WN_TXT='DETENIDA (systemctl start vpsweb-node)'; WN_COL=$RED; return 0
  fi
  case $WN_STATE in
    ok)      WN_TXT='CONECTADA'; WN_COL=$GRN ;;
    error)   WN_TXT='SIN CONEXION CON LA PAGINA'; WN_COL=$YEL ;;
    revoked) WN_TXT='LA PAGINA LA QUITO: CONECTA DE NUEVO'; WN_COL=$RED ;;
    pin)     WN_TXT='CERTIFICADO DISTINTO: CONECTA DE NUEVO'; WN_COL=$RED ;;
  esac
  return 0
}

web_summary() {   # ROLE  ->  estado de la pagina arriba del menu
  local FW=11 role=$1 port n on=0 i
  WN_TXT=''; WN_COL=''
  case $role in
    central)
      port=$(web_conf_get PORT); port=${port:-$WEB_PORT_DEF}
      if systemctl is-active --quiet vpsweb 2>/dev/null; then field "ESTADO" "PAGINA ACTIVA (puerto $port)" "$GRN"
      else field "ESTADO" "PAGINA DETENIDA (puerto $port)" "$RED"; fi
      if web_nodes_load; then
        n=${#WN_IDS[@]}
        for i in "${!WN_IDS[@]}"; do [[ ${WN_ON[i]} == 1 ]] && on=$(( on + 1 )); done
        field "OTRAS VPS" "$n conectadas ($on en linea)"
      fi ;;
    node)
      if web_node_info; then
        web_node_state
        field "ESTADO" "$WN_TXT" "$WN_COL"
        field "PAGINA" "$WN_ADDR:$WN_PORT"
        field "NOMBRE" "$WN_NAME"
      else
        field "ESTADO" "SIN CONEXION GUARDADA: CONECTA DE NUEVO" "$RED"
      fi ;;
    *)
      field "ESTADO" "NO INSTALADA EN ESTA VPS" "$GRY" ;;
  esac
  return 0
}

web_status() {   # DIRECCIONES Y ESTADO
  local role FW=14 port
  role=$(web_role)
  case $role in
    central)
      port=$(web_conf_get PORT); port=${port:-$WEB_PORT_DEF}
      if systemctl is-active --quiet vpsweb 2>/dev/null; then field "SERVICIO" "ACTIVO" "$GRN"
      else field "SERVICIO" "DETENIDO (systemctl start vpsweb)" "$RED"; fi
      if web_http_ok "$port"; then field "RESPONDE" "SI (puerto $port)" "$GRN"
      else field "RESPONDE" "NO (127.0.0.1:$port)" "$RED"; fi
      if web_sudo_test 2>/dev/null; then field "PERMISO SUDO" "SI" "$GRN"; else field "PERMISO SUDO" "NO" "$RED"; fi
      if [[ -z $(web_conf_get REG_CODE) ]]; then field "REGISTRO" "ABIERTO (cualquiera con el enlace)"
      else field "REGISTRO" "CON CODIGO DE ACCESO"; fi
      field "CUENTAS NUEVAS" "$(web_conf_get DEFAULT_DAYS) dias, $(web_conf_get DEFAULT_LIMIT) conexion(es)"
      web_urls "$port"
      info "Configuracion: $WEB_ETC/vpsweb.conf (al cambiarla: systemctl restart vpsweb)" ;;
    node)
      if web_node_info; then
        web_node_state
        field "CONEXION" "$WN_TXT" "$WN_COL"
        field "PAGINA" "$WN_ADDR:$WN_PORT"
        field "NOMBRE" "$WN_NAME"
        if [[ -n $WN_ERR && $WN_STATE != ok ]]; then info "Detalle: $WN_ERR"; fi
      else
        err "Esta VPS no tiene una conexion guardada. Usa la opcion 2 con un codigo nuevo."
      fi ;;
    *)
      info "La pagina no esta instalada ni conectada en esta VPS." ;;
  esac
  return 0
}

# ---- Quitar la pagina ---------------------------------------------------------------------------
web_wipe() {   # quita todo lo de la pagina (servicios, firewall, archivos y usuario); no toca las cuentas
  if command -v systemctl >/dev/null 2>&1; then
    systemctl disable --now vpsweb vpsweb-node >/dev/null 2>&1
  fi
  [[ -x $WEB_FWTOOL ]] && "$WEB_FWTOOL" --remove >/dev/null 2>&1
  rm -f "$WEB_UNIT" "$WEB_NODE_UNIT" "$WEB_SUDOERS" "$WEB_HELPER" "$WEB_FWTOOL"
  if command -v systemctl >/dev/null 2>&1; then systemctl daemon-reload >/dev/null 2>&1; fi
  rm -rf "$WEB_OPT" "$WEB_ETC" "$WEB_VAR"
  if id "$WEB_USER" >/dev/null 2>&1; then userdel "$WEB_USER" >/dev/null 2>&1; fi
  if getent group "$WEB_USER" >/dev/null 2>&1; then groupdel "$WEB_USER" >/dev/null 2>&1; fi
  return 0
}

web_uninstall() {
  local role c=''
  role=$(web_role)
  if [[ -z $role ]]; then info "La pagina no esta instalada ni conectada en esta VPS."; return 0; fi
  if [[ $role == central ]]; then
    warn "Se quitara la pagina, su servicio y su configuracion."
    warn "Las cuentas ya creadas se conservan. Las VPS conectadas se quedan sin pagina."
  else
    warn "Esta VPS dejara de estar conectada a la pagina."
    warn "Las cuentas ya creadas se conservan."
  fi
  menu_end1
  rd0 "SEGURO? (s/N):" c || return 3
  [[ $c == [sS]* ]] || return 3
  { : >> "$LOG"; } 2>/dev/null
  run "Quitando la pagina" web_wipe
  if [[ $role == central ]]; then
    ok "Pagina quitada. Las cuentas siguen en el panel."
    info "En cada VPS conectada puedes desconectarla con esta misma opcion."
  else
    ok "Esta VPS ya no esta conectada. Las cuentas siguen en el panel."
    info "En la VPS de la pagina puedes quitarla de la lista (opcion 5)."
  fi
  return 0
}

web_purge() {   # al desinstalar el panel: quita tambien la pagina (las cuentas ya se borraron con el panel)
  [[ -n $(web_role) || -e $WEB_UNIT || -e $WEB_NODE_UNIT || -d $WEB_OPT || -d $WEB_ETC ]] || return 0
  web_wipe
  ok "Pagina web quitada."
  return 0
}

# ---- Actualizacion automatica -----------------------------------------------------------------
web_refresh() {   # al abrir el panel: si trae una version nueva de la pagina, la pone (el servicio se reinicia)
  local role v=''
  role=$(web_role)
  [[ -n $role ]] || return 0
  { IFS= read -r v < "$WEB_ETC/.v"; } 2>/dev/null
  [[ $v == "$WEB_V" ]] && return 0
  web_py || return 0
  logln "pagina web: actualizando archivos (${v:-sin version} -> $WEB_V)"
  if [[ $role == central ]]; then
    if ! { web_setup_central "$(web_conf_get PORT)"; } >>"$LOG" 2>&1; then
      warn "No pude actualizar la pagina web (detalles en $LOG)."
    fi
  else
    if ! { web_setup_node && web_stamp node && systemctl daemon-reload && systemctl restart vpsweb-node; } >>"$LOG" 2>&1; then
      warn "No pude actualizar la conexion con la pagina web (detalles en $LOG)."
    fi
  fi
  return 0
}

# ---- Menu -------------------------------------------------------------------------------------
menu_web() {   # PREPARACION DEL SISTEMA > PAGINA WEB
  local o role
  while :; do
    role=$(web_role)
    sub_header "PAGINA WEB DE CUENTAS"
    web_summary "$role"
    line_eq
    item 1 "INSTALAR LA PAGINA EN ESTA VPS"
    item 2 "CONECTAR ESTA VPS A UNA PAGINA"
    item 3 "CODIGO PARA CONECTAR OTRA VPS"
    item 4 "VER SERVIDORES CONECTADOS"
    item 5 "QUITAR UN SERVIDOR"
    item 6 "DIRECCIONES Y ESTADO"
    item 7 "DESINSTALAR / DESCONECTAR"
    menu_end
    ask o || return
    case $o in
      0) return ;;
      1) sub_header "INSTALAR LA PAGINA";        web_install_central ;;
      2) sub_header "CONECTAR A UNA PAGINA";     web_connect_node ;;
      3) sub_header "CODIGO DE CONEXION";        web_new_code ;;
      4) sub_header "SERVIDORES CONECTADOS";     web_list_nodes ;;
      5) sub_header "QUITAR UN SERVIDOR";        web_remove_node ;;
      6) sub_header "DIRECCIONES Y ESTADO";      web_status ;;
      7) sub_header "QUITAR LA PAGINA";          web_uninstall ;;
      *) continue ;;
    esac
    [[ $? == 3 ]] && continue                    # 0 = volver dentro de la accion: sin pedir ENTER
    pause
  done
}

if [[ -z ${VPSPANEL_SOURCE_ONLY:-} ]]; then main "$@"; fi
