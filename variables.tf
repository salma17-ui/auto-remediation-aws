variable "region" {
  description = "Région AWS (Learner Lab = us-east-1)"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Préfixe utilisé pour nommer toutes les ressources"
  type        = string
  default     = "auto-remediation"
}

variable "alert_email" {
  description = "Adresse email qui reçoit les notifications d'incident"
  type        = string
}

variable "instance_type" {
  description = "Type d'instance EC2"
  type        = string
  default     = "t3.micro"
}
