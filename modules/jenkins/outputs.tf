output "url" {
  description = "Адреса вебінтерфейсу Jenkins"
  value       = "http://${data.kubernetes_service_v1.jenkins.status[0].load_balancer[0].ingress[0].hostname}"
}

output "admin_password" {
  description = "Команда, що виводить пароль користувача admin"
  value       = "kubectl -n ${var.namespace} get secret ${var.name} -o jsonpath='{.data.jenkins-admin-password}' | base64 -d"
}
