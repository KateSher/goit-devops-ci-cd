output "grafana_port_forward" {
  description = "Команда, що відкриває доступ до Grafana"
  value       = "kubectl port-forward svc/grafana 3000:80 -n ${var.namespace}"
}

output "grafana_url" {
  description = "Адреса Grafana після запуску port-forward"
  value       = "http://localhost:3000"
}

output "grafana_admin_password" {
  description = "Команда, що виводить пароль користувача admin"
  value       = "kubectl get secret grafana -n ${var.namespace} -o jsonpath='{.data.admin-password}' | base64 -d"
}

output "prometheus_port_forward" {
  description = "Команда, що відкриває доступ до Prometheus"
  value       = "kubectl port-forward svc/prometheus-server 9090:80 -n ${var.namespace}"
}

output "prometheus_url" {
  description = "Адреса Prometheus після запуску port-forward"
  value       = "http://localhost:9090"
}
