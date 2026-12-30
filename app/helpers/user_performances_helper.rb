module UserPerformancesHelper
  def performance_status_donut(distribution)
    radius = 68
    # Convert each status count into a proportional arc around the SVG circle.
    circumference = 2 * Math::PI * radius
    total = distribution.sum { |status| status[:value] }
    offset = 0.0
    segments = []

    distribution.each do |status|
      segment_length = total.zero? ? 0 : circumference * status[:value] / total
      if segment_length.positive?
        # SVG dash offsets stack each category into a distinct slice of the ring.
        segments << tag.circle(
          cx: 100,
          cy: 100,
          r: radius,
          fill: "none",
          stroke: status[:color],
          "stroke-width": 28,
          "stroke-dasharray": "#{segment_length} #{circumference - segment_length}",
          "stroke-dashoffset": -offset,
          class: "performance-donut-segment"
        ) do
          tag.title("#{status[:label]}: #{status[:value]} tickets")
        end
      end
      offset += segment_length
    end

    if total.zero?
      # Keep an empty-state ring visible when the employee has no assigned tickets.
      segments << tag.circle(cx: 100, cy: 100, r: radius, fill: "none",
                             stroke: "#e2e8f0", "stroke-width": 28)
    end

    segments << content_tag("text", total, x: 100, y: 98, class: "performance-donut-total")
    segments << content_tag("text", "tickets", x: 100, y: 120, class: "performance-donut-caption")

    tag.svg(
      viewBox: "0 0 200 200",
      role: "img",
      aria: {
        label: "Current ticket status distribution: " \
               "#{distribution.map { |status| "#{status[:label]} #{status[:value]}" }.join(', ')}"
      },
      class: "performance-status-donut"
    ) do
      safe_join(segments)
    end
  end

  def performance_duration(seconds)
    return "Not available" unless seconds

    days, remainder = seconds.round.divmod(86_400)
    hours, remainder = remainder.divmod(3_600)
    minutes, seconds = remainder.divmod(60)
    [ "#{days}d", "#{hours}h", "#{minutes}m", "#{seconds}s" ].join(" ")
  end
end
