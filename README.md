# ☸️ Kubernetes **Role** Terraform Module

> Provisions a namespaced RBAC `kubernetes_role_v1` or, opt-in, a cluster-scoped
> `kubernetes_cluster_role_v1` — two mutually exclusive resources selected by one boolean — with a
> typed `metadata` object and a `for_each` `rules` collection. Targets `hashicorp/kubernetes ~> 3.2`.

## Badge row

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC)
![Provider](https://img.shields.io/badge/kubernetes-~%3E3.2-326CE5)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Module Type](https://img.shields.io/badge/type-standalone-8957E5)
![Resources](https://img.shields.io/badge/resources-2_keystones_1_of_2_selected-2E7D32)
![Posture](https://img.shields.io/badge/posture-plan--only-1A2C4E)

## 🧩 Overview

- Manages exactly one of two mutually exclusive keystone resources, both named `this`:
 `kubernetes_role_v1` (namespaced, the default) or `kubernetes_cluster_role_v1` (cluster-scoped),
 selected by the `cluster_scoped` boolean via `count` (0/1) on each resource block.
- Exposes a typed `metadata` object (`name`, `namespace`, `labels`, `annotations`) whose
 `namespace` field is cross-validated against `cluster_scoped`: required when `false`, must be
 null when `true`.
- Exposes a `rules` `for_each` map, keyed by a caller-assigned label, rendering one `dynamic "rule"`
 block into whichever keystone was selected.
- Does **not** create a Namespace, a ServiceAccount, or a RoleBinding/ClusterRoleBinding — those are
 deliberately separate sibling modules composed against this module's outputs.
- Does **not** model `kubernetes_cluster_role_v1`'s optional `aggregation_rule` block — see Design
 Principles / SCOPE.md.

> 💡 **Why it matters:** Role vs. ClusterRole are genuinely separate resource types in the live
> `hashicorp/kubernetes ~> 3.2` schema, not one resource with a scope flag — confirmed against
> the live provider schema for both. Secure-by-default per this suite's RBAC-scope convention, this module
> defaults to the namespaced, least-privilege `Role`; a caller must explicitly set
> `cluster_scoped = true` to get cluster-wide scope.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits

```mermaid
flowchart LR
 NS["terraform-kubernetes-namespace"]:::sibling
 ROLE["terraform-kubernetes-role"]:::thisModule
 K8SROLE["Kubernetes Role / ClusterRole (cluster object)"]:::keystone
 RB["terraform-kubernetes-role-binding"]:::sibling
 SA["terraform-kubernetes-service-account"]:::sibling

 NS -->|"name to metadata.namespace (when cluster_scoped = false)"| ROLE
 ROLE -->|"creates"| K8SROLE
 ROLE -->|"name + kind to role_ref"| RB
 SA -.->|"name + namespace to subjects (sibling input, not from this module)"| RB

 classDef thisModule fill:#326CE5,color:#FFFFFF,stroke:#1A2C4E,stroke-width:2px
 classDef keystone fill:#1A2C4E,color:#FFFFFF,stroke:#1A2C4E,stroke-width:2px
 classDef sibling fill:#E8EAED,color:#1A2C4E,stroke:#9AA5B1,stroke-width:1px
```

*Validated via the Mermaid Chart MCP before embedding (`valid: true`).* `terraform-kubernetes-role-binding`
is authored immediately after this module (recommended authoring order position 4) specifically so
it can reference this module's `name`/`kind` outputs as a real sibling, not a hypothetical, in its
own examples.

## 🧬 What this builds

```mermaid
flowchart TB
 subgraph MOD["terraform-kubernetes-role"]
 CS["var.cluster_scoped: bool"]
 META["var.metadata: name, namespace, labels, annotations"]
 RULES["var.rules: for_each map keyed by caller label"]
 R1["kubernetes_role_v1.this (count = cluster_scoped ? 0: 1)"]:::keystone
 R2["kubernetes_cluster_role_v1.this (count = cluster_scoped ? 1: 0)"]:::keystone
 CS -->|"selects"| R1
 CS -->|"selects"| R2
 META --> R1
 META -->|"namespace omitted"| R2
 RULES -->|"dynamic rule (Set of String fields)"| R1
 RULES -->|"dynamic rule (List of String fields)"| R2
 end

 style MOD fill:#326CE5,color:#FFFFFF,stroke:#1A2C4E,stroke-width:2px

 R1 -->|"id / uid / name / namespace / kind=Role"| OUT["outputs: id, uid, name, namespace, kind, labels, annotations"]:::io
 R2 -->|"id / uid / name / kind=ClusterRole"| OUT

 OUT -->|"name + kind consumed as role_ref"| SIB["terraform-kubernetes-role-binding"]:::sibling

 classDef keystone fill:#1A2C4E,color:#FFFFFF,stroke:#1A2C4E,stroke-width:2px
 classDef io fill:#F5F6F7,color:#1A2C4E,stroke:#9AA5B1,stroke-width:1px
 classDef sibling fill:#E8EAED,color:#1A2C4E,stroke:#9AA5B1,stroke-width:1px
```

*Validated via the Mermaid Chart MCP before embedding (`valid: true`).* The either/or shape is
structural, not cosmetic: exactly one of `kubernetes_role_v1.this` / `kubernetes_cluster_role_v1.this`
has `count = 1` for any given module call — the other always has `count = 0` and does not exist in
state.

**Resource inventory:** 2 candidate keystone resources (`kubernetes_role_v1.this`,
`kubernetes_cluster_role_v1.this`), exactly one of which is ever actually created; 1 `for_each`
child collection (`rules`, rendered as a `dynamic "rule"` block on whichever keystone is active).

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/kubernetes` | `~> 3.2` (installed during validation: `3.2.1`) |
| Provider configuration | None in this module — the caller configures cluster auth (`host`/`exec`/`config_path`) at the root module |

**Schema notes that bite** (verified against the live `hashicorp/kubernetes ~> 3.2` schema
for both `kubernetes_role_v1` and `kubernetes_cluster_role_v1`):

- `metadata.name` is force-new on both resources; `metadata.namespace` is additionally force-new on
 `kubernetes_role_v1`. There is no in-place rename or namespace move for either resource.
- The two resources' `rule` blocks are **not** schema-identical. `kubernetes_role_v1` requires
 non-empty `api_groups`, `resources`, and `verbs` (each a required `Set of String`; the `rule`
 block itself is `Min:1`), and has no `non_resource_urls` field at all. `kubernetes_cluster_role_v1`
 requires only `verbs` (a required `List of String`); `api_groups`, `resources`, `resource_names`,
 and `non_resource_urls` are all optional `List of String` fields, and the `rule` block itself is
 optional (a ClusterRole can rely entirely on the unmodeled `aggregation_rule` block instead).
- **Optional-but-not-empty gotcha, confirmed by a sanity-check `terraform plan` against this
 module:** `kubernetes_cluster_role_v1`'s Optional list/set rule fields reject an explicit empty
 list (`[]`) at plan time with `"requires 1 item minimum"`, even though omitting the attribute
 entirely (`null`) is legal. `main.tf` null's-out every such field when a caller's `rules` entry
 leaves it empty — see Architecture Notes.
- **Cosmetic-only display gotcha, also confirmed by the same sanity check:** a `Set of String`
 attribute (e.g. `api_groups = [""]` for the core API group) can render as `[+ null,]` in
 `terraform plan`'s colored CLI diff even though the underlying JSON plan value is the correct
 `[""]` — this is a Terraform CLI diff-rendering artifact for empty-string set elements, not a bug
 in this module or a sign the value was lost. Confirm with `terraform show -json` if in doubt.
- Neither resource's schema defines a `timeouts` block — none is modeled in this module.

## 🔑 Required RBAC Permissions

Namespaced `Role` granting `get, list, watch, create, update, patch, delete` on `roles`
(`rbac.authorization.k8s.io` API group), scoped to the target namespace, for the default
`cluster_scoped = false` variant. A `ClusterRole` granting the equivalent verbs on `clusterroles`
(cluster-scoped) is required instead when `cluster_scoped = true`. Kubernetes' RBAC API additionally
enforces a self-escalation check independent of these object-level verbs — the identity Terraform
runs as must already hold every permission a rule in `rules` grants, or the API server rejects the
create/update at apply time, a check `plan` cannot perform. See `SCOPE.md`.

## Kubernetes Prerequisites

The namespaced `kubernetes_role_v1` variant requires its target namespace to already exist (created
by `terraform-kubernetes-namespace` in a preceding run); not applicable when `cluster_scoped = true`. No
CRD or admission controller dependency exists for either resource. See `SCOPE.md`.

## 📁 Module Structure

```
terraform-kubernetes-role/
├── providers.tf # Terraform/provider version pins; no provider "kubernetes" {} block
├── variables.tf # cluster_scoped, metadata, rules
├── main.tf # kubernetes_role_v1.this (count) / kubernetes_cluster_role_v1.this (count)
├── outputs.tf # id, uid, name, namespace, kind, labels, annotations
├── README.md # this file
├── SCOPE.md # RBAC, prerequisites, consumes/emits, provider gotchas
└── examples/
```

## ⚙️ Quick Start

The caller configures the `kubernetes` provider block (including `exec` auth) before invoking this
module — this module never configures its own provider.

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "pod-reader"
    namespace = "payments-platform"
  }

  rules = {
    read_pods = {
      api_groups = [""]
      resources  = ["pods"]
      verbs      = ["get", "list", "watch"]
    }
  }
}
```

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `metadata.namespace` | `optional(string)` (required unless `cluster_scoped = true`) | `terraform-kubernetes-namespace` (`name` output) |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Terraform resource id (apiVersion/kind/name) — **primary_output** | any module or audit tooling cross-referencing this Role/ClusterRole |
| `uid` | Kubernetes API server UID, survives a Terraform-side replace | audit/observability tooling |
| `name` | `metadata.name` of the created Role/ClusterRole | `terraform-kubernetes-role-binding`'s `role_ref.name` input |
| `namespace` | `metadata.namespace` (always `null` when `cluster_scoped = true`) | callers confirming which namespace a namespaced Role landed in |
| `kind` | literal `"Role"` or `"ClusterRole"`, reflecting which resource `cluster_scoped` selected | `terraform-kubernetes-role-binding`'s `role_ref.kind` input |
| `labels` | rendered `metadata.labels` map | callers verifying applied labels |
| `annotations` | rendered `metadata.annotations` map | callers verifying applied annotations |

## 📚 Example Library

<details><summary><strong>1 · Minimal namespaced Role</strong></summary>

The smallest valid call for the default, namespaced posture.

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "pod-reader"
    namespace = "reporting"
  }

  rules = {
    read_pods = {
      api_groups = [""]
      resources  = ["pods"]
      verbs      = ["get", "list", "watch"]
    }
  }
}
```

> ℹ️ `api_groups = [""]` denotes the Kubernetes "core" API group — the same empty-string convention
> used in raw Kubernetes YAML manifests.
</details>

<details><summary><strong>2 · Namespaced Role with multiple rules</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "app-operator"
    namespace = "lending-platform"
  }

  rules = {
    manage_pods = {
      api_groups = [""]
      resources  = ["pods"]
      verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
    }
    read_configmaps = {
      api_groups = [""]
      resources  = ["configmaps"]
      verbs      = ["get", "list", "watch"]
    }
  }
}
```

> 💡 `rules` map keys (`manage_pods`, `read_configmaps`) are caller-side organizational labels only —
> the Kubernetes API never sees them. See Architecture Notes.
</details>

<details><summary><strong>3 · Role scoped to a named resource via resource_names</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "secret-reader-scoped"
    namespace = "payments-platform"
  }

  rules = {
    read_one_secret = {
      api_groups     = [""]
      resources      = ["secrets"]
      resource_names = ["payments-db-credentials"]
      verbs          = ["get"]
    }
  }
}
```

> 🔒 Scoping via `resource_names` is the least-privilege pattern for Secret access — prefer this over
> a blanket `get` on all `secrets` in the namespace wherever the caller only needs one named Secret.
</details>

<details><summary><strong>4 · Role granting access across an apps/batch workload API group</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "job-launcher"
    namespace = "batch-processing"
  }

  rules = {
    manage_jobs = {
      api_groups = ["batch"]
      resources  = ["jobs", "cronjobs"]
      verbs      = ["get", "list", "watch", "create", "delete"]
    }
  }
}
```
</details>

