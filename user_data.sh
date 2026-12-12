#!/bin/bash
# Exécuté une seule fois au premier démarrage de l'instance
set -euxo pipefail

# 1. Serveur web à protéger
dnf install -y nginx amazon-cloudwatch-agent
echo "<h1>Plateforme d'auto-remediation - service OK</h1>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx

# 2. Fichier d'historisation des actions correctives
touch /var/log/remediation.log
chmod 644 /var/log/remediation.log

# 3. Configuration du CloudWatch Agent (métriques + logs)
cat > /opt/aws/amazon-cloudwatch-agent/etc/config.json <<'EOF'
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root"
  },
  "metrics": {
    "namespace": "CWAgent",
    "append_dimensions": {
      "InstanceId": "${aws:InstanceId}"
    },
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_active"],
        "totalcpu": true
      },
      "mem": {
        "measurement": ["mem_used_percent"]
      },
      "disk": {
        "measurement": ["used_percent"],
        "resources": ["/"],
        "drop_device": true
      },
      "procstat": [
        {
          "exe": "nginx",
          "measurement": ["pid_count"]
        }
      ]
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/remediation.log",
            "log_group_name": "/auto-remediation/history",
            "log_stream_name": "{instance_id}"
          },
          {
            "file_path": "/var/log/nginx/error.log",
            "log_group_name": "/auto-remediation/nginx",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
EOF

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json

# 4. Le SSM Agent est préinstallé sur Amazon Linux 2023 : on s'assure qu'il tourne
systemctl enable --now amazon-ssm-agent
