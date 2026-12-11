# Lets GitHub Actions in this repo get short-lived AWS credentials, so no AWS
# keys need to be stored in GitHub.
#
# Bootstrap: apply this once from your own machine. CI can use it after that.

locals {
  # The repo uses GitHub's immutable OIDC subject format, which includes the
  # owner and repo IDs so a renamed or recreated repo can't match. See:
  #   gh api repos/Weastie/selfhosted/actions/oidc/customization/sub
  github_oidc_sub_prefix = "repo:Weastie@10120941/selfhosted@1346772197"
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_plan_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only pull_request jobs and pushes to main in this repo. GitHub does not
    # issue OIDC tokens to pull requests from forks.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${local.github_oidc_sub_prefix}:pull_request",
        "${local.github_oidc_sub_prefix}:ref:refs/heads/main",
      ]
    }
  }
}

# Read-only: enough for `tofu plan` to read state and refresh resources.
# Applying will need a separate role with write access.
resource "aws_iam_role" "github_plan" {
  name               = "github-actions-plan"
  assume_role_policy = data.aws_iam_policy_document.github_plan_trust.json
}

resource "aws_iam_role_policy_attachment" "github_plan_readonly" {
  role       = aws_iam_role.github_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

output "github_plan_role_arn" {
  value = aws_iam_role.github_plan.arn
}

# Apply role for the Proxmox project. Only usable by jobs in the `proxmox`
# GitHub Environment, which only allows deployments from main. Its only AWS
# access is the Proxmox state file and its lock; Proxmox access itself comes
# from the environment's token.
data "aws_iam_policy_document" "github_proxmox_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.github_oidc_sub_prefix}:environment:proxmox"]
    }
  }
}

data "aws_iam_policy_document" "github_proxmox_state" {
  statement {
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::terraform-state-087886048731-us-east-1-an"]
  }

  statement {
    effect  = "Allow"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [
      "arn:aws:s3:::terraform-state-087886048731-us-east-1-an/proxmox",
      "arn:aws:s3:::terraform-state-087886048731-us-east-1-an/proxmox.tflock",
    ]
  }
}

resource "aws_iam_role" "github_proxmox" {
  name               = "github-actions-proxmox"
  assume_role_policy = data.aws_iam_policy_document.github_proxmox_trust.json
}

resource "aws_iam_role_policy" "github_proxmox_state" {
  name   = "proxmox-state"
  role   = aws_iam_role.github_proxmox.name
  policy = data.aws_iam_policy_document.github_proxmox_state.json
}

output "github_proxmox_role_arn" {
  value = aws_iam_role.github_proxmox.arn
}