<details><summary><strong>5 · Role with labels and annotations</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "risk-analytics-reader"
    namespace = "risk-analytics"
    labels = {
      "team" = "risk"
    }
    annotations = {
      "owner" = "risk-eng@financialpartners.com"
    }
  }

  rules = {
    read_workloads = {
      api_groups = ["", "apps"]
      resources  = ["pods", "deployments"]
      verbs      = ["get", "list", "watch"]
    }
  }
}
```
</details>

<details><summary><strong>6 · Wildcard verbs — use sparingly</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "namespace-admin"
    namespace = "sandbox"
  }

  rules = {
    full_access = {
      api_groups = ["", "apps", "batch"]
      resources  = ["*"]
      verbs      = ["*"]
    }
  }
}
```

> ⚠️ `verbs = ["*"]` is accepted by this module's validation (`*` is the documented Kubernetes RBAC
> wildcard for "all verbs") but grants broad permission — reserve this for non-production sandboxes,
> never a namespace touching member/borrower PII.
</details>

<details><summary><strong>7 · Minimal cluster-scoped ClusterRole</strong></summary>

```hcl
module "cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name = "node-reader"
  }

  rules = {
    read_nodes = {
      resources = ["nodes"]
      verbs     = ["get", "list", "watch"]
    }
  }
}
```

