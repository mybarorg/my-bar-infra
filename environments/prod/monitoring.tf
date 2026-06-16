resource "google_logging_metric" "backend_error_count" {
  name   = "my_bar_backend_error_count_prod"
  filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"my-bar-backend-prod\" AND severity>=ERROR"

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    unit        = "1"
  }
}

resource "google_monitoring_alert_policy" "backend_errors" {
  display_name = "My Bar Backend Errors (prod)"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Backend error count > 0 in 5m"
    condition_threshold {
      filter          = "metric.type=\"logging.googleapis.com/user/${google_logging_metric.backend_error_count.name}\" AND resource.type=\"cloud_run_revision\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "300s"

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_DELTA"
      }
    }
  }

  notification_channels = var.alert_notification_channels

  alert_strategy {
    auto_close = "1800s"
  }
}

# ---------------------------------------------------------------------------
# Uptime checks — sondes HTTPS externes sur les domaines publics
# ---------------------------------------------------------------------------
resource "google_monitoring_uptime_check_config" "frontend" {
  display_name = "my-bar-frontend-uptime"
  timeout      = "10s"
  period       = "60s"

  http_check {
    path           = var.frontend_uptime_path
    port           = 443
    use_ssl        = true
    validate_ssl   = true
    request_method = "GET"
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = var.frontend_domain
    }
  }
}

resource "google_monitoring_uptime_check_config" "api" {
  display_name = "my-bar-api-uptime"
  timeout      = "10s"
  period       = "60s"

  http_check {
    path           = var.api_uptime_path
    port           = 443
    use_ssl        = true
    validate_ssl   = true
    request_method = "GET"
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = var.api_domain
    }
  }
}

