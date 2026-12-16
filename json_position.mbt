///|
fn json_error_position(error : @json.ParseError) -> Array[Evidence] {
  // Both supported core versions expose positions in the final suffix.
  // Never expose parser text, which can contain a duplicate key or value.
  guard error.to_string().rev_split_once(" at line ") is Some((_, suffix)) &&
    suffix.split_once(", column ") is Some((line, column)) &&
    numeric(line.to_owned()) &&
    numeric(column.to_owned()) else {
    return []
  }
  [
    { key: "line", value: line.to_owned(), sensitive: false, },
    { key: "column", value: column.to_owned(), sensitive: false, },
  ]
}
