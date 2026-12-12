# ---------------------------------------------------------------
# Auto-remédiation : EventBridge capte l'alarme -> SSM exécute le script
# ---------------------------------------------------------------

# Un document SSM (script de remédiation) par scénario
resource "aws_ssm_document" "remediation" {
  for_each = local.scenarios

  name            = "${var.project}-fix-${each.key}"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Remédiation automatique : ${each.value.description}"
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "remediate"
      inputs = {
        runCommand = each.value.commands
      }
    }]
  })
}

# Règle EventBridge : alarme du scénario passe en ALARM
resource "aws_cloudwatch_event_rule" "remediation" {
  for_each = local.scenarios

  name        = "${var.project}-on-${each.key}"
  description = "Déclenche la remédiation du scénario ${each.key}"

  event_pattern = jsonencode({
    source        = ["aws.cloudwatch"]
    "detail-type" = ["CloudWatch Alarm State Change"]
    detail = {
      alarmName = [aws_cloudwatch_metric_alarm.scenario[each.key].alarm_name]
      state     = { value = ["ALARM"] }
    }
  })
}

# Cible : SSM Run Command sur l'instance
resource "aws_cloudwatch_event_target" "remediation" {
  for_each = local.scenarios

  rule     = aws_cloudwatch_event_rule.remediation[each.key].name
  arn      = aws_ssm_document.remediation[each.key].arn
  role_arn = local.lab_role_arn

  run_command_targets {
    key    = "InstanceIds"
    values = [local.instance_id]
  }
}