# ---------------------------------------------------------------------------
# Filtres réutilisés par les alertes et le dashboard
# ---------------------------------------------------------------------------
locals {
  sql_database_id = "${var.project_id}:my-bar-db-instance-prod"
  backend_service = "my-bar-backend-prod"
  redis_instance  = "my-bar-backend-cache-prod"

  monitoring_filters = {
    sql_cpu     = "metric.type=\"cloudsql.googleapis.com/database/cpu/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.\"database_id\"=\"${local.sql_database_id}\""
    sql_memory  = "metric.type=\"cloudsql.googleapis.com/database/memory/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.\"database_id\"=\"${local.sql_database_id}\""
    sql_disk    = "metric.type=\"cloudsql.googleapis.com/database/disk/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.\"database_id\"=\"${local.sql_database_id}\""
    redis_mem   = "metric.type=\"redis.googleapis.com/stats/memory/usage_ratio\" AND resource.type=\"redis_instance\" AND resource.label.\"instance_id\"=\"${local.redis_instance}\""
    run_latency = "metric.type=\"run.googleapis.com/request_latencies\" AND resource.type=\"cloud_run_revision\" AND resource.label.\"service_name\"=\"${local.backend_service}\""
    run_5xx     = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND resource.label.\"service_name\"=\"${local.backend_service}\" AND metric.label.\"response_code_class\"=\"5xx\""
    run_count   = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND resource.label.\"service_name\"=\"${local.backend_service}\""
    lb_5xx      = "metric.type=\"loadbalancing.googleapis.com/https/request_count\" AND resource.type=\"https_lb_rule\" AND metric.label.\"response_code_class\"=\"500\""
    lb_count    = "metric.type=\"loadbalancing.googleapis.com/https/request_count\" AND resource.type=\"https_lb_rule\""
    lb_latency  = "metric.type=\"loadbalancing.googleapis.com/https/total_latencies\" AND resource.type=\"https_lb_rule\""
  }

  uptime_filters = {
    frontend = "metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND resource.type=\"uptime_url\" AND metric.label.\"check_id\"=\"${google_monitoring_uptime_check_config.frontend.uptime_check_id}\""
    api      = "metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND resource.type=\"uptime_url\" AND metric.label.\"check_id\"=\"${google_monitoring_uptime_check_config.api.uptime_check_id}\""
  }

  # Alertes à seuil — clé => paramètres de la condition
  threshold_alerts = {
    frontend_uptime = {
      display    = "Frontend uptime échoue (prod)"
      filter     = local.uptime_filters.frontend
      comparison = "COMPARISON_LT"
      threshold  = 1
      aligner    = "ALIGN_FRACTION_TRUE"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    api_uptime = {
      display    = "API uptime échoue (prod)"
      filter     = local.uptime_filters.api
      comparison = "COMPARISON_LT"
      threshold  = 1
      aligner    = "ALIGN_FRACTION_TRUE"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    sql_cpu = {
      display    = "Cloud SQL CPU > 80% (prod)"
      filter     = local.monitoring_filters.sql_cpu
      comparison = "COMPARISON_GT"
      threshold  = 0.8
      aligner    = "ALIGN_MEAN"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    sql_memory = {
      display    = "Cloud SQL mémoire > 90% (prod)"
      filter     = local.monitoring_filters.sql_memory
      comparison = "COMPARISON_GT"
      threshold  = 0.9
      aligner    = "ALIGN_MEAN"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    sql_disk = {
      display    = "Cloud SQL disque > 85% (prod)"
      filter     = local.monitoring_filters.sql_disk
      comparison = "COMPARISON_GT"
      threshold  = 0.85
      aligner    = "ALIGN_MEAN"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    redis_memory = {
      display    = "Redis mémoire > 80% (prod)"
      filter     = local.monitoring_filters.redis_mem
      comparison = "COMPARISON_GT"
      threshold  = 0.8
      aligner    = "ALIGN_MEAN"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    run_backend_5xx = {
      display    = "Cloud Run backend 5xx élevé (prod)"
      filter     = local.monitoring_filters.run_5xx
      comparison = "COMPARISON_GT"
      threshold  = 0.1
      aligner    = "ALIGN_RATE"
      reducer    = "REDUCE_SUM"
      duration   = "300s"
    }
    run_backend_latency = {
      display    = "Cloud Run backend latence p95 > 2s (prod)"
      filter     = local.monitoring_filters.run_latency
      comparison = "COMPARISON_GT"
      threshold  = 2000
      aligner    = "ALIGN_PERCENTILE_95"
      reducer    = "REDUCE_NONE"
      duration   = "300s"
    }
    lb_5xx = {
      display    = "Load Balancer 5xx élevé (prod)"
      filter     = local.monitoring_filters.lb_5xx
      comparison = "COMPARISON_GT"
      threshold  = 0.1
      aligner    = "ALIGN_RATE"
      reducer    = "REDUCE_SUM"
      duration   = "300s"
    }
  }
}

# ---------------------------------------------------------------------------
# Alertes à seuil (Cloud SQL, Redis, Cloud Run, LB, uptime)
# ---------------------------------------------------------------------------
resource "google_monitoring_alert_policy" "prod" {
  for_each = local.threshold_alerts

  display_name = each.value.display
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = each.value.display
    condition_threshold {
      filter          = each.value.filter
      comparison      = each.value.comparison
      threshold_value = each.value.threshold
      duration        = each.value.duration

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = each.value.aligner
        cross_series_reducer = each.value.reducer
      }

      trigger {
        count = 1
      }
    }
  }

  notification_channels = var.alert_notification_channels

  alert_strategy {
    auto_close = "1800s"
  }
}

# ---------------------------------------------------------------------------
# Dashboard de synthèse production
# ---------------------------------------------------------------------------
resource "google_monitoring_dashboard" "prod" {
  dashboard_json = jsonencode({
    displayName = "My Bar — Production Overview"
    gridLayout = {
      columns = 2
      widgets = [
        {
          title = "Uptime — taux de succès (frontend & API)"
          xyChart = {
            dataSets = [
              {
                plotType   = "LINE"
                targetAxis = "Y1"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = local.uptime_filters.frontend
                    aggregation = {
                      alignmentPeriod  = "60s"
                      perSeriesAligner = "ALIGN_FRACTION_TRUE"
                    }
                  }
                }
              },
              {
                plotType   = "LINE"
                targetAxis = "Y1"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = local.uptime_filters.api
                    aggregation = {
                      alignmentPeriod  = "60s"
                      perSeriesAligner = "ALIGN_FRACTION_TRUE"
                    }
                  }
                }
              }
            ]
          }
        },
        {
          title = "Cloud Run backend — requêtes/s par code"
          xyChart = {
            dataSets = [{
              plotType   = "STACKED_AREA"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.run_count
                  aggregation = {
                    alignmentPeriod    = "60s"
                    perSeriesAligner   = "ALIGN_RATE"
                    crossSeriesReducer = "REDUCE_SUM"
                    groupByFields      = ["metric.label.\"response_code_class\""]
                  }
                }
              }
            }]
          }
        },
        {
          title = "Cloud Run backend — latence p95 (ms)"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.run_latency
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_PERCENTILE_95"
                  }
                }
              }
            }]
          }
        },
        {
          title = "Cloud SQL — CPU utilisé"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.sql_cpu
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_MEAN"
                  }
                }
              }
            }]
          }
        },
        {
          title = "Cloud SQL — Mémoire utilisée"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.sql_memory
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_MEAN"
                  }
                }
              }
            }]
          }
        },
        {
          title = "Cloud SQL — Disque utilisé"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.sql_disk
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_MEAN"
                  }
                }
              }
            }]
          }
        },
        {
          title = "Redis — Mémoire utilisée (ratio)"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.redis_mem
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_MEAN"
                  }
                }
              }
            }]
          }
        },
        {
          title = "Load Balancer — requêtes/s par code"
          xyChart = {
            dataSets = [{
              plotType   = "STACKED_AREA"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.lb_count
                  aggregation = {
                    alignmentPeriod    = "60s"
                    perSeriesAligner   = "ALIGN_RATE"
                    crossSeriesReducer = "REDUCE_SUM"
                    groupByFields      = ["metric.label.\"response_code_class\""]
                  }
                }
              }
            }]
          }
        },
        {
          title = "Load Balancer — latence p95 (ms)"
          xyChart = {
            dataSets = [{
              plotType   = "LINE"
              targetAxis = "Y1"
              timeSeriesQuery = {
                timeSeriesFilter = {
                  filter = local.monitoring_filters.lb_latency
                  aggregation = {
                    alignmentPeriod  = "60s"
                    perSeriesAligner = "ALIGN_PERCENTILE_95"
                  }
                }
              }
            }]
          }
        }
      ]
    }
  })
}
