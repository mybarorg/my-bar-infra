output "instance_connection_name" {
  value = google_sql_database_instance.instance.connection_name
}

output "instance_name" {
  value = google_sql_database_instance.instance.name
}

output "private_ip_address" {
  value       = google_sql_database_instance.instance.private_ip_address
  description = "IP privée de l'instance (vide si l'instance n'a pas d'IP privée)."
}

output "db_name" {
  value = google_sql_database.database.name
}

output "db_user" {
  value = google_sql_user.users.name
}
