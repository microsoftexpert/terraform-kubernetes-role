# kubernetes_role_v1.this and kubernetes_cluster_role_v1.this are mutually exclusive via `count` —
# exactly one of the two `one(...)` calls below resolves to a non-null object. Every output is
# selected on var.cluster_scoped directly (not on nullness) so the unresolved side is never
# dereferenced.
locals {
 role = one(kubernetes_role_v1.this)
 cluster_role = one(kubernetes_cluster_role_v1.this)
}

output "id" {
 description = "Terraform-assigned resource id (apiVersion/kind/name) for whichever keystone this module rendered — kubernetes_role_v1 when cluster_scoped = false, kubernetes_cluster_role_v1 when true. primary_output."
 value = var.cluster_scoped ? local.cluster_role.id: local.role.id
}

output "uid" {
 description = "Kubernetes API server UID for this Role/ClusterRole. Survives a Terraform-side replace, unlike `id`; useful for cross-referencing with kubectl or audit logs."
 value = var.cluster_scoped ? local.cluster_role.metadata[0].uid: local.role.metadata[0].uid
}

output "name" {
 description = "metadata.name of this Role/ClusterRole. Consumed by terraform-kubernetes-role-binding's role_ref.name input."
 value = var.cluster_scoped ? local.cluster_role.metadata[0].name: local.role.metadata[0].name
}

output "namespace" {
 description = "metadata.namespace of this Role. Always null when cluster_scoped = true, since kubernetes_cluster_role_v1 has no namespace field in its schema."
 value = var.cluster_scoped ? null: local.role.metadata[0].namespace
}

output "kind" {
 description = "Literal \"Role\" or \"ClusterRole\", reflecting which resource cluster_scoped selected. Consumed by terraform-kubernetes-role-binding's role_ref.kind input, since a RoleBinding/ClusterRoleBinding's roleRef.kind must match the referenced object's actual Kubernetes kind."
 value = var.cluster_scoped ? "ClusterRole": "Role"
}

output "labels" {
 description = "Rendered metadata.labels map as applied to this Role/ClusterRole."
 value = var.cluster_scoped ? local.cluster_role.metadata[0].labels: local.role.metadata[0].labels
}

output "annotations" {
 description = "Rendered metadata.annotations map as applied to this Role/ClusterRole."
 value = var.cluster_scoped ? local.cluster_role.metadata[0].annotations: local.role.metadata[0].annotations
}
