# ---------------------------------------------------------------
# Notifications : email à chaque incident (ALARM) et à chaque retour à la normale (OK)
# ---------------------------------------------------------------

resource "aws_sns_topic" "alerts" {
  name = "${var.project}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Autorise EventBridge à publier dans le topic
resource "aws_sns_topic_policy" "alerts" {
  arn = aws_sns_topic.alerts.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowEventBridgePublish"
      Effect    = "Allow"
      Principal = { Service = "events.amazonaws.com" }
      Action    = "sns:Publish"
      Resource  = aws_sns_topic.alerts.arn
    }]
  })
}

# Une seule règle pour toutes les alarmes du projet
resource "aws_cloudwatch_event_rule" "notify" {
  name        = "${var.project}-notify"
  description = "Notifie chaque changement d'état des alarmes du projet"

  event_pattern = jsonencode({
    source        = ["aws.cloudwatch"]
    "detail-type" = ["CloudWatch Alarm State Change"]
    detail = {
      alarmName = [{ prefix = "${var.project}-" }]
      state     = { value = ["ALARM", "OK"] }
    }
  })
}

resource "aws_cloudwatch_event_target" "notify" {
  rule = aws_cloudwatch_event_rule.notify.name
  arn  = aws_sns_topic.alerts.arn

  # Message lisible au lieu du JSON brut
  input_transformer {
    input_paths = {
      alarm  = "$.detail.alarmName"
      state  = "$.detail.state.value"
      reason = "$.detail.state.reason"
      time   = "$.time"
    }
    input_template = "\"[<state>] <alarm> a <time> -- <reason>\""
  }
}
