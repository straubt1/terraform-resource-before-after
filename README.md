# terraform-resource-before-after

A repo exploring how to execute a step **before** and **after** a Terraform resource is created or updated.

This is useful for scenarios like notifying an external system, running a validation script, or logging state changes around a resource lifecycle event.

## Approaches

### [`terraform_data/`](terraform_data/)

Uses the built-in `terraform_data` resource with a `local-exec` provisioner to run shell commands around an `aws_ssm_parameter` resource.

- **Before**: a `terraform_data` resource with `triggers_replace` tied to the same inputs as the target resource, combined with `depends_on` to enforce ordering
- **After**: a `terraform_data` resource with `triggers_replace` tied to the target resource's output value

**Pros**

- No additional providers or experimental features required
- Works with most Terraform versions

**Cons**

- Brittle: the `before` trigger must manually mirror every input that could change the target resource — they can easily fall out of sync
- Before/after logic is spread across multiple disconnected resources
- `terraform_data` replaces on change rather than running a discrete action, which can cause unintended side effects

### [`terraform_action/`](terraform_action/)

Uses the `action` block (available in Terraform 1.x experimental / future releases) with a `local_command` action type to run bash scripts directly from the resource's `lifecycle` block.

- **Before**: declared via `action_trigger` with `events = [before_create, before_update]`
- **After**: declared via `action_trigger` with `events = [after_create, after_update]`

This approach keeps the before/after logic co-located with the resource itself, rather than requiring separate resources.

**Pros**

- Logic is co-located with the resource — easier to read, maintain, and reason about
- Triggers are tied directly to resource lifecycle events, not manually synchronized inputs
- Less brittle: no risk of the before trigger falling out of sync with the target resource
- Better long-term fit as the feature matures

**Cons**

- Requires a Terraform version that supports the `action` block
- Fewer community examples and less battle-tested

> **Note:** Regardless of approach, before/after actions should be thoroughly tested in a non-production environment. Failures in provisioners or actions can leave resources in an inconsistent state and may require manual remediation.

## Usage

Both examples use an `aws_ssm_parameter` resource driven by a `trigger` variable. Change the variable value to trigger a resource update and observe the before/after output.

```shell
terraform apply -var trigger=1
terraform apply -var trigger=2
```

### Example Output (Terraform Data)

**Create**

```sh
$ terraform apply

Terraform used the selected providers to generate the following execution plan. Resource actions are indicated
with the following symbols:
  + create

Terraform will perform the following actions:

  # aws_ssm_parameter.this will be created
  + resource "aws_ssm_parameter" "this" {
      + arn            = (known after apply)
      + data_type      = (known after apply)
      + has_value_wo   = (known after apply)
      + id             = (known after apply)
      + insecure_value = (known after apply)
      + key_id         = (known after apply)
      + name           = "/terraform_data/trigger"
      + region         = "us-east-1"
      + tags_all       = (known after apply)
      + tier           = (known after apply)
      + type           = "String"
      + value          = (sensitive value)
      + value_wo       = (write-only attribute)
      + version        = (known after apply)
    }

  # terraform_data.after will be created
  + resource "terraform_data" "after" {
      + id               = (known after apply)
      + triggers_replace = [
          + (sensitive value),
        ]
    }

  # terraform_data.before will be created
  + resource "terraform_data" "before" {
      + id               = (known after apply)
      + triggers_replace = [
          + "initial",
        ]
    }

Plan: 3 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + resource_value = "initial"

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

terraform_data.before: Creating...
terraform_data.before: Provisioning with 'local-exec'...
terraform_data.before (local-exec): Executing: ["/bin/sh" "-c" "echo \"$(date): before\""]
terraform_data.before (local-exec): Tue Feb 24 09:54:40 CST 2026: before
terraform_data.before: Creation complete after 0s [id=4e74f454-b32a-67fb-1c24-26ccb80f3bc6]
aws_ssm_parameter.this: Creating...
aws_ssm_parameter.this: Creation complete after 0s [id=/terraform_data/trigger]
terraform_data.after: Creating...
terraform_data.after: Provisioning with 'local-exec'...
terraform_data.after (local-exec): Executing: ["/bin/sh" "-c" "echo \"$(date): after\""]
terraform_data.after (local-exec): Tue Feb 24 09:54:40 CST 2026: after
terraform_data.after: Creation complete after 0s [id=9c6d30a9-99c4-b5bf-8bad-7f8d04939e99]

Apply complete! Resources: 3 added, 0 changed, 0 destroyed.

Outputs:

resource_value = "initial"
```

