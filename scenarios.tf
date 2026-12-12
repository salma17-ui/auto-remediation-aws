# ---------------------------------------------------------------
# Les 3 scénarios d'incident : métrique surveillée + script de remédiation
# Pour ajouter un scénario, il suffit d'ajouter une entrée dans cette map.
# ---------------------------------------------------------------

locals {
  instance_id = aws_instance.web.id
  log         = "/var/log/remediation.log"

  scenarios = {

    # Scénario 1 : le processus nginx s'arrête
    nginx-down = {
      description = "Le service nginx ne tourne plus"
      metric_name = "procstat_lookup_pid_count"
      dimensions = {
        InstanceId = local.instance_id
        exe        = "nginx"
        pid_finder = "native"
      }
      comparison         = "LessThanThreshold"
      threshold          = 1
      evaluation_periods = 1
      missing_data       = "breaching"
      commands = [
        "systemctl restart nginx",
        "sleep 3",
        "if systemctl is-active --quiet nginx; then R=SUCCES; else R=ECHEC; fi",
        "echo \"$(date -Is) | nginx-down | systemctl restart nginx | $R\" >> ${local.log}",
        "[ \"$R\" = SUCCES ]",
      ]
    }

    # Scénario 2 : un processus sature le CPU
    cpu-high = {
      description = "CPU au-dessus de 80 % pendant 2 minutes"
      metric_name = "cpu_usage_active"
      dimensions = {
        InstanceId = local.instance_id
        cpu        = "cpu-total"
      }
      comparison         = "GreaterThanThreshold"
      threshold          = 80
      evaluation_periods = 2
      missing_data       = "notBreaching"
      commands = [
        "PIDS=$(ps -eo pid,pcpu,comm --sort=-pcpu --no-headers | awk '$2>5 && $3 !~ /^(nginx|amazon|ssm|systemd|sshd|cloudwatch|sh|bash|top|ps)/ {print $1}')",
        "if [ -n \"$PIDS\" ]; then kill -9 $PIDS; R=\"SUCCES - PIDs arretes: $(echo $PIDS)\"; else R=\"AUCUN processus > 5% CPU\"; fi",
        "echo \"$(date -Is) | cpu-high | kill des processus gourmands | $R\" >> ${local.log}",
      ]
    }

    # Scénario 3 : le disque se remplit
    disk-full = {
      description = "Disque racine rempli à plus de 80 %"
      metric_name = "disk_used_percent"
      dimensions = {
        InstanceId = local.instance_id
        path       = "/"
        fstype     = "xfs"
      }
      comparison         = "GreaterThanThreshold"
      threshold          = 80
      evaluation_periods = 1
      missing_data       = "notBreaching"
      commands = [
        "BEFORE=$(df --output=pcent / | tail -1 | tr -d ' %')",
        "find /var/tmp -type f -size +100M -delete",
        "journalctl --vacuum-size=100M",
        "dnf clean all -q",
        "AFTER=$(df --output=pcent / | tail -1 | tr -d ' %')",
        "echo \"$(date -Is) | disk-full | nettoyage /var/tmp + journaux + cache dnf | $BEFORE% -> $AFTER%\" >> ${local.log}",
      ]
    }
  }
}
