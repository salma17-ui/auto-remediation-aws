# ---------------------------------------------------------------
# Observabilité : log groups, alarmes CloudWatch et dashboard
# ---------------------------------------------------------------

# Historique des actions correctives (alimenté par /var/log/remediation.log)
resource "aws_cloudwatch_log_group" "history" {
  name              = "/auto-remediation/history"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "nginx" {
  name              = "/auto-remediation/nginx"
  retention_in_days = 7
}

# Une alarme par scénario
resource "aws_cloudwatch_metric_alarm" "scenario" {
  for_each = local.scenarios

  alarm_name          = "${var.project}-${each.key}"
  alarm_description   = each.value.description
  namespace           = "CWAgent"
  metric_name         = each.value.metric_name
  dimensions          = each.value.dimensions
  statistic           = "Average"
  period              = 60
  evaluation_periods  = each.value.evaluation_periods
  comparison_operator = each.value.comparison
  threshold           = each.value.threshold
  treat_missing_data  = each.value.missing_data

  # Pas d'alarm_actions ici : c'est EventBridge qui réagit aux changements d'état
}

# Dashboard pour visualiser l'état de la plateforme (captures d'écran du README)
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = var.project

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "alarm"
        x      = 0
        y      = 0
        width  = 24
        height = 3
        properties = {
          title  = "État des alarmes"
          alarms = [for a in aws_cloudwatch_metric_alarm.scenario : a.arn]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 3
        width  = 12
        height = 6
        properties = {
          title   = "Processus nginx actifs"
          region  = var.region
          stat    = "Average"
          period  = 60
          metrics = [["CWAgent", "procstat_lookup_pid_count", "InstanceId", local.instance_id, "exe", "nginx", "pid_finder", "native"]]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 3
        width  = 12
        height = 6
        properties = {
          title   = "CPU (%)"
          region  = var.region
          stat    = "Average"
          period  = 60
          metrics = [["CWAgent", "cpu_usage_active", "InstanceId", local.instance_id, "cpu", "cpu-total"]]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 9
        width  = 12
        height = 6
        properties = {
          title   = "Disque racine (%)"
          region  = var.region
          stat    = "Average"
          period  = 60
          metrics = [["CWAgent", "disk_used_percent", "InstanceId", local.instance_id, "path", "/", "fstype", "xfs"]]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 9
        width  = 12
        height = 6
        properties = {
          title   = "Mémoire (%)"
          region  = var.region
          stat    = "Average"
          period  = 60
          metrics = [["CWAgent", "mem_used_percent", "InstanceId", local.instance_id]]
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 15
        width  = 24
        height = 6
        properties = {
          title  = "Historique des remédiations"
          region = var.region
          query  = "SOURCE '/auto-remediation/history' | fields @timestamp, @message | sort @timestamp desc | limit 20"
          view   = "table"
        }
      },
    ]
  })
}
