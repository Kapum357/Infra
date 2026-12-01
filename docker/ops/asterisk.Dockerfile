FROM ubuntu:22.04
RUN apt-get -qq update \
 && DEBIAN_FRONTEND=noninteractive apt-get -qq -y install --no-install-recommends \
    asterisk asterisk-modules asterisk-core-sounds-en-gsm python3 python3-psycopg2 espeak-ng sox \
 && rm -rf /var/lib/apt/lists/*
RUN set -eu; d=/usr/share/asterisk/sounds/ivr; mkdir -p "$d"; \
    say() { espeak-ng -v es-419 -s 150 -w /tmp/p.wav "$2"; sox /tmp/p.wav -r 8000 -c 1 -b 16 "$d/$1.wav"; }; \
    say bienvenida "Bienvenido a Langustino. Consulta de pedidos."; \
    say pida_nit "Ingrese su NIT y termine con numeral."; \
    say pida_pedido "Ingrese su numero de pedido y termine con numeral."; \
    say no_encontrado "No encontramos un pedido con esos datos."; \
    say invalido "Los datos ingresados no son validos."; \
    say error "El servicio no esta disponible. Intente mas tarde."; \
    say adios "Gracias por llamar."; \
    say estado_RECIBIDO "Su pedido fue recibido."; \
    say estado_EN_PREPARACION "Su pedido esta en preparacion."; \
    say estado_EN_RUTA "Su pedido esta en ruta."; \
    say estado_ENTREGADO "Su pedido fue entregado."; \
    rm -f /tmp/p.wav
CMD ["asterisk", "-f", "-U", "asterisk", "-G", "asterisk"]
