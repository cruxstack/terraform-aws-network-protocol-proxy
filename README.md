# terraform-aws-network-protocol-proxy

Terraform module to run a TCP proxy on AWS: HAProxy on an EC2 Auto Scaling
group behind a Network Load Balancer, forwarding one port to a target you
choose.

## Features

- Reach a host such as a database through a stable load balancer endpoint
- Internal or internet-facing, with optional Elastic IPs
- Optional VPC endpoint service to share the proxy over PrivateLink
- Targets can be DNS names, re-resolved as their addresses change
- Spot instances by default, across a mix of small instance types
- Shell access through SSM Session Manager, with no SSH keys needed

## Usage

```hcl
module "network_protocol_proxy" {
  source = "github.com/cruxstack/terraform-aws-network-protocol-proxy?ref=v0.x.x"

  vpc_id                 = "vpc-0123456789abcdef0"
  vpc_private_subnet_ids = ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"]

  proxies = {
    default = {
      target        = "db.internal.example.com:5432"
      listener_port = 5432
      listener_allowed_cidrs = [
        { cidr = "10.0.0.0/16", description = "vpc" },
      ]
    }
  }

  aws_account_id    = "123456789012"
  aws_kv_namespace  = "example"
  aws_region_name   = "us-east-1"
  experimental_mode = false
}
```

`aws_account_id`, `aws_kv_namespace` and `aws_region_name` are required but
not used. The instances run in `vpc_private_subnet_ids` without public IPs and
need outbound access to install HAProxy.

## Inputs

This module also accepts the [`cloudposse/label/null`](https://registry.terraform.io/modules/cloudposse/label/null/latest) context inputs, such as `name`, `tags` and `context`.

| Name | Description | Type | Default | Required |
| --- | --- | --- | --- | --- |
| `proxies` | Configuration of the proxy. | `object` | n/a | yes |
| `vpc_id` | ID of the VPC. | `string` | n/a | yes |
| `vpc_private_subnet_ids` | IDs of private subnets. | `list(string)` | `[]` | no |
| `aws_account_id` | AWS account ID. | `string` | n/a | yes |
| `aws_kv_namespace` | AWS key-value namespace. | `string` | n/a | yes |
| `aws_region_name` | AWS region name. | `string` | n/a | yes |
| `experimental_mode` | Toggle for experimental mode. | `bool` | n/a | yes |
| `public_accessible` | Toggle whether the NLB is publicly accessible. | `bool` | `false` | no |
| `vpc_public_subnet_ids` | IDs of the public subnets. Only used if publicly accessible. | `list(string)` | `[]` | no |
| `eip_allocation_ids` | Optional list of EIPs for NLB if it is publicly accessible. | `list(string)` | `[]` | no |
| `vpc_endpoint_service` | Configuration for AWS VPC endpoint service. | `object` | `{}` | no |
| `capacity` | Autoscaling group capacity configuration. | `object` | `{}` | no |
| `instance_types` | List of instance types and their weighted capacity to be used. | `list(object)` | `[...]` | no |
| `spot` | Configuration of spot instances. | `object` | `{}` | no |
| `ami` | AMI ID to launch instances with. Accepts an explicit `ami-*` ID or a `resolve:ssm:*` reference that EC2 resolves at instance launch time. Defaults to the latest Amazon Linux 2023 AMI resolved at apply time when empty. | `string` | `""` | no |
| `key_name` | Name of existing SSH key to be assigned to instances. | `string` | `""` | no |
| `vpc_security_group_ids` | IDs of security groups to attach to the EC2 instances. | `list(string)` | `[]` | no |
| `ssm_sessions` | SSM Session Manager configuration with optional bucket for session logs. | `object` | `{}` | no |

See the [registry](https://registry.terraform.io/modules/cruxstack/network-protocol-proxy/aws/latest?tab=inputs)
for every input.

## Outputs

| Name | Description |
| --- | --- |
| `nlb_dns_name` | DNS name of the network load balancer (NLB). |

## How it works

- `proxies` takes one proxy, `default`. HAProxy on each instance listens on
  its `listener_port` and forwards TCP to its `target`, a `host:port`. A host
  name is resolved through the VPC's DNS resolver.
- The load balancer listens on the same port and sends traffic to the
  instances. It is internal, in `vpc_private_subnet_ids`, unless
  `public_accessible` puts it in `vpc_public_subnet_ids`.
- One security group, on the load balancer and the instances, allows the
  listener port from each `listener_allowed_cidrs` entry and all traffic
  within the group.
- `capacity` defaults to a minimum of 1 and a maximum of 3 instances. They
  use spot capacity unless `spot.enabled` is `false`, and are replaced after
  7 days.
- Instance logs go to a CloudWatch log group named after the module, kept for
  180 days.

`experimental_mode = true` is meant for testing. It turns off the load
balancer's deletion protection, lets an instance refresh replace every
instance at once, and keeps logs for 90 days.

## VPC endpoint service

Set `vpc_endpoint_service.enabled` to put the load balancer behind a VPC
endpoint service, and list the principals that may connect in
`allowed_principals`. `auto_accept_enabled` is passed to the service's
`acceptance_required`, so `true` means each connection must be accepted by
hand.

## License

Apache-2.0. See [LICENSE](LICENSE).