> 💡 `api_groups` is omitted entirely here — it is optional on `kubernetes_cluster_role_v1` and
> defaults to the core group when unset, unlike `kubernetes_role_v1` where it is required.
</details>

<details><summary><strong>8 · ClusterRole with a non-resource-URL rule</strong></summary>

```hcl
module "cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name = "health-checker"
  }

  rules = {
    check_healthz = {
      non_resource_urls = ["/healthz", "/healthz/*"]
      verbs             = ["get"]
    }
  }
}
```

> ℹ️ `non_resource_urls` is a `kubernetes_cluster_role_v1`-only field — this module's `validation {}`
> block rejects a non-empty `non_resource_urls` on any rule when `cluster_scoped = false`, since
> `kubernetes_role_v1` has no such field.
</details>

<details><summary><strong>9 · ClusterRole combining resource rules and non-resource-URL rules</strong></summary>

```hcl
module "cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name = "cluster-observer"
  }

  rules = {
    read_nodes = {
      resources = ["nodes", "namespaces"]
      verbs     = ["get", "list", "watch"]
    }
    check_metrics_endpoint = {
      non_resource_urls = ["/metrics"]
      verbs             = ["get"]
    }
  }
}
```
</details>

<details><summary><strong>10 · ClusterRole with resource_names for a scoped cluster-wide read</strong></summary>

