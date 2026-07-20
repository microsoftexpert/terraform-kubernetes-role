# This module renders exactly one of two mutually exclusive keystone resources, selected by
# var.cluster_scoped via `count` (0 or 1) on each resource block below — the one documented
# exception in this library where `count` on the resource itself, rather than a `for_each` child
# collection, is correct: kubernetes_role_v1 and kubernetes_cluster_role_v1 can never coexist for a
# single module instance, so there is no keyed-collection semantics being violated here. Both
# resources' `metadata.name` (and, for the Role, `metadata.namespace`) are force-new — confirmed
# against the live schema — so a name/namespace change is always destroy + create, never a mutation.

resource "kubernetes_role_v1" "this" {
 count = var.cluster_scoped ? 0: 1

 metadata {
 name = var.metadata.name
 namespace = var.metadata.namespace
 labels = var.metadata.labels
 annotations = var.metadata.annotations
 }

 # kubernetes_role_v1's rule block requires non-empty api_groups/resources/verbs — enforced by this
 # module's variable-level validation{} blocks, not re-checked here. There is no non_resource_urls
 # field on this resource at all (namespaced Roles cannot grant non-resource-URL access).
 #
 # resource_names is null'd-out when empty rather than passed as []: although the live schema marks
 # it Optional, the provider rejects an explicit empty list on this Set(String) attribute at plan
 # time ("requires 1 item minimum") even though omitting it entirely is legal — confirmed via a
 # sanity-check plan against this module. This is the "Optional field, but [] is still rejected"
 # gotcha some SDKv2-era Kubernetes provider list/set attributes carry; null (omitted), not [], is
 # the correct "no restriction" representation.
 dynamic "rule" {
 for_each = var.rules
 content {
 api_groups = rule.value.api_groups
 resources = rule.value.resources
 resource_names = length(rule.value.resource_names) > 0 ? rule.value.resource_names: null
 verbs = rule.value.verbs
 }
 }
}

resource "kubernetes_cluster_role_v1" "this" {
 count = var.cluster_scoped ? 1: 0

 metadata {
 name = var.metadata.name
 labels = var.metadata.labels
 annotations = var.metadata.annotations
 }

 # kubernetes_cluster_role_v1 has no metadata.namespace field — a ClusterRole is cluster-scoped by
 # definition, confirmed against the live schema.

 # Only `verbs` is required on this resource's rule block; api_groups/resources/resource_names/
 # non_resource_urls are all optional here, unlike kubernetes_role_v1 above. aggregation_rule
 # (cluster-side rule computation from label selectors) is deliberately not modeled by this module
 # — see SCOPE.md "Out of scope / consumed by reference".
 #
 # Every optional field here is null'd-out when empty rather than passed as []: the live provider
 # rejects an explicit empty list on these Optional List(String) attributes at plan time ("requires
 # 1 item minimum") even though omitting the attribute entirely is legal — confirmed via a
 # sanity-check plan against this module (see the matching comment on kubernetes_role_v1 above).
 dynamic "rule" {
 for_each = var.rules
 content {
 api_groups = length(rule.value.api_groups) > 0 ? rule.value.api_groups: null
 resources = length(rule.value.resources) > 0 ? rule.value.resources: null
 resource_names = length(rule.value.resource_names) > 0 ? rule.value.resource_names: null
 non_resource_urls = length(rule.value.non_resource_urls) > 0 ? rule.value.non_resource_urls: null
 verbs = rule.value.verbs
 }
 }
}
