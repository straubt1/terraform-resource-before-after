variable "trigger" {
  description = "Change this value to force a modification of the aws_ssm_parameter resource."
  type        = string
  default     = "initial"
}

resource "aws_ssm_parameter" "this" {
  name  = "/terraform_action/before_after"
  type  = "String"
  value = var.trigger
  lifecycle {

    action_trigger {
      events  = [before_create, before_update]
      actions = [action.local_command.before]
    }
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.local_command.after]
    }
  }
}

action "local_command" "before" {
  config {
    command   = "bash"
    arguments = ["before_script.sh"]
  }
}

action "local_command" "after" {
  config {
    command   = "bash"
    arguments = ["after_script.sh"]
  }
}

output "resource_value" {
  value = nonsensitive(aws_ssm_parameter.this.value)
}