```hcl
module "cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name = "priorityclass-reader-scoped"
  }

  rules = {
    read_one_priorityclass = {
      api_groups     = ["scheduling.k8s.io"]
      resources      = ["priorityclasses"]
      resource_names = ["business-critical"]
      verbs          = ["get"]
    }
  }
}
```
</details>

<details><summary><strong>11 · Invalid — mixing namespace with cluster_scoped = true (plan-time rejection)</strong></summary>

```hcl
module "cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name      = "bad-example"
    namespace = "should-not-be-here" # rejected by this module's validation {} block
  }

  rules = {
    read_nodes = {
      resources = ["nodes"]
      verbs     = ["get"]
    }
  }
}
```

> ⚠️ This fails `terraform validate`/`plan` immediately with this module's own `validation {}`
> error, not an apply-time Kubernetes API error — the cross-field constraint is enforced entirely by
> the type system layer this library is built on, before any API call is made.
</details>

<details><summary><strong>12 · Invalid — Role rule missing required api_groups/resources (plan-time rejection)</strong></summary>

```hcl
module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "bad-example"
    namespace = "sandbox"
  }

  rules = {
    incomplete = {
      verbs = ["get"] # rejected: api_groups and resources are required on kubernetes_role_v1
    }
  }
}
```

> ⚠️ Rejected by this module's `validation {}` block (`cluster_scoped = false` requires non-empty
> `api_groups`/`resources` on every rule) rather than reaching `terraform plan` and failing against
> the live `kubernetes_role_v1` schema's own `Min:1` Set constraint.
</details>

