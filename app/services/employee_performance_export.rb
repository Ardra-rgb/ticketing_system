require "axlsx"
require "prawn"
require "prawn/table"

# Renders the filtered report tables as downloadable Excel workbooks or PDFs.
class EmployeePerformanceExport
  XLSX_MIME_TYPE = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"

  def initialize(report)
    @report = report
  end

  # Put the active report filters in each workbook so the download remains self-describing.
  def xlsx(report_key)
    table_data = @report.report_table(report_key)
    package = Axlsx::Package.new
    workbook = package.workbook
    title_style = workbook.styles.add_style(b: true, sz: 16, fg_color: "172033")
    filter_style = workbook.styles.add_style(italic: true, fg_color: "64748B")
    header_style = workbook.styles.add_style(b: true, bg_color: "334155", fg_color: "FFFFFF")

    workbook.add_worksheet(name: table_data[:title].first(31)) do |sheet|
      sheet.add_row [ table_data[:title] ], style: title_style, types: [ :string ]
      sheet.add_row [ @report.filter_summary ], style: filter_style, types: [ :string ]
      sheet.add_row table_data[:headers], style: header_style,
                    types: Array.new(table_data[:headers].length, :string)
      table_data[:rows].each do |row|
        # Explicit string cell types prevent names and ticket titles from becoming formulas.
        types = row.map { |value| value.is_a?(Integer) ? :integer : :string }
        sheet.add_row row, types: types
      end
      sheet.column_widths(*Array.new(table_data[:headers].length, 22))
    end

    package.to_stream.read
  end

  # Use a landscape page and repeating header row so wide reports remain readable when printed.
  def pdf(report_key)
    table_data = @report.report_table(report_key)
    document = Prawn::Document.new(page_layout: :landscape, margin: 36)
    document.text table_data[:title], size: 18, style: :bold
    document.move_down 6
    document.text @report.filter_summary, size: 9, color: "64748B"
    document.move_down 16
    table = document.make_table(
      [ table_data[:headers], *table_data[:rows] ],
      header: true,
      width: document.bounds.width,
      cell_style: { size: 8, padding: 5, borders: [ :bottom ], border_color: "E2E8F0" }
    )
    table.row(0).background_color = "334155"
    table.row(0).text_color = "FFFFFF"
    table.row(0).font_style = :bold
    table.draw
    document.render
  end

  def filename(report_key, extension)
    "employee_#{report_key}_report.#{extension}"
  end
end
