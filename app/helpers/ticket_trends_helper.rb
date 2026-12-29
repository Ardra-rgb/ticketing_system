module TicketTrendsHelper
  def ticket_trends_line_chart(series, buckets, label:)
    width = 900
    height = 300
    left = 48
    right = 18
    top = 18
    bottom = 44
    chart_width = width - left - right
    chart_height = height - top - bottom
    max_value = [ series.flat_map { |line| line[:values] }.max || 0, 1 ].max
    elements = []

    (0..4).each do |step|
      fraction = step / 4.0
      y = top + chart_height * fraction
      value = (max_value * (1 - fraction)).round
      elements << tag.line(x1: left, y1: y, x2: width - right, y2: y,
                           class: "trends-grid-line")
      elements << content_tag("text", value, x: left - 10, y: y + 4,
                              class: "trends-axis-label", "text-anchor": "end")
    end

    label_step = [ (buckets.length / 7.0).ceil, 1 ].max
    buckets.each_with_index do |bucket, index|
      next unless index % label_step == 0 || index == buckets.length - 1

      x = trends_chart_x(index, buckets.length, left, chart_width)
      elements << content_tag("text", bucket[:label], x: x, y: height - 12,
                              class: "trends-axis-label", "text-anchor": "middle")
    end

    series.each do |line|
      points = line[:values].each_with_index.map do |value, index|
        x = trends_chart_x(index, buckets.length, left, chart_width)
        y = top + chart_height - (value.to_f / max_value * chart_height)
        [ x, y ]
      end

      elements << tag.polyline(
        points: points.map { |x, y| "#{x.round(2)},#{y.round(2)}" }.join(" "),
        class: "trends-line",
        stroke: line[:color]
      )

      line[:values].each_with_index do |value, index|
        x = trends_chart_x(index, buckets.length, left, chart_width)
        y = top + chart_height - (value.to_f / max_value * chart_height)
        # Native SVG titles expose exact values without depending on a charting library.
        tooltip = "#{buckets[index][:label]}: #{line[:label]} — #{value}"
        elements << tag.circle(cx: x, cy: y, r: 4, fill: line[:color],
                               class: "trends-point", tabindex: 0) do
          tag.title(tooltip)
        end
      end
    end

    tag.svg(viewBox: "0 0 #{width} #{height}", role: "img",
            aria: { label: label }, class: "trends-line-chart") do
      safe_join(elements)
    end
  end

  private

  def trends_chart_x(index, count, left, width)
    return left + width / 2.0 if count <= 1

    left + width * index / (count - 1).to_f
  end
end