<details><summary><strong>13 · Multiple namespaced Roles via a caller-side for_each</strong></summary>

This module itself has no top-level `for_each` (only the `rules` child collection is `for_each`),
but the caller can wrap the module call to provision several Roles from one map.

```hcl
locals {
  team_roles = {
    lending = {
      namespace = "lending-platform"
      resources = ["pods", "configmaps"]
    }
    risk = {
      namespace = "risk-analytics"
      resources = ["pods"]
    }
  }
}

module "team_reader_roles" {
  source   = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"
  for_each = local.team_roles

  metadata = {
    name      = "team-reader"
    namespace = each.value.namespace
  }

  rules = {
    read = {
      api_groups = [""]
      resources  = each.value.resources
      verbs      = ["get", "list", "watch"]
    }
  }
}
```
</details>

<details><summary><strong>14 · Empty rules map on a ClusterRole (legal, non-functional by itself)</strong></summary>

```hcl
module "empty_cluster_role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  cluster_scoped = true

  metadata = {
    name = "placeholder-cluster-role"
  }

  rules = {}
}
```

> ℹ️ Legal because `kubernetes_cluster_role_v1`'s `rule` block has no `Min:1` constraint in the live
> schema (unlike `kubernetes_role_v1`, where this module's `validation {}` block requires at least
> one rule). A ClusterRole with zero rules grants no permissions and is only useful as a placeholder
> or a target for out-of-band `aggregation_rule` management this module does not create — see
> SCOPE.md "Out of scope."
</details>

<details><summary><strong>15 · 🏗️ End-to-end composition — Namespace, Role, and RoleBinding</strong></summary>

```hcl
module "namespace" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-namespace.git?ref=v1.0.0"

  metadata = {
    name = "member-services"
  }
}

module "service_account" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-service-account.git?ref=v1.0.0"

  metadata = {
    name      = "member-services-runtime"
    namespace = module.namespace.name
  }
}

module "role" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role.git?ref=v1.0.0"

  metadata = {
    name      = "member-services-config-reader"
    namespace = module.namespace.name
  }

  rules = {
    read_configmaps = {
      api_groups = [""]
      resources  = ["configmaps"]
      verbs      = ["get", "list", "watch"]
    }
  }
}

module "role_binding" {
  source = "git::https://github.com/microsoftexpert/terraform-kubernetes-role-binding.git?ref=v1.0.0"

  metadata = {
    name      = "member-services-config-reader-binding"
    namespace = module.namespace.name
  }

  role_name = module.role.name
  role_ref  = { kind = module.role.kind }

  subjects = {
    runtime_sa = {
      kind      = "ServiceAccount"
      name      = module.service_account.name
      namespace = module.namespace.name
    }
  }
}
```

> 💡 `module.role.name` and `module.role.kind` feed `terraform-kubernetes-role-binding`'s `role_ref`
> directly — this is the exact composition pattern every caller binding this module's Role to a
> subject follows, and the reason this module's `kind` output exists at all rather than leaving
> callers to hardcode the literal string `"Role"`.
</details>

