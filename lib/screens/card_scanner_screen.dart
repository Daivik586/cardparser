import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/card_details.dart';
import '../parsers/card_parser.dart';
import '../parsers/ocr_service.dart';
import '../widgets/result_field.dart';
import '../widgets/scan_button.dart';

class CardScannerScreen extends StatefulWidget {
  const CardScannerScreen({super.key});

  @override
  State<CardScannerScreen> createState() => _CardScannerScreenState();
}

class _CardScannerScreenState extends State<CardScannerScreen> {
  File? _scannedImage;
  CardDetails? _cardDetails;
  String? _rawText;
  bool _isProcessing = false;
  String? _errorMessage;

  // ─── Image Capture ────────────────────────────────────────────────────────

  Future<void> _scanFromCamera() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 100,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (image != null) await _processImage(File(image.path));
  }

  Future<void> _scanFromGallery() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) await _processImage(File(image.path));
  }

  // ─── OCR + Parsing ────────────────────────────────────────────────────────

  Future<void> _processImage(File image) async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _cardDetails = null;
      _rawText = null;
      _scannedImage = image;
    });

    try {
      final rawText = await OcrService.recognizeTextFromFile(image);
      final details = CardParser.parseCard(rawText);

      setState(() {
        _rawText = rawText;
        _cardDetails = details;
        _isProcessing = false;
        if (!details.hasData) {
          _errorMessage =
              'No card data found. Please:\n• Hold camera steady\n• Ensure good lighting\n• Keep card flat (not tilted)';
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
      _cardDetails = null;
      _rawText = null;
      _errorMessage = null;
    });
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0E1A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0A0E1A),
          foregroundColor: Colors.white,
          title: const Text('Card Scanner', style: TextStyle(fontWeight: FontWeight.w600)),
          elevation: 0,
          actions: [
            if (_scannedImage != null)
              TextButton(
                onPressed: _reset,
                child: const Text('Reset', style: TextStyle(color: Color(0xFF6C63FF))),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tip banner
              _buildTipBanner(),
              const SizedBox(height: 16),

              // Image Preview
              _buildImagePreview(),
              const SizedBox(height: 24),

              // Scan Buttons
              if (_scannedImage == null) ...[
                ScanButton(
                  label: 'Scan with Camera',
                  icon: Icons.camera_alt_rounded,
                  gradientColors: const [Color(0xFF6C63FF), Color(0xFF8B5CF6)],
                  onTap: _scanFromCamera,
                ),
                const SizedBox(height: 14),
                ScanButton(
                  label: 'Upload from Gallery',
                  icon: Icons.photo_library_rounded,
                  gradientColors: const [Color(0xFF374151), Color(0xFF1F2937)],
                  onTap: _scanFromGallery,
                ),
              ],

              // Processing Indicator
              if (_isProcessing) ...[
                const SizedBox(height: 32),
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: Color(0xFF6C63FF)),
                      SizedBox(height: 16),
                      Text('Extracting card details...', style: TextStyle(color: Color(0xFF7A8099))),
                    ],
                  ),
                ),
              ],

              // Error
              if (_errorMessage != null) ...[
                const SizedBox(height: 24),
                _buildError(_errorMessage!),
                const SizedBox(height: 16),
                // Show retry buttons after error
                ScanButton(
                  label: 'Scan Again',
                  icon: Icons.camera_alt_rounded,
                  gradientColors: const [Color(0xFF6C63FF), Color(0xFF8B5CF6)],
                  onTap: _scanFromCamera,
                ),
                const SizedBox(height: 10),
                ScanButton(
                  label: 'Upload from Gallery',
                  icon: Icons.photo_library_rounded,
                  gradientColors: const [Color(0xFF374151), Color(0xFF1F2937)],
                  onTap: _scanFromGallery,
                ),
              ],

              // Results
              if (_cardDetails != null && !_isProcessing && _errorMessage == null) _buildResults(),

              // Raw OCR (debug)
              if (_rawText != null && !_isProcessing) ...[const SizedBox(height: 24), _buildRawText()],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1F35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6C63FF).withOpacity(0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.lightbulb_outline, color: Color(0xFF6C63FF), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tip: Hold phone directly above card. Avoid tilting. Use good lighting.',
              style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, height: 1.4),
            ),
          ),
        ],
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
              Icon(Icons.credit_card_rounded, size: 48, color: Color(0xFF2E3550)),
              SizedBox(height: 12),
              Text('No image scanned yet', style: TextStyle(color: Color(0xFF7A8099))),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.file(_scannedImage!, height: 220, width: double.infinity, fit: BoxFit.cover),
    );
  }

  Widget _buildResults() {
    final d = _cardDetails!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            const Text(
              'Extracted Details',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            // Network badge
            if (d.network.isNotEmpty && d.network != 'Unknown')
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _networkColor(d.network).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _networkColor(d.network).withOpacity(0.5)),
                ),
                child: Text(
                  d.network,
                  style: TextStyle(color: _networkColor(d.network), fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        // Luhn validity row
        Row(
          children: [
            Icon(
              d.isValid ? Icons.verified_rounded : Icons.info_outline_rounded,
              color: d.isValid ? Colors.greenAccent : Colors.orangeAccent,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              d.isValid ? 'Luhn check passed ✓' : 'Luhn check failed — OCR may have misread a digit',
              style: TextStyle(color: d.isValid ? Colors.greenAccent : Colors.orangeAccent, fontSize: 12),
            ),
          ],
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
                label: 'Card Number',
                value: d.maskedCardNumber,
                icon: Icons.credit_card_rounded,
                placeholder: 'Not detected',
              ),
              const Divider(color: Color(0xFF1E2640), height: 28),
              ResultField(
                label: 'Expiry Date',
                value: d.expiryDate,
                icon: Icons.date_range_rounded,
                placeholder: 'Not detected',
              ),
              const Divider(color: Color(0xFF1E2640), height: 28),
              ResultField(
                label: 'Cardholder Name',
                value: d.cardHolderName,
                icon: Icons.person_rounded,
                placeholder: 'Not detected',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _networkColor(String network) {
    switch (network) {
      case 'Visa':
        return const Color(0xFF1A73E8);
      case 'Mastercard':
        return const Color(0xFFEB5757);
      case 'RuPay':
        return const Color(0xFF16A34A);
      case 'Amex':
        return const Color(0xFF0EA5E9);
      default:
        return const Color(0xFF7A8099);
    }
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: const TextStyle(color: Colors.redAccent, fontSize: 14, height: 1.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildRawText() {
    return ExpansionTile(
      title: const Text('Raw OCR Output (debug)', style: TextStyle(color: Color(0xFF7A8099), fontSize: 13)),
      iconColor: const Color(0xFF7A8099),
      collapsedIconColor: const Color(0xFF7A8099),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFF0D1117), borderRadius: BorderRadius.circular(10)),
          child: SelectableText(
            _rawText!,
            style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, fontFamily: 'monospace', height: 1.6),
          ),
        ),
      ],
    );
  }
}
