output "instance_connection_name" {
  value = google_sql_database_instance.instance.connection_name
}

output "instance_name" {
  value = google_sql_database_instance.instance.name
}

output "db_name" {
  value = google_sql_database.database.name
}

output "db_user" {
  value = google_sql_user.users.name
}
