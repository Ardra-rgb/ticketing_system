# Serves the admin-only employee comparison page and its filtered report downloads.
class EmployeePerformancesController < ApplicationController
  before_action :require_admin

  def index
    @report = build_report
    # Compute each filtered table once so the page and charts share identical report rows.
    @priority_rows = @report.priority_report_rows
    @assignment_status_rows = @report.assignment_status_report_rows
    @resolution_time_rows = @report.resolution_time_report_rows
    @resolved_chart_rows = @report.resolved_comparison_rows
    @resolution_time_chart_rows = @report.resolution_time_comparison_rows
  end

  def export
    @report = build_report
    report_key = params[:report]
    unless EmployeePerformanceReport::REPORTS.key?(report_key)
      redirect_to employee_performance_path, alert: "Unknown employee report."
      return
    end

    exporter = EmployeePerformanceExport.new(@report)
    case params[:format]
    when "xlsx"
      send_data exporter.xlsx(report_key),
                type: EmployeePerformanceExport::XLSX_MIME_TYPE,
                disposition: "attachment",
                filename: exporter.filename(report_key, "xlsx")
    when "pdf"
      send_data exporter.pdf(report_key),
                type: "application/pdf",
                disposition: "attachment",
                filename: exporter.filename(report_key, "pdf")
    else
      redirect_to employee_performance_path, alert: "Choose an Excel or PDF export."
    end
  end

  private

  # Only the supported query filters reach the report service.
  def build_report
    filters = params.permit(:range, :priority, employee_ids: [])
    EmployeePerformanceReport.new(
      range: filters[:range],
      priority: filters[:priority],
      employee_ids: filters[:employee_ids]
    )
  end

  # Employee comparisons expose organization-wide staffing data to administrators only.
  def require_admin
    return if Current.user&.admin?

    redirect_to root_path, alert: "Not authorized."
  end
end
