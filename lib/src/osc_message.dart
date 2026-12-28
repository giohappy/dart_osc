/// OSC message implementation
library;

import 'dart:typed_data';

import 'package:dart_osc/src/osc_address_pattern.dart';
import 'package:dart_osc/src/osc_argument.dart';
import 'package:dart_osc/src/osc_decoder.dart';
import 'package:dart_osc/src/osc_encoder.dart';
import 'package:dart_osc/src/osc_exceptions.dart';
import 'package:dart_osc/src/osc_packet.dart';
import 'package:dart_osc/src/osc_time_tag.dart';
import 'package:dart_osc/src/osc_type_tag_string.dart';

/// Represents an OSC Message as defined in the OSC specification.
///
/// An OSC message consists of:
/// 1. An OSC Address Pattern
/// 2. An OSC Type Tag String
/// 3. Zero or more OSC Arguments
class OscMessage extends OscPacket {
  /// Creates an OSC Message with the given address pattern and arguments
  OscMessage(final String addressPattern, this.arguments)
      : addressPattern = OscAddressPattern(addressPattern) {
    typeTagString = OscTypeTagString(arguments);
  }

  /// Creates an OSC Message from components
  OscMessage.fromComponents(
    this.addressPattern,
    this.arguments,
    this.typeTagString,
  );
  final OscAddressPattern addressPattern;
  final List<OscArgument> arguments;
  late final OscTypeTagString typeTagString;

  @override
  bool get isMessage => true;

  @override
  bool get isBundle => false;

  /// Encodes this message to its binary representation
  @override
  List<int> encode() {
    final encoder = OscEncoder();
    final bytes = <int>[];

    // Encode address pattern
    bytes.addAll(encoder.encodeString(addressPattern.toString()));

    // Encode type tag string
    bytes.addAll(encoder.encodeString(typeTagString.toString()));

    // Encode arguments
    for (final argument in arguments) {
      bytes.addAll(_encodeArgument(encoder, argument));
    }

    // Validate packet size is multiple of 4
    OscPacket.validatePacketSize(bytes);
    return bytes;
  }

  /// Encodes a single argument based on its type
  List<int> _encodeArgument(
    final OscEncoder encoder,
    final OscArgument argument,
  ) {
    switch (argument.typeTag) {
      case 'i':
        return encoder.encodeInt32(argument.value as int);
      case 'f':
        return encoder.encodeFloat32(argument.value as double);
      case 's':
        return encoder.encodeString(argument.value as String, allowUtf8: true);
      case 'b':
        return encoder.encodeBlob(argument.value as Uint8List);
      case 'h':
        return encoder.encodeInt64(argument.value as int);
      case 't':
        return encoder.encodeTimeTag(argument.value as OscTimeTag);
      case 'd':
        return encoder.encodeDouble64(argument.value as double);
      case 'S':
        return encoder.encodeString(argument.value as String, allowUtf8: true);
      case 'c':
        return encoder.encodeChar(argument.value as String);
      case 'r':
        return encoder.encodeColor(argument.value as int);
      case 'm':
        final midi = argument.value as List<int>;
        return encoder.encodeMidi(midi[0], midi[1], midi[2], midi[3]);
      case 'T':
        return encoder.encodeTrue();
      case 'F':
        return encoder.encodeFalse();
      case 'N':
        return encoder.encodeNil();
      case 'I':
        return encoder.encodeInfinitum();
      case '[':
        return <int>[
          for (final element in argument.value as List<OscArgument>)
            ..._encodeArgument(encoder, element),
        ];
      default:
        throw OscEncodingException(
          'Unknown argument type: ${argument.typeTag}',
        );
    }
  }

  /// Decodes an OSC Message from binary data
  static OscMessage decode(final Uint8List bytes) {
    final decoder = OscDecoder();
    var offset = 0;

    // Decode address pattern
    final addressResult = decoder.decodeString(
      bytes,
      offset,
    );
    final addressPattern = OscAddressPattern(
      addressResult.value,
    );
    offset += addressResult.bytesRead;

    // Decode type tag string (may be missing in legacy implementations)
    OscTypeTagString? typeTagString;
    var arguments = <OscArgument>[];

    // A type tag string always starts with a comma. Without one there is no
    // way to know the argument types, so any remaining data is ignored.
    if (offset < bytes.length && bytes[offset] == 0x2c) {
      final typeTagResult = decoder.decodeString(
        bytes,
        offset,
      );
      typeTagString = OscTypeTagString.parse(typeTagResult.value);
      offset += typeTagResult.bytesRead;

      // Decode arguments based on type tags
      arguments = _decodeArguments(decoder, bytes, offset, typeTagString);
    }

    typeTagString ??= OscTypeTagString.empty();

    return OscMessage.fromComponents(addressPattern, arguments, typeTagString);
  }

