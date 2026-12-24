output "url" {
  description = "Адреса вебінтерфейсу Argo CD"
  value       = "https://${data.kubernetes_service_v1.argo_cd.status[0].load_balancer[0].ingress[0].hostname}"
}

output "admin_password" {
  description = "Команда, що виводить початковий пароль користувача admin"
  value       = "kubectl -n ${var.namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}
