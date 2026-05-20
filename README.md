# ScanParse — Flutter Card & Passbook Scanner

A Flutter app that scans credit/debit cards and bank passbooks using the device camera and OCR, then extracts structured data like card number, expiry, cardholder name, IFSC, and account number.


## Getting Started

**Requirements**
- Flutter SDK `^3.11.4`
- Android Studio or VS Code
- Physical Android device or emulator with camera support

**Run the app**
cd cardparser
flutter pub get
flutter run


## Dependencies

| Package | Version |
| `camera` | ^0.12.0+1 |
| `image_picker` | ^1.2.2 |
| `google_mlkit_text_recognition` | ^0.15.1 |

ML Kit is only used for raw OCR text extraction. All parsing is done manually.


## Project Structure

lib/
├── main.dart
├── screens/
│   ├── home_screen.dart
│   ├── card_scanner_screen.dart
│   └── passbook_scanner_screen.dart
├── models/
│   ├── card_details.dart
│   └── bank_details.dart
├── parsers/
│   ├── card_parser.dart
│   ├── passbook_parser.dart
│   ├── luhn_validator.dart
│   └── ocr_service.dart
└── widgets/
    ├── result_field.dart
    └── scan_button.dart


## How It Works

**Card Parser**
- Normalizes common OCR mistakes (`O→0`, `I→1`, `l→1`, `S→5`)
- Detects card number in spaced, dashed, or compact format
- Runs Luhn validation as a filter for ambiguous digit sequences
- Handles expiry in `MM/YY`, `MM-YY`, `MM/YYYY`, `MMYY` formats
- Extracts cardholder name from all-caps lines, skips bank labels
- Returns masked number like `XXXX XXXX XXXX 1234`

**Passbook Parser**
- IFSC extracted on raw text before any normalization
- Account number: keyword-first, falls back to longest valid digit sequence
- Name: looks for `NAME:` label, then all-caps lines, then `MR/MRS/DR` prefix

**Luhn Algorithm**
- Hand-written, no libraries
- Traverses digits right-to-left, doubles every second digit, checks divisibility by 10


## Edge Cases Handled

- Common OCR character swaps (`O/0`, `I/1`, `l/1`)
- Card numbers with spaces, dashes, or no separator
- Multiple digit sequences — Luhn picks the right one
- Phone numbers excluded from account number candidates
- Missing fields handled gracefully — model uses null-safe fields with `hasData` check


## What's Not Included

- **iOS support** — Android only as per assignment scope. Core logic works cross-platform.
- **Real-time overlay** — Single capture is more reliable for OCR accuracy
- **Multi-card detection** — Out of scope
- **Cloud/backend OCR** — Not allowed per assignment rules