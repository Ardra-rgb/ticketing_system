# Draws accessible native-SVG bar charts without requiring a client-side chart library.
module EmployeePerformancesHelper
  def employee_comparison_bar_chart(rows, label:, unit:, color:)
    return content_tag(:p, "No employee data matches these filters.",
                       class: "employee-performance-empty") if rows.empty?

    width = 900
    height = 360
    left = 58
    right = 22
    top = 24
    bottom = 78
    plot_width = width - left - right
    plot_height = height - top - bottom
    max_value = [ rows.map { |row| row[:value].to_f }.max || 0, 1 ].max
    slot_width = plot_width.to_f / rows.length
    bar_width = [ slot_width * 0.56, 48 ].min
    elements = []

    # Grid lines and labels make differences readable when employee totals vary widely.
    (0..4).each do |step|
      fraction = step / 4.0
      y = top + plot_height * fraction
      value = max_value * (1 - fraction)
      axis_label = unit == "hours" ? "#{value.round(1)}h" : value.round.to_s
      elements << tag.line(x1: left, y1: y, x2: width - right, y2: y,
                           class: "employee-chart-grid-line")
      elements << content_tag("text", axis_label, x: left - 10, y: y + 4,
                              class: "employee-chart-axis-label", "text-anchor": "end")
    end

    rows.each_with_index do |row, index|
      value = row[:value].to_f
      bar_height = value / max_value * plot_height
      x = left + slot_width * index + (slot_width - bar_width) / 2
      y = top + plot_height - bar_height
      short_name = row[:label].to_s.length > 14 ? "#{row[:label].to_s.first(11)}..." : row[:label].to_s

      elements << tag.g do
        safe_join([
          tag.title("#{row[:label]}: #{row[:display]}"),
          tag.rect(x: x, y: y, width: bar_width, height: bar_height,
                   rx: 5, fill: color, class: "employee-chart-bar")
        ])
      end
      elements << content_tag("text", row[:display], x: x + bar_width / 2,
                              y: [ y - 8, top + 12 ].max,
                              class: "employee-chart-value", "text-anchor": "middle")
      elements << content_tag("text", x: x + bar_width / 2,
                              y: height - 42, class: "employee-chart-name",
                              "text-anchor": "middle") do
        safe_join([ short_name, tag.title(row[:label]) ])
      end
    end

    tag.svg(viewBox: "0 0 #{width} #{height}", role: "img",
            aria: { label: label }, class: "employee-comparison-chart") do
      safe_join(elements)
    end
  end
end