## 📥 Inputs

| Variable | Type | Default | Required |
|---|---|---|---|
| `cluster_scoped` | `bool` | `false` | no |
| `metadata` | `object({ name = string, namespace = optional(string), labels = optional(map(string), {}), annotations = optional(map(string), {}) })` | — (`name` required; `namespace` conditionally required) | yes |
| `rules` | `map(object({ api_groups = optional(list(string), []), resources = optional(list(string), []), resource_names = optional(list(string), []), non_resource_urls = optional(list(string), []), verbs = list(string) }))` | `{}` | conditionally (at least one entry required when `cluster_scoped = false`) |

<details><summary>Full <code>object</code> schemas</summary>

```hcl
variable "cluster_scoped" {
  type     = bool
  default  = false
  nullable = false
}

variable "metadata" {
  type = object({
    name        = string
    namespace   = optional(string)
    labels      = optional(map(string), {})
    annotations = optional(map(string), {})
  })
  nullable = false

  validation {
    condition     = var.cluster_scoped || (var.metadata.namespace != null && var.metadata.namespace != "")
    error_message = "metadata.namespace is required (non-null, non-empty) when cluster_scoped = false."
  }

  validation {
    condition     = !var.cluster_scoped || var.metadata.namespace == null
    error_message = "metadata.namespace must be omitted (null) when cluster_scoped = true."
  }
}

variable "rules" {
  type = map(object({
    api_groups        = optional(list(string), [])
    resources         = optional(list(string), [])
    resource_names    = optional(list(string), [])
    non_resource_urls = optional(list(string), [])
    verbs             = list(string)
  }))
  default  = {}
  nullable = false

  # See variables.tf for the full set of validation {} blocks: at least one rule when
  # cluster_scoped = false; every rule specifies at least one verb; verbs is restricted to the
  # standard RBAC verb set (get, list, watch, create, update, patch, delete, deletecollection, *);
  # non-empty api_groups/resources required per rule when cluster_scoped = false;
  # non_resource_urls must be empty when cluster_scoped = false.
}
```
</details>

## 🧾 Outputs

| Output | Description | Sensitive |
|---|---|---|
| `id` | Terraform resource id (apiVersion/kind/name) — **primary_output** | no |
| `uid` | Kubernetes API server UID | no |
| `name` | `metadata.name` | no |
| `namespace` | `metadata.namespace` (always `null` when `cluster_scoped = true`) | no |
| `kind` | literal `"Role"` or `"ClusterRole"` | no |
| `labels` | rendered `metadata.labels` map | no |
| `annotations` | rendered `metadata.annotations` map | no |

No output in this module carries Secret data, so none is marked `sensitive`.

## 🧠 Architecture Notes

- `cluster_scoped` selects between `kubernetes_role_v1.this` (`count = cluster_scoped ? 0: 1`) and
 `kubernetes_cluster_role_v1.this` (`count = cluster_scoped ? 1: 0`) — mutually exclusive by
 construction, since the two `count` expressions can never both evaluate to `1`. `outputs.tf` uses
 `one(...)` to pull whichever resource actually exists, and selects on `var.cluster_scoped` (not on
 nullness) so the unresolved side is never dereferenced.
- `rules` is keyed by a caller-assigned label, not a field the Kubernetes API treats as unique — a
 deliberate, documented departure from this catalog's usual for_each-key convention (container/
 volume/env names), because a `rule` block has no natural scalar key and the Kubernetes RBAC API
 imposes no uniqueness constraint across rules (permissions are purely additive). Renaming a map
 key is a no-op to the rendered rule list's content, unlike renaming a container, but it does still
 reorder `main.tf`'s internal iteration — harmless here since rule order carries no RBAC semantics.
