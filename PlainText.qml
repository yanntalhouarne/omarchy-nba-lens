import QtQuick

// Safe plain-text wrapper so external API/broadcast strings never parse as rich text.
Text {
  textFormat: Text.PlainText
}
