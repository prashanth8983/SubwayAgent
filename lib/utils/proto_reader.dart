import 'dart:convert';
import 'dart:typed_data';

/// Minimal protobuf binary decoder for GTFS-RT fields.
/// Only supports wire types used by GTFS-RT (varint, 64-bit, length-delimited, 32-bit).
class ProtoReader {
  final Uint8List _data;
  int _pos;
  final int _end;

  ProtoReader(Uint8List data, [int start = 0, int? end])
      : _data = data,
        _pos = start,
        _end = end ?? data.length;

  bool get hasMore => _pos < _end;

  /// Reads a base-128 varint (handles up to 64-bit values via Dart's native int).
  int readVarint() {
    int result = 0;
    int shift = 0;
    while (_pos < _end) {
      final b = _data[_pos++];
      result |= (b & 0x7F) << shift;
      shift += 7;
      if ((b & 0x80) == 0) return result;
    }
    return result;
  }

  /// Reads a length-delimited field as a UTF-8 string.
  String readString() {
    final len = readVarint();
    if (len == 0) return '';
    final end = _pos + len;
    final str = utf8.decode(_data.sublist(_pos, end.clamp(0, _end)), allowMalformed: true);
    _pos = end.clamp(0, _end);
    return str;
  }

  /// Reads a length-delimited field as a nested message reader.
  ProtoReader readEmbedded() {
    final len = readVarint();
    final start = _pos;
    final end = (_pos + len).clamp(0, _end);
    _pos = end;
    return ProtoReader(_data, start, end);
  }

  /// Skips a field given its wire type (called after reading the tag).
  void skip(int wireType) {
    switch (wireType) {
      case 0:
        readVarint();
      case 1:
        _pos = (_pos + 8).clamp(0, _end);
      case 2:
        final len = readVarint(); // readVarint() advances _pos first; must capture separately
        _pos = (_pos + len).clamp(0, _end);
      case 5:
        _pos = (_pos + 4).clamp(0, _end);
    }
  }

  /// Reads the next field tag. Returns null if at end of buffer.
  ({int field, int wire})? nextTag() {
    if (!hasMore) return null;
    final tag = readVarint();
    if (tag == 0) return null;
    return (field: tag >> 3, wire: tag & 0x7);
  }
}