- `main.tf` null's-out every optional `rules` field (`api_groups`, `resources`, `resource_names`,
 `non_resource_urls`) when the caller leaves it empty, rather than passing `[]` through. This works
 around a confirmed live-schema quirk: `kubernetes_cluster_role_v1`'s Optional list/set rule fields
 reject an explicit empty list at plan time ("requires 1 item minimum") even though omitting the
 attribute is legal. `kubernetes_role_v1`'s required fields (`api_groups`, `resources`, `verbs`)
 are never empty by construction, since this module's `validation {}` blocks already enforce that;
 only its optional `resource_names` field needs the same null-when-empty treatment.
- `metadata.name` (and `metadata.namespace` on the namespaced variant) is force-new — confirmed
 against the live schema. Toggling `cluster_scoped` is never an in-place conversion between the two
 resources; it is always destroy-one/create-the-other.
- This module does not model `kubernetes_cluster_role_v1`'s `aggregation_rule` block. A caller
 needing cluster-computed rules from label selectors is out of scope for this module — see
 SCOPE.md.

## 🧱 Design Principles

Rows from this suite's secure-defaults convention applicable to this module:

| Concern | Insecure default (upstream API) | This module's default | Opt-out |
|---|---|---|---|
| RBAC scope | N/A | Defaults to a namespaced `Role` (`cluster_scoped = false`), never `ClusterRole`, unless the caller explicitly requests cluster scope | caller sets `cluster_scoped = true` |

No other secure-defaults table row applies directly to this module. The
`automount_service_account_token` row does not apply here — that field lives on
ServiceAccount/Pod specs (see `terraform-kubernetes-service-account`), not on
`kubernetes_role_v1`/`kubernetes_cluster_role_v1`'s schema, which has no such field.

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin `?ref=v1.0.0` in every `source =` line — never a branch. This library is plan-only: a human
applies from CI after review, and no step in authoring this module ever runs `terraform apply`.

## 🧪 Testing

`terraform validate` and `terraform fmt -check` prove HCL syntax, required-field presence, and
`object` type conformance offline — for example, that `metadata.name` is present, that
`metadata.namespace` is null when `cluster_scoped = true`, and that every `rules` entry's `verbs`
is a non-empty list drawn from the enumerated RBAC verb set. They cannot catch: whether the
Terraform execution identity's own RBAC actually permits granting the rules in `rules` (the
self-escalation check, apply time only, see 🔑 Required RBAC Permissions), whether the target
namespace exists for the namespaced variant (apply time only), or whether a rule's `resources`
value names a real API resource on the target cluster (the Kubernetes API accepts any string here
at the object level; an unrecognized resource name simply grants a permission that never matches
anything, which neither `plan` nor `apply` will flag as an error).

## 💬 Example Output