**Update**

```sh
$ terraform apply -var trigger=update
terraform_data.before: Refreshing state... [id=4e74f454-b32a-67fb-1c24-26ccb80f3bc6]
aws_ssm_parameter.this: Refreshing state... [id=/terraform_data/trigger]
terraform_data.after: Refreshing state... [id=9c6d30a9-99c4-b5bf-8bad-7f8d04939e99]

Terraform used the selected providers to generate the following execution plan. Resource actions are indicated
with the following symbols:
  ~ update in-place
-/+ destroy and then create replacement

Terraform will perform the following actions:

  # aws_ssm_parameter.this will be updated in-place
  ~ resource "aws_ssm_parameter" "this" {
        id              = "/terraform_data/trigger"
        name            = "/terraform_data/trigger"
        tags            = {}
      ~ value           = (sensitive value)
      ~ version         = 1 -> (known after apply)
        # (11 unchanged attributes hidden)
    }

  # terraform_data.after must be replaced
-/+ resource "terraform_data" "after" {
      ~ id               = "9c6d30a9-99c4-b5bf-8bad-7f8d04939e99" -> (known after apply)
      ~ triggers_replace = [
          ~ (sensitive value),
        ]
    }

  # terraform_data.before must be replaced
-/+ resource "terraform_data" "before" {
      ~ id               = "4e74f454-b32a-67fb-1c24-26ccb80f3bc6" -> (known after apply)
      ~ triggers_replace = [
          ~ "initial" -> "update",
        ]
    }

Plan: 2 to add, 1 to change, 2 to destroy.

Changes to Outputs:
  ~ resource_value = "initial" -> "update"

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

terraform_data.after: Destroying... [id=9c6d30a9-99c4-b5bf-8bad-7f8d04939e99]
terraform_data.after: Destruction complete after 0s
terraform_data.before: Destroying... [id=4e74f454-b32a-67fb-1c24-26ccb80f3bc6]
terraform_data.before: Destruction complete after 0s
terraform_data.before: Creating...
terraform_data.before: Provisioning with 'local-exec'...
terraform_data.before (local-exec): Executing: ["/bin/sh" "-c" "echo \"$(date): before\""]
terraform_data.before (local-exec): Tue Feb 24 09:56:07 CST 2026: before
terraform_data.before: Creation complete after 0s [id=c4ba7d30-5f1d-ac65-ab92-58628393ef81]
aws_ssm_parameter.this: Modifying... [id=/terraform_data/trigger]
aws_ssm_parameter.this: Modifications complete after 0s [id=/terraform_data/trigger]
terraform_data.after: Creating...
terraform_data.after: Provisioning with 'local-exec'...
terraform_data.after (local-exec): Executing: ["/bin/sh" "-c" "echo \"$(date): after\""]
terraform_data.after (local-exec): Tue Feb 24 09:56:08 CST 2026: after
terraform_data.after: Creation complete after 0s [id=04fa1dad-5614-8bfb-0465-60ef2a62001b]

Apply complete! Resources: 2 added, 1 changed, 2 destroyed.

Outputs:

resource_value = "update"
```

### Example Output (Terraform Action)

**Create**

