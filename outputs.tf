output "instance_id" {
  description = "ID de l'instance (pour Session Manager)"
  value       = aws_instance.web.id
}

output "site_url" {
  description = "URL du serveur nginx"
  value       = "http://${aws_instance.web.public_ip}"
}

output "dashboard_url" {
  description = "Dashboard CloudWatch"
  value       = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#dashboards/dashboard/${var.project}"
}

output "alarms" {
  description = "Alarmes créées"
  value       = [for a in aws_cloudwatch_metric_alarm.scenario : a.alarm_name]
}