```
$ terraform output
annotations = {}
id = "payments-platform/pod-reader"
kind = "Role"
labels = {}
name = "pod-reader"
namespace = "payments-platform"
uid = "8b2e1f4a-6c3d-4a9e-9f21-1d7c5b3a2e60"
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| **(finalizer)** Namespace hosting this Role is stuck in `Terminating`, and this module's `terraform destroy` hangs as part of a larger namespace teardown | A resource elsewhere in the namespace has a finalizer that never resolves (common with certain admission webhooks or CRD-backed resources) — this failure mode does not apply when `cluster_scoped = true`, since a ClusterRole has no namespace to get stuck terminating | Identify the stuck resource (`kubectl get namespace <ns> -o json` under `status.conditions`); as a last resort, `kubectl patch namespace <ns> -p '{"spec":{"finalizers":[]}}' --type=merge` — this can orphan the resources the finalizer was protecting |
| `terraform plan` shows a Role/ClusterRole replacement (destroy + create) that was not expected | `metadata.name` or `metadata.namespace` was changed — both are force-new with no in-place rename/move in the underlying Kubernetes API | Confirm this is intentional; revert the value if not |
| **(field is immutable)** `terraform apply` fails with a `field is immutable`-class error even though `plan` succeeded | This module's own resources have no such gap — `metadata.name`/`namespace` are the only immutable fields on `kubernetes_role_v1`/`kubernetes_cluster_role_v1`, and both are correctly marked `ForceNew` in the live schema, so `plan` already previews the replace correctly (see the row above). Where this class of error actually surfaces for a Role created by this module is one level downstream: `kubernetes_role_binding_v1`/`kubernetes_cluster_role_binding_v1`'s `role_ref` block is fully immutable per that resource's own schema (confirmed in `terraform-kubernetes-role-binding`'s SCOPE.md) but is not always flagged `ForceNew` the same way | Check `terraform-kubernetes-role-binding`'s own Troubleshooting table if the error names `role_ref`, `roleRef`, or a RoleBinding/ClusterRoleBinding object — it is not an error in this module |
| **(plan succeeds, but the consumer is never actually granted access — this resource's analog to "workload never becomes Ready," since a Role/ClusterRole has no Pod spec of its own to become Ready)** `terraform apply` succeeds and the Role/ClusterRole exists, but a Pod or controller consuming it via a RoleBinding is still denied by the API server | The Terraform execution identity that created this Role/ClusterRole did not itself hold every permission the rules grant, so the object exists but a downstream RoleBinding's self-escalation check rejected the actual grant — a check `plan` cannot preview, exactly analogous to an admission webhook rejecting a Pod spec that a workload module's `plan` also cannot preview | Confirm the Terraform execution identity's own RBAC grants at least the union of every rule in `rules`, per 🔑 Required RBAC Permissions |
| **(drift analog to HPA rewriting spec.replicas — reframed, since HPA does not apply to this resource type at all)** A `kubernetes_cluster_role_v1` created by this module shows unexpected `rule` drift on subsequent `terraform plan` runs | A cluster-side controller or operator is rewriting this ClusterRole's `rule` list outside Terraform's control — the confirmed mechanism in the live schema is `aggregation_rule`-driven rule computation, where the Kubernetes control plane recomputes `rule` from `cluster_role_selectors` matches on an interval. This module does **not** expose `aggregation_rule` (see SCOPE.md "Out of scope"), so this drift can only occur if something outside this module (a separate `kubectl`/`kubernetes_manifest`-managed patch, or a future module revision) has added an `aggregation_rule` to a ClusterRole this module also manages | Do not manage `aggregation_rule` on a ClusterRole this module creates from any out-of-band tool; if aggregated rules are required, treat that ClusterRole as owned entirely outside this module's Terraform state, or use `lifecycle { ignore_changes = [rule] }` at the caller's own risk, per the same pattern this suite documents for HPA/Deployment `replicas` drift |
| `terraform apply` for a `cluster_scoped = true` call fails with `"requires 1 item minimum"` on `rule.N.api_groups`/`resources`/`resource_names`/`non_resource_urls` | A caller edited `main.tf` (or a fork of it) to pass an empty list directly instead of null — this module's shipped `main.tf` already null's-out empty optional fields for exactly this reason | Do not modify `main.tf`'s null-when-empty handling on the ClusterRole's optional rule fields; if seen against the unmodified module, file it as a regression |
| `terraform validate` rejects a call with a `metadata.namespace`/`cluster_scoped` cross-field error | `namespace` was set while `cluster_scoped = true`, or left unset/empty while `cluster_scoped = false` | Set `namespace` only for the namespaced (`cluster_scoped = false`) variant; omit it entirely for `cluster_scoped = true` |

## 🔗 Related Docs

- [`kubernetes_role_v1` provider docs](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/role_v1)
- [`kubernetes_cluster_role_v1` provider docs](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/cluster_role_v1)
- `SCOPE.md` (this module) — RBAC permissions, prerequisites, consumes/emits, provider gotchas
- `terraform-kubernetes-namespace` — namespace this module's `Role` variant is created inside
- `terraform-kubernetes-service-account` — ServiceAccount subjects bound to this module's Role via
 `terraform-kubernetes-role-binding`
- `terraform-kubernetes-role-binding` — joins this module's Role/ClusterRole to subjects