```sh
$ terraform apply
Terraform used the selected providers to generate the following execution plan. Resource actions are
indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # aws_ssm_parameter.this will be created
  + resource "aws_ssm_parameter" "this" {
      + arn            = (known after apply)
      + data_type      = (known after apply)
      + has_value_wo   = (known after apply)
      + id             = (known after apply)
      + insecure_value = (known after apply)
      + key_id         = (known after apply)
      + name           = "/terraform_action/before_after"
      + region         = "us-east-1"
      + tags_all       = (known after apply)
      + tier           = (known after apply)
      + type           = "String"
      + value          = (sensitive value)
      + value_wo       = (write-only attribute)
      + version        = (known after apply)
    }

    # Actions to be invoked before this change in order:
    action "local_command" "before" {
        config {
            arguments = [
                "before_script.sh",
            ]
            command   = "bash"
        }
    }


    # Actions to be invoked after this change in order:
    action "local_command" "after" {
        config {
            arguments = [
                "after_script.sh",
            ]
            command   = "bash"
        }
    }


Plan: 1 to add, 0 to change, 0 to destroy. Actions: 2 to invoke.

Changes to Outputs:
  + resource_value = "initial"

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

Action started: action.local_command.before (triggered by aws_ssm_parameter.this)
Action action.local_command.before (triggered by aws_ssm_parameter.this): 

Tue Feb 24 09:59:44 CST 2026: before


Action complete: action.local_command.before (triggered by aws_ssm_parameter.this)
aws_ssm_parameter.this: Creating...
aws_ssm_parameter.this: Creation complete after 1s [id=/terraform_action/before_after]
Action started: action.local_command.after (triggered by aws_ssm_parameter.this)
Action action.local_command.after (triggered by aws_ssm_parameter.this): 

Tue Feb 24 09:59:44 CST 2026: after


Action complete: action.local_command.after (triggered by aws_ssm_parameter.this)

Apply complete! Resources: 1 added, 0 changed, 0 destroyed. Actions: 2 invoked.

Outputs:

resource_value = "initial"
```

**Update**

```sh
$ terraform apply -var trigger=update
aws_ssm_parameter.this: Refreshing state... [id=/terraform_action/before_after]

Terraform used the selected providers to generate the following execution plan. Resource actions are
indicated with the following symbols:
  ~ update in-place

Terraform will perform the following actions:

  # aws_ssm_parameter.this will be updated in-place
  ~ resource "aws_ssm_parameter" "this" {
        id              = "/terraform_action/before_after"
        name            = "/terraform_action/before_after"
        tags            = {}
      ~ value           = (sensitive value)
      ~ version         = 1 -> (known after apply)
        # (11 unchanged attributes hidden)
    }

    # Actions to be invoked before this change in order:
    action "local_command" "before" {
        config {
            arguments = [
                "before_script.sh",
            ]
            command   = "bash"
        }
    }


    # Actions to be invoked after this change in order:
    action "local_command" "after" {
        config {
            arguments = [
                "after_script.sh",
            ]
            command   = "bash"
        }
    }


Plan: 0 to add, 1 to change, 0 to destroy. Actions: 2 to invoke.

Changes to Outputs:
  ~ resource_value = "initial" -> "update"

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

Action started: action.local_command.before (triggered by aws_ssm_parameter.this)
Action action.local_command.before (triggered by aws_ssm_parameter.this): 

Tue Feb 24 10:00:01 CST 2026: before


Action complete: action.local_command.before (triggered by aws_ssm_parameter.this)
aws_ssm_parameter.this: Modifying... [id=/terraform_action/before_after]
aws_ssm_parameter.this: Modifications complete after 0s [id=/terraform_action/before_after]
Action started: action.local_command.after (triggered by aws_ssm_parameter.this)
Action action.local_command.after (triggered by aws_ssm_parameter.this): 

Tue Feb 24 10:00:01 CST 2026: after


Action complete: action.local_command.after (triggered by aws_ssm_parameter.this)

Apply complete! Resources: 0 added, 1 changed, 0 destroyed. Actions: 2 invoked.

Outputs:

resource_value = "update"
```
