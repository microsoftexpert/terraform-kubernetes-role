variable "cluster_scoped" {
 description = <<-EOT
 Selects which of two mutually exclusive keystone resources this module renders:

 cluster_scoped = false (default) -> kubernetes_role_v1.this (namespaced Role)
 cluster_scoped = true -> kubernetes_cluster_role_v1.this (cluster-scoped ClusterRole)

 Secure-by-default per this suite's RBAC-scope convention: this module defaults to a namespaced `Role` —
 the caller must explicitly opt in to cluster-wide scope by setting this to `true`.

 Kubernetes-specific notes:
 - Role and ClusterRole are genuinely separate resource types in the live hashicorp/kubernetes
 ~> 3.2 schema (confirmed against the live provider schema), not one resource with a scope argument —
 this module models the choice via `count` (0/1) on each resource block in main.tf, the one
 documented exception in this library where `count` on the resource itself, rather than a
 `for_each` child collection, is correct: the two resource types can never coexist for a single
 module instance.
 - Toggling this value after creation is never an in-place conversion. There is no Kubernetes API
 "convert a Role into a ClusterRole" primitive, so Terraform destroys whichever resource was
 previously selected and creates the other — a full replace, not a mutation.
 - This module intentionally does not expose `kubernetes_cluster_role_v1`'s optional
 `aggregation_rule` block (cluster-side rule computation from ClusterRole label selectors) —
 out of scope for v1; see SCOPE.md "Out of scope / consumed by reference".
 EOT

 type = bool
 default = false
 nullable = false
}

