variable "trigger" {
  description = "Change this value to force a modification of the aws_ssm_parameter resource."
  type        = string
  default     = "initial"
}

resource "terraform_data" "before" {
  triggers_replace = [var.trigger]

  provisioner "local-exec" {
    command = "echo \"$(date): before\""
  }
}

resource "aws_ssm_parameter" "this" {
  name       = "/terraform_data/trigger"
  type       = "String"
  value      = var.trigger
  depends_on = [terraform_data.before]
}

resource "terraform_data" "after" {
  triggers_replace = [aws_ssm_parameter.this.value]

  provisioner "local-exec" {
    command = "echo \"$(date): after\""
  }
}

output "resource_value" {
  value = nonsensitive(aws_ssm_parameter.this.value)
}
