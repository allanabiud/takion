/// Reads a date that the database keeps as text.
///
/// One that cannot be read becomes 1970 instead of an error, because an error
/// would hide the whole list that the row is in.
DateTime storedDate(String text) =>
    DateTime.tryParse(text) ?? DateTime.utc(1970);
