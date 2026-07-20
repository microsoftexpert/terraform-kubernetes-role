# SCOPE.md — terraform-kubernetes-role

## Design intent
Wraps a single RBAC role object — `kubernetes_role_v1` (namespaced, the default) or
`kubernetes_cluster_role_v1` (cluster-scoped, opt-in via `cluster_scoped = true`) — behind one
module interface, with a typed, validated `metadata` object and a `rules` `for_each` collection.
This is a standalone primitive: it creates no Namespace, no ServiceAccount, and no
RoleBinding/ClusterRoleBinding of its own. The two underlying resources are mutually exclusive per
module instance, selected via `count` (0/1) on each resource block rather than `for_each`, since
Role and ClusterRole can never coexist for one call — the documented exception in this library's
for_each-over-count rule.

## In scope
- `kubernetes_role_v1` (single, keystone `this`, rendered when `cluster_scoped = false` — the
  default, least-privilege posture per this suite's RBAC-scope secure-default convention)
- `kubernetes_cluster_role_v1` (single, keystone `this`, rendered when `cluster_scoped = true`,
  mutually exclusive with the resource above)
- `rules` (`for_each` map, keyed by a caller-assigned rule label — see variables.tf for why this
  differs from this catalog's usual API-uniqueness-derived map keys)

## Out of scope / consumed by reference
- `kubernetes_cluster_role_v1`'s optional `aggregation_rule` block (cluster-side rule computation
  from ClusterRole label selectors) is not modeled by this module. A caller needing an aggregated
  ClusterRole is a candidate for a purpose-built Phase 2 extension, not a flag on this module —
  aggregation changes the resource's operational model (rules are computed by the cluster, not
  supplied directly) enough that folding it into this module's `rules` variable would blur the
  "the type is the contract" contract this catalog is built on.
- The Namespace a namespaced Role lives in — created by `terraform-kubernetes-namespace` (recommended
  authoring order position 1), consumed here by name only via `metadata.namespace`.
- RoleBinding/ClusterRoleBinding — created by `terraform-kubernetes-role-binding` (recommended
  authoring order position 4, authored immediately after this module), which consumes this module's
  `name` and `kind` outputs as its `role_ref`. This module never binds a Role to a subject; it only
  creates the Role/ClusterRole object itself.
- ServiceAccount/User/Group subjects — entirely out of scope here; see
  `terraform-kubernetes-service-account` and `terraform-kubernetes-role-binding`.

## Consumes
| Input | Type | Source module |
|---|---|---|
| metadata.namespace | optional(string) (required unless `cluster_scoped = true`) | `terraform-kubernetes-namespace` (`name` output) |

## 🔑 Required RBAC Permissions
Namespaced Role granting `get, list, watch, create, update, patch, delete` on `roles` in the
`rbac.authorization.k8s.io` API group, scoped to the target namespace, for the `cluster_scoped =
false` (default) variant. A ClusterRole granting the equivalent verbs on `clusterroles`
(cluster-scoped, no namespace) is required instead when `cluster_scoped = true`. Kubernetes' RBAC
API additionally enforces a self-escalation check independent of these object-level verbs: **the
identity Terraform runs as must already hold every permission a rule in `rules` grants**, or the API
server rejects the create/update at apply time — a check Terraform cannot perform at `plan` time,
since it depends on the live cluster's current RBAC state, not on anything visible in the HCL.

## Kubernetes Prerequisites
The namespaced `kubernetes_role_v1` variant requires its target namespace to already exist (created
by `terraform-kubernetes-namespace` in a preceding run, per recommended authoring order position 1);
not applicable when `cluster_scoped = true`. No CRD or admission controller dependency exists for
either resource — Role and ClusterRole are core, always-present RBAC API objects on every conformant
Kubernetes cluster with RBAC enabled (the near-universal default since Kubernetes 1.6).

## Emits
| Output | Description | Consumed by |
|---|---|---|
| id | Terraform resource id (apiVersion/kind/name) — primary_output | any module or audit tooling cross-referencing this Role/ClusterRole |
| uid | Kubernetes API server UID, survives Terraform-side replace | audit/observability tooling |
| name | metadata.name of the created Role/ClusterRole | `terraform-kubernetes-role-binding`'s `role_ref.name` input |
| namespace | metadata.namespace (always null when `cluster_scoped = true`) | callers confirming which namespace a namespaced Role landed in |
| kind | literal `Role` or `ClusterRole`, reflecting which resource `cluster_scoped` selected | `terraform-kubernetes-role-binding`'s `role_ref.kind` input |
| labels | rendered metadata.labels map | callers verifying applied labels |
| annotations | rendered metadata.annotations map | callers verifying applied annotations |

## Provider gotchas
- `metadata.name` (and `metadata.namespace` for the namespaced variant) is force-new — confirmed
  against the live schema. There is no in-place rename for either resource in the Kubernetes API.
- `rule` is schema-asymmetric between the two resources (confirmed against the live provider schema):
  `kubernetes_role_v1` requires non-empty `api_groups`, `resources`, and `verbs` (`Set of String`,
  Min:1 on the `rule` block itself) and has no `non_resource_urls` field at all;
  `kubernetes_cluster_role_v1` requires only `verbs` (`List of String`), with `api_groups`,
  `resources`, `resource_names`, and `non_resource_urls` all optional, and the `rule` block itself is
  optional (a ClusterRole can rely entirely on `aggregation_rule` instead — not modeled here).
- A confirmed live-schema quirk this module's `main.tf` works around: `kubernetes_cluster_role_v1`'s
  Optional list/set rule fields (`api_groups`, `resources`, `resource_names`, `non_resource_urls`)
  reject an explicit empty list (`[]`) at plan time with "requires 1 item minimum," even though
  omitting the attribute entirely (`null`) is legal. `main.tf` null's-out every such field when the
  caller's `rules` entry leaves it empty, rather than passing `[]` through directly.
- Toggling `cluster_scoped` after creation is never an in-place conversion — Terraform destroys
  whichever resource was previously selected and creates the other, because there is no Kubernetes
  API "convert a Role into a ClusterRole" primitive.
- The RBAC self-escalation-prevention check described in "Required RBAC Permissions" above is an
  apply-time-only failure mode — `plan` cannot detect it.

## Design decisions
`rules` is a `for_each` map keyed by a caller-assigned label, not a field the Kubernetes API treats
as unique — unlike this catalog's container/volume/env pattern, a `rule` block has no natural scalar
key (`api_groups`/`resources`/`verbs` are all sets/lists), and the Kubernetes RBAC API imposes no
uniqueness constraint across rules at all, since permissions are purely additive. The label exists
solely so adding or removing one rule doesn't reindex the others; it carries no meaning to the
Kubernetes API. `cluster_scoped` is modeled as a boolean selecting between two mutually exclusive
resources via `count` (0 or 1) on each resource block, per this suite's documented Role/RoleBinding-
family exception to the for_each-over-count rule. `aggregation_rule` was deliberately excluded (see
"Out of scope") to keep this module's `rules` variable a single, unconditionally-typed shape rather
than a union of "direct rules" and "cluster-computed rules" that would weaken the type-is-the-
contract guarantee this catalog is built on.