  /// Decodes arguments based on type tag string
  static List<OscArgument> _decodeArguments(
    final OscDecoder decoder,
    final Uint8List bytes,
    final int startOffset,
    final OscTypeTagString typeTagString,
  ) {
    var arguments = <OscArgument>[];
    var offset = startOffset;

    // Argument lists that are interrupted by an array that is still open
    final enclosing = <List<OscArgument>>[];

    for (final typeTag in typeTagString.tags) {
      if (typeTag == '[') {
        enclosing.add(arguments);
        arguments = <OscArgument>[];
        continue;
      }
      if (typeTag == ']') {
        if (enclosing.isEmpty) {
          throw OscDecodingException(
            'Array end without start in type tag string: $typeTagString',
          );
        }
        final array = OscArgument.array(arguments);
        arguments = enclosing.removeLast()..add(array);
        continue;
      }

      final argument = _decodeArgument(
        decoder,
        bytes,
        offset,
        typeTag,
      );
      arguments.add(argument.argument);
      offset += argument.bytesRead;
    }

    if (enclosing.isNotEmpty) {
      throw OscDecodingException(
        'Array start without end in type tag string: $typeTagString',
      );
    }

    return arguments;
  }

  /// Decodes a single argument based on its type tag
  static ({OscArgument argument, int bytesRead}) _decodeArgument(
    final OscDecoder decoder,
    final Uint8List bytes,
    final int offset,
    final String typeTag,
  ) {
    switch (typeTag) {
      case 'i':
        final result = decoder.decodeInt32(bytes, offset);
        return (
          argument: OscArgument.int32(result.value),
          bytesRead: result.bytesRead,
        );
      case 'f':
        final result = decoder.decodeFloat32(
          bytes,
          offset,
        );
        return (
          argument: OscArgument.float32(result.value),
          bytesRead: result.bytesRead,
        );
      case 's':
        final result = decoder.decodeString(bytes, offset, allowUtf8: true);
        return (
          argument: OscArgument.string(result.value),
          bytesRead: result.bytesRead,
        );
      case 'b':
        final result = decoder.decodeBlob(
          bytes,
          offset,
        );
        return (
          argument: OscArgument.blob(result.value),
          bytesRead: result.bytesRead,
        );
      case 'h':
        final result = decoder.decodeInt64(bytes, offset);
        return (
          argument: OscArgument.int64(result.value),
          bytesRead: result.bytesRead,
        );
      case 't':
        final result = decoder.decodeTimeTag(
          bytes,
          offset,
        );
        return (
          argument: OscArgument.timetag(result.value),
          bytesRead: result.bytesRead,
        );
      case 'd':
        final result = decoder.decodeDouble64(
          bytes,
          offset,
        );
        return (
          argument: OscArgument.double64(result.value),
          bytesRead: result.bytesRead,
        );
      case 'S':
        final result = decoder.decodeString(bytes, offset, allowUtf8: true);
        return (
          argument: OscArgument.symbol(result.value),
          bytesRead: result.bytesRead,
        );
      case 'c':
        final result = decoder.decodeChar(bytes, offset);
        return (
          argument: OscArgument.char(result.value),
          bytesRead: result.bytesRead,
        );
      case 'r':
        final result = decoder.decodeColor(bytes, offset);
        return (
          argument: OscArgument.color(result.value),
          bytesRead: result.bytesRead,
        );
      case 'm':
        final result = decoder.decodeMidi(
          bytes,
          offset,
        );
        final midi = result.value;
        return (
          argument: OscArgument.midi(midi[0], midi[1], midi[2], midi[3]),
          bytesRead: result.bytesRead,
        );
      case 'T':
        final result = decoder.decodeTrue(bytes, offset);
        return (argument: OscArgument.true_(), bytesRead: result.bytesRead);
      case 'F':
        final result = decoder.decodeFalse(bytes, offset);
        return (argument: OscArgument.false_(), bytesRead: result.bytesRead);
      case 'N':
        final result = decoder.decodeNil(bytes, offset);
        return (argument: OscArgument.nil(), bytesRead: result.bytesRead);
      case 'I':
        final result = decoder.decodeInfinitum(
          bytes,
          offset,
        );
        return (argument: OscArgument.infinitum(), bytesRead: result.bytesRead);
      default:
        throw OscDecodingException('Unknown type tag: $typeTag');
    }
  }

  @override
  bool operator ==(final Object other) {
    if (other is! OscMessage) return false;

    if (addressPattern != other.addressPattern) return false;
    if (arguments.length != other.arguments.length) return false;

    for (var i = 0; i < arguments.length; i++) {
      if (arguments[i] != other.arguments[i]) return false;
    }

    return true;
  }

  @override
  int get hashCode => Object.hash(addressPattern, Object.hashAll(arguments));

  @override
  String toString() {
    final argStrings = arguments.map((final arg) => arg.toString()).join(', ');
    return 'OscMessage($addressPattern, [$argStrings])';
  }
}
