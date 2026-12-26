output "port_forward" {
  description = "Команда, що відкриває доступ до Jenkins"
  value       = "kubectl port-forward svc/${var.name} 8080:8080 -n ${var.namespace}"
}

output "url" {
  description = "Адреса вебінтерфейсу після запуску port-forward"
  value       = "http://localhost:8080"
}

output "admin_password" {
  description = "Команда, що виводить пароль користувача admin"
  value       = "kubectl get secret ${var.name} -n ${var.namespace} -o jsonpath='{.data.jenkins-admin-password}' | base64 -d"
}
