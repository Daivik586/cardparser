import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/bank_details.dart';
import '../parsers/passbook_parser.dart';
import '../parsers/ocr_service.dart';
import '../widgets/result_field.dart';
import '../widgets/scan_button.dart';

class PassbookScannerScreen extends StatefulWidget {
  const PassbookScannerScreen({super.key});

  @override
  State<PassbookScannerScreen> createState() => _PassbookScannerScreenState();
}

class _PassbookScannerScreenState extends State<PassbookScannerScreen> {
  File? _scannedImage;
  BankDetails? _bankDetails;
  String? _rawText;
  bool _isProcessing = false;
  String? _errorMessage;

  // ─── Image Capture ────────────────────────────────────────────────────────

  Future<void> _scanFromCamera() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 100,
    );
    if (image != null) await _processImage(File(image.path));
  }

  Future<void> _uploadFromGallery() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) await _processImage(File(image.path));
  }

  // ─── OCR + Parsing ────────────────────────────────────────────────────────

  Future<void> _processImage(File image) async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _bankDetails = null;
      _rawText = null;
      _scannedImage = image;
    });

    try {
      final rawText = await OcrService.recognizeTextFromFile(image);
      final details = PassbookParser.parsePassbook(rawText);

      setState(() {
        _rawText = rawText;
        _bankDetails = details;
        _isProcessing = false;
        if (!details.hasData) {
          _errorMessage = 'No bank details found. Try a clearer image.';
        }
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Failed to process image. Please try again.';
      });
    }
  }

  void _reset() {
    setState(() {
      _scannedImage = null;
      _bankDetails = null;
      _rawText = null;
      _errorMessage = null;
    });
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0E1A),
        foregroundColor: Colors.white,
        title: const Text(
          'Passbook Scanner',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        actions: [
          if (_scannedImage != null)
            TextButton(
              onPressed: _reset,
              child: const Text('Reset',
                  style: TextStyle(color: Color(0xFF0EA5E9))),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Preview
            _buildImagePreview(),
            const SizedBox(height: 24),

            // Scan Buttons
            if (_scannedImage == null) ...[
              ScanButton(
                label: 'Scan with Camera',
                icon: Icons.camera_alt_rounded,
                gradientColors: const [Color(0xFF0EA5E9), Color(0xFF3ECFCF)],
                onTap: _scanFromCamera,
              ),
              const SizedBox(height: 14),
              ScanButton(
                label: 'Upload from Gallery',
                icon: Icons.photo_library_rounded,
                gradientColors: const [Color(0xFF374151), Color(0xFF1F2937)],
                onTap: _uploadFromGallery,
              ),
            ],

            // Processing Indicator
            if (_isProcessing) ...[
              const SizedBox(height: 32),
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(color: Color(0xFF0EA5E9)),
                    SizedBox(height: 16),
                    Text('Extracting bank details...',
                        style: TextStyle(color: Color(0xFF7A8099))),
                  ],
                ),
              ),
            ],

            // Error
            if (_errorMessage != null) ...[
              const SizedBox(height: 24),
              _buildError(_errorMessage!),
            ],

            // Results
            if (_bankDetails != null && !_isProcessing && _errorMessage == null)
              _buildResults(),

            // Raw OCR
            if (_rawText != null && !_isProcessing) ...[
              const SizedBox(height: 24),
              _buildRawText(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview() {
    if (_scannedImage == null) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: const Color(0xFF141929),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF1E2640)),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.account_balance_rounded,
                  size: 48, color: Color(0xFF2E3550)),
              SizedBox(height: 12),
              Text('No image scanned yet',
                  style: TextStyle(color: Color(0xFF7A8099))),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.file(
        _scannedImage!,
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildResults() {
    final d = _bankDetails!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        const Text(
          'Extracted Bank Details',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF141929),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF1E2640)),
          ),
          child: Column(
            children: [
              ResultField(
                label: 'Account Holder',
                value: d.accountHolderName,
                icon: Icons.person_rounded,
                placeholder: 'Not found',
              ),
              const Divider(color: Color(0xFF1E2640), height: 28),
              ResultField(
                label: 'Account Number',
                value: d.accountNumber,
                icon: Icons.numbers_rounded,
                placeholder: 'Not found',
              ),
              const Divider(color: Color(0xFF1E2640), height: 28),
              ResultField(
                label: 'IFSC Code',
                value: d.ifscCode,
                icon: Icons.code_rounded,
                placeholder: 'Not found',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2D1515),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF7F1D1D)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message,
                style: const TextStyle(color: Colors.redAccent, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _buildRawText() {
    return ExpansionTile(
      title: const Text('Raw OCR Output',
          style: TextStyle(color: Color(0xFF7A8099), fontSize: 13)),
      iconColor: const Color(0xFF7A8099),
      collapsedIconColor: const Color(0xFF7A8099),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0D1117),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            _rawText!,
            style: const TextStyle(
              color: Color(0xFF7A8099),
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }
}
