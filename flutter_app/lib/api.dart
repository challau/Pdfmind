import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

typedef Json = Map<String, dynamic>;
typedef Upload = ({String name, Uint8List bytes});

class RequestError implements Exception {
  final String message;
  final int status;
  const RequestError(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

class Api {
  final _client = http.Client();

  Future<dynamic> _send(http.BaseRequest request) async {
    request.headers['X-PDFMind'] = '1';
    try {
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      if (response.statusCode == 204) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        throw RequestError(
          data['error'] ?? 'Request failed.',
          response.statusCode,
        );
      }
      return data;
    } on RequestError {
      rethrow;
    } catch (_) {
      throw const RequestError(
        'Cannot reach PDFMind. Check your connection and try again.',
      );
    }
  }

  Future<dynamic> request(String path, {String method = 'GET', Json? body}) {
    final request = http.Request(method, Uri.base.resolve('/api/$path'));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _send(request);
  }

  Future<List<Json>> list(String path) async =>
      (await request(path) as List).cast<Json>();

  Future<Json> upload(Upload file) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.base.resolve('/api/documents/upload'),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        file.bytes,
        filename: file.name,
        contentType: MediaType('application', 'pdf'),
      ),
    );
    return await _send(request);
  }
}

Future<List<Upload>> choosePdfs() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf'],
  );
  if (files.length > 10) {
    throw const RequestError('Choose up to ten PDFs at a time.');
  }
  final List<Upload> uploads = [];
  for (final file in files) {
    final length = await file.length();
    if (!file.name.toLowerCase().endsWith('.pdf') ||
        length == null ||
        length < 5 ||
        length > 20 * 1024 * 1024) {
      throw const RequestError('Choose a PDF up to 20 MB.');
    }
    final bytes = await file.readAsBytes();
    if (String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const RequestError('This file does not look like a PDF.');
    }
    uploads.add((name: file.name, bytes: bytes));
  }
  return uploads;
}

Future<Upload> example() async {
  final data = await rootBundle.load('assets/Cedar.pdf');
  return (name: 'Cedar.pdf', bytes: data.buffer.asUint8List());
}

// Pending files stay in this tab until the user authenticates.
class Session {
  final api = Api();
  Json? user;
  List<Upload> pending = [];
  String draft = '';
  Future<void> restore() async {
    try {
      user = await api.request('auth/me');
    } on RequestError catch (e) {
      if (e.status != 401) rethrow;
      user = null;
    }
  }

  void clear() {
    pending = [];
    draft = '';
    user = null;
  }
}