variable "metadata" {
 description = <<-EOT
 Standard Kubernetes ObjectMeta for this Role/ClusterRole. Shape:

 metadata = {
 name = string # required; force-new; cannot be updated in place
 namespace = optional(string) # required (non-null, non-empty) when cluster_scoped = false;
 # must be omitted/null when cluster_scoped = true
 labels = optional(map(string), {})
 annotations = optional(map(string), {})
 }

 Kubernetes-specific notes:
 - `name` is force-new on both `kubernetes_role_v1` and `kubernetes_cluster_role_v1` (confirmed
 against the live provider schema) — there is no in-place rename for either resource.
 - `namespace` exists only because `kubernetes_role_v1` is a namespaced resource whose
 `metadata.namespace` is force-new (moving a Role between namespaces is destroy + create, same
 underlying-API reason as a name change). `kubernetes_cluster_role_v1` has no `namespace` field
 at all in its schema — a ClusterRole is cluster-scoped by definition.
 - The two `validation` blocks below enforce the namespace/cluster_scoped cross-field
 relationship at plan time, rather than leaving it as documentation prose: this is exactly the
 kind of null-when/required-when constraint the type system can partially express if the
 `validation` block is written to reference `var.cluster_scoped` directly (supported by the
 Terraform >= 1.9 cross-variable validation feature; this library's floor is >= 1.12.0).
 EOT

 type = object({
 name = string
 namespace = optional(string)
 labels = optional(map(string), {})
 annotations = optional(map(string), {})
 })

 nullable = false

 validation {
 condition = var.cluster_scoped || (var.metadata.namespace != null && var.metadata.namespace != "")
 error_message = "metadata.namespace is required (non-null, non-empty) when cluster_scoped = false — kubernetes_role_v1 is a namespaced resource and its metadata.namespace field cannot be inferred."
 }

 validation {
 condition = !var.cluster_scoped || var.metadata.namespace == null
 error_message = "metadata.namespace must be omitted (left null) when cluster_scoped = true — kubernetes_cluster_role_v1 has no namespace field in its schema; a ClusterRole is cluster-scoped and cannot carry a namespace value."
 }
}

variable "rules" {
 description = <<-EOT
 PolicyRules for this Role/ClusterRole, keyed by a caller-assigned rule label. Shape:

 rules = {
 <caller_label> = {
 api_groups = optional(list(string), [])
 resources = optional(list(string), [])
 resource_names = optional(list(string), [])
 non_resource_urls = optional(list(string), []) # ClusterRole-only; see notes below
 verbs = list(string) # required; validated against the standard RBAC verb set
 }
 }

 Map-key decision (documented deviation from this library's usual for_each pattern):
 - Every other `for_each` child collection in this catalog (containers, volumes, env vars, RBAC
 subjects) is keyed by the field the Kubernetes API itself already treats as unique within
 that list. A `rule` block inside Role/ClusterRole has no such field — `api_groups`,
 `resources`, and `verbs` are all sets/lists, not scalars, and the Kubernetes API imposes no
 uniqueness constraint across rule entries at all (RBAC permissions are purely additive, so
 two identical or overlapping rules are legal and harmless). The map key here is therefore a
 pure Terraform-side organizational label with no meaning to the Kubernetes API — it exists
 only so adding/removing one rule doesn't reindex the others, per this suite's general
 for_each-over-count rule. Choose a short, descriptive label per rule, e.g. "read_pods",
 "manage_configmaps" — the label is never sent to the Kubernetes API.

 Kubernetes-specific notes (confirmed against the live hashicorp/kubernetes ~> 3.2 provider schema,
 since the two resources' `rule` blocks are NOT schema-identical):
 - `kubernetes_role_v1`'s `rule` block requires non-empty `api_groups`, `resources`, and `verbs`
 (each a required `Set of String`); `resource_names` is optional. There is no `non_resource_urls`
 field on Role at all — a namespaced Role cannot grant access to a non-resource API path.
 - `kubernetes_cluster_role_v1`'s `rule` block requires only `verbs` (a required `List of String`);
 `api_groups`, `resources`, `resource_names`, and `non_resource_urls` are all optional
 `List of String` fields, because a ClusterRole rule is legal as a pure non-resource-URL rule
 with no `resources`/`api_groups` at all.
 - This module models every field here as `list(string)` regardless of the underlying resource's
 Set-vs-List typing. Terraform converts a `list(string)` value into a `TypeSet` argument
 automatically when main.tf renders the `dynamic "rule"` block against `kubernetes_role_v1` —
 no caller-visible ordering guarantee is lost, because RBAC permissions are additive regardless
 of rule or verb order.
 - The `validation` blocks below enforce (a) at least one rule when `cluster_scoped = false`
 (Role's live schema requires `rule` `Min:1`; ClusterRole's `rule` block is fully optional), (b)
 non-empty `api_groups`/`resources` on every rule when `cluster_scoped = false`, and (c) that
 `non_resource_urls` stays empty when `cluster_scoped = false`, since the field does not exist
 on Role's schema at all.
 - `verbs` has no schema-level enum in the provider itself — the Kubernetes API is permissive
 about verb strings. The enum enforced below (`get, list, watch, create, update, patch, delete,
 deletecollection, *`) is this library's own narrowing to the standard Kubernetes RBAC verb set
 (including the `*` wildcard, which the Kubernetes RBAC API documents as meaning "all verbs"),
 not a constraint the provider schema itself expresses.
 EOT

 type = map(object({
 api_groups = optional(list(string), [])
 resources = optional(list(string), [])
 resource_names = optional(list(string), [])
 non_resource_urls = optional(list(string), [])
 verbs = list(string)
 }))

 default = {}
 nullable = false

 validation {
 condition = var.cluster_scoped || length(var.rules) > 0
 error_message = "rules must contain at least one entry when cluster_scoped = false — kubernetes_role_v1's live schema requires at least one `rule` block (Min:1); kubernetes_cluster_role_v1 has no such minimum."
 }

 validation {
 condition = alltrue([
 for k, r in var.rules: length(r.verbs) > 0
 ])
 error_message = "Every entry in rules must specify at least one verb in `verbs` — this field is required on both kubernetes_role_v1 and kubernetes_cluster_role_v1."
 }

 validation {
 condition = alltrue([
 for k, r in var.rules: alltrue([
 for v in r.verbs: contains(["get", "list", "watch", "create", "update", "patch", "delete", "deletecollection", "*"],
 v)
 ])
 ])
 error_message = "Each verb in rules.<key>.verbs must be one of: get, list, watch, create, update, patch, delete, deletecollection, * (wildcard, all verbs)."
 }

 validation {
 condition = var.cluster_scoped || alltrue([
 for k, r in var.rules: length(r.api_groups) > 0 && length(r.resources) > 0
 ])
 error_message = "When cluster_scoped = false (kubernetes_role_v1), every entry in rules must set non-empty api_groups and resources — the live schema requires both as non-empty fields on a namespaced Role. This constraint does not apply when cluster_scoped = true."
 }

 validation {
 condition = var.cluster_scoped || alltrue([
 for k, r in var.rules: length(r.non_resource_urls) == 0
 ])
 error_message = "rules.<key>.non_resource_urls must be empty when cluster_scoped = false — kubernetes_role_v1 has no non_resource_urls field in its schema; non-resource URL rules are legal only on a cluster-scoped ClusterRole."
 }
}
