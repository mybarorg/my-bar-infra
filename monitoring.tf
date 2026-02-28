resource "google_logging_metric" "backend_error_count" {
  name   = "my_bar_backend_error_count"
  filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"my-bar-backend-${terraform.workspace}\" AND severity>=ERROR"

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    unit        = "1"
  }
}

resource "google_monitoring_alert_policy" "backend_errors" {
  display_name = "My Bar Backend Errors (${terraform.workspace})"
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
