#!/bin/bash
# ---------------------------------------------------------------
# Injection de pannes - à lancer SUR L'INSTANCE via Session Manager
# Usage : sudo bash inject-failures.sh [nginx|cpu|disk]
# Lancer UN scénario à la fois et attendre le retour à OK avant le suivant.
# ---------------------------------------------------------------

case "$1" in
  nginx)
    echo "$(date -Is) | INJECTION | arrêt de nginx"
    systemctl stop nginx
    ;;
  cpu)
    echo "$(date -Is) | INJECTION | saturation des 2 vCPU"
    nohup yes > /dev/null 2>&1 &
    nohup yes > /dev/null 2>&1 &
    ;;
  disk)
    echo "$(date -Is) | INJECTION | création d'un fichier de 5 Go"
    fallocate -l 5G /var/tmp/demo-bigfile
    df -h /
    ;;
  *)
    echo "Usage : sudo bash $0 [nginx|cpu|disk]"
    exit 1
    ;;
esac

echo "Panne injectée. Surveille ta boîte mail et le dashboard CloudWatch."
