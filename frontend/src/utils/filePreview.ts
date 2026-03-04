/**
 * Client-side CSV/TSV preview parser.
 * Reads the first `maxRows` data rows from a text-based DE results file.
 */
export async function parseFilePreview(
  file: File,
  maxRows = 100
): Promise<Record<string, string>[]> {
  const ext = file.name.split('.').pop()?.toLowerCase()
  // No client-side Excel parsing — return empty for xlsx/xls
  if (ext === 'xlsx' || ext === 'xls') return []

  const text = await file.text()
  const lines = text.split(/\r?\n/).filter(l => l.trim().length > 0)
  if (lines.length < 2) return []

  // Detect delimiter: tab vs comma
  const firstLine = lines[0]
  const delimiter = firstLine.includes('\t') ? '\t' : ','

  const headers = parseLine(firstLine, delimiter)
  const rows: Record<string, string>[] = []

  for (let i = 1; i < lines.length && rows.length < maxRows; i++) {
    const values = parseLine(lines[i], delimiter)
    const row: Record<string, string> = {}
    for (let j = 0; j < headers.length; j++) {
      row[headers[j]] = values[j] ?? ''
    }
    rows.push(row)
  }

  return rows
}

/** Simple CSV/TSV line parser handling quoted fields */
function parseLine(line: string, delimiter: string): string[] {
  const fields: string[] = []
  let current = ''
  let inQuotes = false

  for (let i = 0; i < line.length; i++) {
    const ch = line[i]
    if (inQuotes) {
      if (ch === '"' && line[i + 1] === '"') {
        current += '"'
        i++
      } else if (ch === '"') {
        inQuotes = false
      } else {
        current += ch
      }
    } else {
      if (ch === '"') {
        inQuotes = true
      } else if (ch === delimiter) {
        fields.push(current.trim())
        current = ''
      } else {
        current += ch
      }
    }
  }
  fields.push(current.trim())
  return fields
}
