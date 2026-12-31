import 'dart:convert';
import 'dart:io';

bool get useCompressedTexts => Platform.isIOS;

String unpackText(List<int> bytes) =>
    gzip.decoder.fuse(utf8.decoder).convert(bytes);
