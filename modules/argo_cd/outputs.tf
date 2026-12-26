output "port_forward" {
  description = "Команда, що відкриває доступ до Argo CD"
  value       = "kubectl port-forward svc/argocd-server 8081:443 -n ${var.namespace}"
}

output "hostname" {
  description = "Адреса Argo CD всередині кластера"
  value       = "argocd-server.${var.namespace}.svc.cluster.local"
}

output "url" {
  description = "Адреса вебінтерфейсу після запуску port-forward"
  value       = "https://localhost:8081"
}

output "admin_password" {
  description = "Команда, що виводить початковий пароль користувача admin"
  value       = "kubectl get secret argocd-initial-admin-secret -n ${var.namespace} -o jsonpath='{.data.password}' | base64 -d"
}
