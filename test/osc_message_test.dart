import 'dart:typed_data';

import 'package:dart_osc/dart_osc.dart';
import 'package:test/test.dart';

void main() {
  group('OSC Messages', () {
    group('OSC Address Pattern', () {
      test('should accept valid address patterns starting with /', () {
        expect(() => OscAddressPattern('/test'), returnsNormally);
        expect(
          () => OscAddressPattern('/oscillator/4/frequency'),
          returnsNormally,
        );
        expect(() => OscAddressPattern('/a/b/c/d/e'), returnsNormally);
        expect(() => OscAddressPattern('/'), returnsNormally);
      });

      test('should reject address patterns not starting with /', () {
        expect(() => OscAddressPattern('test'), throwsArgumentError);
        expect(
          () => OscAddressPattern('oscillator/4/frequency'),
          throwsArgumentError,
        );
        expect(() => OscAddressPattern(''), throwsArgumentError);
      });

      test('should reject address patterns with forbidden characters', () {
        final forbiddenChars = <String>[' ', '#', ','];
        for (final char in forbiddenChars) {
          expect(
            () => OscAddressPattern('/test${char}path'),
            throwsArgumentError,
            reason: 'Should reject character: "$char"',
          );
        }
      });

      test('should parse address parts correctly', () {
        final pattern1 = OscAddressPattern('/a/b/cde');
        expect(pattern1.parts, equals(<String>['a', 'b', 'cde']));

        final pattern2 = OscAddressPattern(
          '/oscillator/4/frequency',
        );
        expect(
          pattern2.parts,
          equals(<String>['oscillator', '4', 'frequency']),
        );

        final pattern3 = OscAddressPattern('/');
        expect(pattern3.parts, equals(<OscAddressPattern>[]));
      });

      test('should get method name correctly', () {
        final pattern1 = OscAddressPattern('/a/b/cde');
        expect(pattern1.methodName, equals('cde'));

        final pattern2 = OscAddressPattern(
          '/oscillator/4/frequency',
        );
        expect(pattern2.methodName, equals('frequency'));

        final pattern3 = OscAddressPattern('/single');
        expect(pattern3.methodName, equals('single'));
      });
    });

    group('OSC Type Tag String', () {
      test('should generate correct type tag for no arguments', () {
        final typeTag = OscTypeTagString(<OscArgument>[]);
        expect(typeTag.toString(), equals(','));
      });

      test('should generate correct type tag for single float argument', () {
        final typeTag = OscTypeTagString(<OscArgument>[
          OscArgument.float32(440),
        ]);
        expect(typeTag.toString(), equals(',f'));
      });

      test('should generate correct type tag for mixed arguments', () {
        final args = <OscArgument>[
          OscArgument.int32(1000),
          OscArgument.int32(-1),
          OscArgument.string('hello'),
          OscArgument.float32(1.234),
          OscArgument.float32(5.678),
        ];
        final typeTag = OscTypeTagString(args);
        expect(typeTag.toString(), equals(',iisff'));
      });

      test('should generate correct type tag for blob arguments', () {
        final args = <OscArgument>[
          OscArgument.int32(42),
          OscArgument.blob(Uint8List.fromList(<int>[1, 2, 3])),
          OscArgument.blob(Uint8List.fromList(<int>[4, 5, 6])),
        ];
        final typeTag = OscTypeTagString(args);
        expect(typeTag.toString(), equals(',ibb'));
      });

      test('should support extended type tags', () {
        final args = <OscArgument>[
          OscArgument.int64(9223372036854775807),
          OscArgument.double64(3.14159265359),
          OscArgument.timetag(const OscTimeTag.immediate()),
          OscArgument.char('A'),
          OscArgument.true_(),
          OscArgument.false_(),
          OscArgument.nil(),
          OscArgument.infinitum(),
        ];
        final typeTag = OscTypeTagString(args);
        expect(typeTag.toString(), equals(',hdtcTFNI'));
      });

      test('should parse type tag string correctly', () {
        final typeTag = OscTypeTagString.parse(',iisfff');
        expect(typeTag.tags, equals(<String>['i', 'i', 's', 'f', 'f', 'f']));
        expect(typeTag.toString(), equals(',iisfff'));
      });

      test('should reject type tag string not starting with comma', () {
        expect(
          () => OscTypeTagString.parse('iisfff'),
          throwsA(isA<OscFormatException>()),
        );
        expect(
          () => OscTypeTagString.parse(''),
          throwsA(isA<OscFormatException>()),
        );
      });
    });

    group('OSC Arguments', () {
      test('should create int32 argument', () {
        final arg = OscArgument.int32(1000);
        expect(arg.typeTag, equals('i'));
        expect(arg.value, equals(1000));
      });

      test('should create float32 argument', () {
        final arg = OscArgument.float32(440);
        expect(arg.typeTag, equals('f'));
        expect(arg.value, equals(440.0));
      });

      test('should create string argument', () {
        final arg = OscArgument.string('hello');
        expect(arg.typeTag, equals('s'));
        expect(arg.value, equals('hello'));
      });

      test('should create blob argument', () {
        final data = Uint8List.fromList(<int>[1, 2, 3]);
        final arg = OscArgument.blob(data);
        expect(arg.typeTag, equals('b'));
        expect(arg.value, equals(data));
      });

      test('should create blob argument from int list', () {
        final data = Uint8List.fromList(<int>[1, 2, 3]);
        final arg = OscArgument.blobInt(<int>[1, 2, 3]);
        expect(arg.typeTag, equals('b'));
        expect(arg.value, equals(data));
      });

      test('should create blob argument from double list', () {
        final data = <double>[1.2, 3.4, 4.5];
        final byteData = ByteData(data.length * 8);
        for (var i = 0; i < data.length; i++) {
          byteData.setFloat64(i * 8, data[i]);
        }
        final arg = OscArgument.blobDouble(data);
        expect(arg.typeTag, equals('b'));
        expect(arg.value, equals(byteData.buffer.asUint8List()));
      });

      test('should create extended type arguments', () {
        expect(OscArgument.int64(123).typeTag, equals('h'));
        expect(OscArgument.double64(3.14).typeTag, equals('d'));
        expect(
          OscArgument.timetag(const OscTimeTag.immediate()).typeTag,
          equals('t'),
        );
        expect(OscArgument.char('A').typeTag, equals('c'));
        expect(OscArgument.true_().typeTag, equals('T'));
        expect(OscArgument.false_().typeTag, equals('F'));
        expect(OscArgument.nil().typeTag, equals('N'));
        expect(OscArgument.infinitum().typeTag, equals('I'));
      });

      test('should reject invalid string argument', () {
        expect(
          () => OscArgument.string('hel\x00lo'),
          throwsA(isA<OscArgumentException>()),
        );
        expect(
          () => OscArgument.symbol('hel\x00lo'),
          throwsA(isA<OscArgumentException>()),
        );
      });

      test('should accept non-ASCII string and symbol arguments', () {
        expect(OscArgument.string('héllo').value, equals('héllo'));
        expect(OscArgument.symbol('héllo').value, equals('héllo'));
      });

      test('should reject invalid char argument', () {
        expect(
          () => OscArgument.char('AB'),
          throwsA(isA<OscArgumentException>()),
        );
        expect(
          () => OscArgument.char(''),
          throwsA(isA<OscArgumentException>()),
        );
        expect(
          () => OscArgument.char('é'),
          throwsA(isA<OscArgumentException>()),
        );
      });

      test('should have equal hash codes for equal arguments', () {
        final blob1 = OscArgument.blob(Uint8List.fromList(<int>[1, 2, 3]));
        final blob2 = OscArgument.blob(Uint8List.fromList(<int>[1, 2, 3]));
        expect(blob1, equals(blob2));
        expect(blob1.hashCode, equals(blob2.hashCode));

        final midi1 = OscArgument.midi(0, 0x90, 60, 127);
        final midi2 = OscArgument.midi(0, 0x90, 60, 127);
        expect(midi1, equals(midi2));
        expect(midi1.hashCode, equals(midi2.hashCode));

        final messages = <OscMessage>{
          OscMessage('/a', <OscArgument>[blob1, midi1]),
          OscMessage('/a', <OscArgument>[blob2, midi2]),
        };
        expect(messages.length, equals(1));
      });
    });

    group('OSC Message', () {
      final arrayBytes = <int>[
        0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
        0x2c, 0x73, 0x5b, 0x66, // ",s[f"
        0x66, 0x5d, 0x00, 0x00, // "f]\0\0"
        0x78, 0x00, 0x00, 0x00, // "x\0\0\0"
        0x3f, 0x80, 0x00, 0x00, // 1.0
        0x40, 0x00, 0x00, 0x00, // 2.0
      ];

      test('should create simple message with no arguments', () {
        final message = OscMessage('/test', <OscArgument>[]);
        expect(message.addressPattern.toString(), equals('/test'));
        expect(message.arguments.length, equals(0));
        expect(message.typeTagString.toString(), equals(','));
      });

      test('should create message with single float argument', () {
        final message = OscMessage(
          '/oscillator/4/frequency',
          <OscArgument>[OscArgument.float32(440)],
        );
        expect(
          message.addressPattern.toString(),
          equals('/oscillator/4/frequency'),
        );
        expect(message.arguments.length, equals(1));
        expect(message.arguments[0].value, equals(440.0));
        expect(message.typeTagString.toString(), equals(',f'));
      });

      test('should create message with multiple arguments', () {
        final args = <OscArgument>[
          OscArgument.int32(1000),
          OscArgument.int32(-1),
          OscArgument.string('hello'),
          OscArgument.float32(1.234),
          OscArgument.float32(5.678),
        ];
        final message = OscMessage('/foo', args);
        expect(message.addressPattern.toString(), equals('/foo'));
        expect(message.arguments.length, equals(5));
        expect(message.typeTagString.toString(), equals(',iisff'));
      });

      test('should encode message correctly - example from spec', () {
        final message = OscMessage(
          '/oscillator/4/frequency',
          <OscArgument>[OscArgument.float32(440)],
        );
        final encoded = message.encode();

        // Expected bytes from the specification
        final expected = <int>[
          0x2f, 0x6f, 0x73, 0x63, // "/osc"
          0x69, 0x6c, 0x6c, 0x61, // "illa"
          0x74, 0x6f, 0x72, 0x2f, // "tor/"
          0x34, 0x2f, 0x66, 0x72, // "4/fr"
          0x65, 0x71, 0x75, 0x65, // "eque"
          0x6e, 0x63, 0x79, 0x00, // "ncy\0"
          0x2c, 0x66, 0x00, 0x00, // ",f\0\0"
          0x43, 0xdc, 0x00, 0x00, // 440.0 as float32
        ];

        expect(encoded, equals(expected));
      });

      test(
        'should encode message with multiple arguments - example from spec',
        () {
          final args = <OscArgument>[
            OscArgument.int32(1000),
            OscArgument.int32(-1),
            OscArgument.string('hello'),
            OscArgument.float32(1.234),
            OscArgument.float32(5.678),
          ];
          final message = OscMessage('/foo', args);
          final encoded = message.encode();

          // Expected bytes from the specification (40 bytes total)
          final expected = <int>[
            0x2f, 0x66, 0x6f, 0x6f, // "/foo"
            0x00, 0x00, 0x00, 0x00, // padding
            0x2c, 0x69, 0x69, 0x73, // ",iis"
            0x66, 0x66, 0x00, 0x00, // "ff\0\0"
            0x00, 0x00, 0x03, 0xe8, // 1000
            0xff, 0xff, 0xff, 0xff, // -1
            0x68, 0x65, 0x6c, 0x6c, // "hell"
            0x6f, 0x00, 0x00, 0x00, // "o\0\0\0"
            0x3f, 0x9d, 0xf3, 0xb6, // 1.234
            0x40, 0xb5, 0xb2, 0x2d, // 5.678
          ];

          expect(encoded, equals(expected));
          expect(encoded.length, equals(40));
        },
      );

      test('should encode string arguments as UTF-8', () {
        final message = OscMessage('/a', <OscArgument>[
          OscArgument.string('é'),
          OscArgument.symbol('日本'),
          OscArgument.string('🎹'),
        ]);

        expect(
          message.encode(),
          equals(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0x2c, 0x73, 0x53, 0x73, // ",sSs"
            0x00, 0x00, 0x00, 0x00, // "\0\0\0\0"
            0xc3, 0xa9, 0x00, 0x00, // "é\0\0" (2 bytes)
            0xe6, 0x97, 0xa5, 0xe6, // "日本\0\0" (3 bytes each)
            0x9c, 0xac, 0x00, 0x00,
            0xf0, 0x9f, 0x8e, 0xb9, // "🎹\0\0\0\0" (4 bytes)
            0x00, 0x00, 0x00, 0x00,
          ]),
        );
      });

      test('should decode string arguments as UTF-8', () {
        final message = OscMessage.decode(
          Uint8List.fromList(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0x2c, 0x73, 0x53, 0x69, // ",sSi"
            0x00, 0x00, 0x00, 0x00, // "\0\0\0\0"
            0x63, 0x61, 0x66, 0xc3, // "café\0\0\0"
            0xa9, 0x00, 0x00, 0x00,
            0xe6, 0x97, 0xa5, 0x00, // "日\0"
            0x00, 0x00, 0x00, 0x2a, // 42
          ]),
        );

        expect(
          message.arguments.map((arg) => arg.value),
          equals(<Object>['café', '日', 42]),
        );
      });

      test('should replace malformed UTF-8 in string arguments', () {
        final message = OscMessage.decode(
          Uint8List.fromList(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0x2c, 0x73, 0x69, 0x00, // ",si\0"
            0x63, 0x61, 0x66, 0xe9, // "café\0\0\0\0" in Latin-1
            0x00, 0x00, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x2a, // 42
          ]),
        );

        expect(
          message.arguments.map((arg) => arg.value),
          equals(<Object>['caf\uFFFD', 42]),
        );
      });

      test('should reject non-ASCII addresses', () {
        expect(
          () => OscMessage('/é', <OscArgument>[]),
          throwsArgumentError,
        );
        expect(
          () => OscMessage.decode(
            Uint8List.fromList(<int>[
              0x2f, 0xc3, 0xa9, 0x00, // "/é\0"
              0x2c, 0x00, 0x00, 0x00, // ",\0\0\0"
            ]),
          ),
          throwsA(isA<OscDecodingException>()),
        );
      });

      test('should decode message correctly', () {
        final bytes = Uint8List.fromList(<int>[
          0x2f, 0x6f, 0x73, 0x63, // "/osc"
          0x69, 0x6c, 0x6c, 0x61, // "illa"
          0x74, 0x6f, 0x72, 0x2f, // "tor/"
          0x34, 0x2f, 0x66, 0x72, // "4/fr"
          0x65, 0x71, 0x75, 0x65, // "eque"
          0x6e, 0x63, 0x79, 0x00, // "ncy\0"
          0x2c, 0x66, 0x00, 0x00, // ",f\0\0"
          0x43, 0xdc, 0x00, 0x00, // 440.0 as float32
        ]);

        final message = OscMessage.decode(bytes);
        expect(
          message.addressPattern.toString(),
          equals('/oscillator/4/frequency'),
        );
        expect(message.arguments.length, equals(1));
        expect(message.arguments[0].value, closeTo(440.0, 0.001));
        expect(message.typeTagString.toString(), equals(',f'));
      });

      test('should round-trip encode and decode messages', () {
        final testMessages = <OscMessage>[
          OscMessage('/test', <OscArgument>[]),
          OscMessage('/oscillator/4/frequency', <OscArgument>[
            OscArgument.float32(440),
          ]),
          OscMessage('/foo', <OscArgument>[
            OscArgument.int32(1000),
            OscArgument.int32(-1),
            OscArgument.string('hello'),
            OscArgument.float32(1.234),
            OscArgument.float32(5.678),
          ]),
          OscMessage('/mixed', <OscArgument>[
            OscArgument.string('test'),
            OscArgument.blob(Uint8List.fromList(<int>[1, 2, 3, 4])),
            OscArgument.int32(42),
          ]),
        ];

        for (final message in testMessages) {
          final encoded = message.encode();
          final decoded = OscMessage.decode(
            Uint8List.fromList(encoded),
          );

          expect(
            decoded.addressPattern.toString(),
            equals(message.addressPattern.toString()),
          );
          expect(decoded.arguments.length, equals(message.arguments.length));
          expect(
            decoded.typeTagString.toString(),
            equals(message.typeTagString.toString()),
          );

          for (var i = 0; i < message.arguments.length; i++) {
            final original = message.arguments[i];
            final roundTrip = decoded.arguments[i];
            expect(roundTrip.typeTag, equals(original.typeTag));

            if (original.typeTag == 'f') {
              expect(roundTrip.value, closeTo(original.value as num, 0.001));
            } else {
              expect(roundTrip.value, equals(original.value));
            }
          }
        }
      });

      test(
        'should handle message without type tag string (legacy support)',
        () {
          // Create a message bytes without type tag string
          final bytes = Uint8List.fromList(<int>[
            0x2f, 0x74, 0x65, 0x73, // "/tes"
            0x74, 0x00, 0x00, 0x00, // "t\0\0\0"
            0x43, 0xdc, 0x00, 0x00, // 440.0 as float32 (but no type tag)
          ]);

          // Should be robust and handle missing type tag
          expect(() => OscMessage.decode(bytes), returnsNormally);
        },
      );

      test('should decode trailing arguments without data', () {
        final onlyTrue = OscMessage.decode(
          Uint8List.fromList(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0x2c, 0x54, 0x00, 0x00, // ",T\0\0"
          ]),
        );
        expect(onlyTrue.typeTagString.toString(), equals(',T'));
        expect(onlyTrue.arguments, equals(<OscArgument>[OscArgument.true_()]));

        final intThenAll = OscMessage.decode(
          Uint8List.fromList(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0x2c, 0x69, 0x54, 0x46, // ",iTF"
            0x4e, 0x49, 0x00, 0x00, // "NI\0\0"
            0x00, 0x00, 0x00, 0x2a, // 42
          ]),
        );
        expect(
          intThenAll.arguments,
          equals(<OscArgument>[
            OscArgument.int32(42),
            OscArgument.true_(),
            OscArgument.false_(),
            OscArgument.nil(),
            OscArgument.infinitum(),
          ]),
        );
      });

      test('should throw when argument data is truncated', () {
        final missing = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x69, 0x00, 0x00, // ",i\0\0" (but no int32)
        ]);
        expect(
          () => OscMessage.decode(missing),
          throwsA(isA<OscDecodingException>()),
        );

        final secondMissing = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x69, 0x73, 0x00, // ",is\0" (but no string)
          0x00, 0x00, 0x00, 0x2a, // 42
        ]);
        expect(
          () => OscMessage.decode(secondMissing),
          throwsA(isA<OscDecodingException>()),
        );
      });

      test('should throw on unknown type tag', () {
        final bytes = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x78, 0x00, 0x00, // ",x\0\0"
          0x00, 0x00, 0x00, 0x2a,
        ]);
        expect(
          () => OscMessage.decode(bytes),
          throwsA(isA<OscDecodingException>()),
        );
      });

      test('should throw on unterminated type tag string', () {
        final bytes = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x69, 0x69, 0x69, // ",iii" (no null terminator)
        ]);
        expect(
          () => OscMessage.decode(bytes),
          throwsA(isA<OscDecodingException>()),
        );
      });

      test('should decode message that ends after the address', () {
        final message = OscMessage.decode(
          Uint8List.fromList(<int>[0x2f, 0x61, 0x00, 0x00]), // "/a\0\0"
        );
        expect(message.addressPattern.toString(), equals('/a'));
        expect(message.arguments, isEmpty);
      });

      test('should ignore non-ASCII data when type tag string is missing', () {
        final message = OscMessage.decode(
          Uint8List.fromList(<int>[
            0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
            0xbf, 0x9d, 0xf3, 0xb6, // -1.234 as float32 (but no type tag)
          ]),
        );
        expect(message.addressPattern.toString(), equals('/a'));
        expect(message.arguments, isEmpty);
      });

      test('should encode array arguments', () {
        final message = OscMessage('/a', <OscArgument>[
          OscArgument.string('x'),
          OscArgument.array(<OscArgument>[
            OscArgument.float32(1),
            OscArgument.float32(2),
          ]),
        ]);

        expect(message.typeTagString.toString(), equals(',s[ff]'));
        expect(message.encode(), equals(arrayBytes));
      });

      test('should decode array arguments', () {
        final message = OscMessage.decode(Uint8List.fromList(arrayBytes));

        expect(message.typeTagString.toString(), equals(',s[ff]'));
        expect(message.arguments.length, equals(2));
        expect(message.arguments[0].value, equals('x'));

        final array = message.arguments[1];
        expect(array.typeTag, equals('['));
        expect(array.hasData, isTrue);
        expect(
          (array.value as List<OscArgument>).map((arg) => arg.value),
          equals(<double>[1, 2]),
        );
        expect(message.encode(), equals(arrayBytes));
      });

      test('should decode nested and empty arrays', () {
        final bytes = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x5b, 0x69, 0x5b, // ",[i["
          0x69, 0x54, 0x5d, 0x5d, // "iT]]"
          0x69, 0x5b, 0x5d, 0x00, // "i[]\0"
          0x00, 0x00, 0x00, 0x01, // 1
          0x00, 0x00, 0x00, 0x02, // 2
          0x00, 0x00, 0x00, 0x03, // 3
        ]);
        final message = OscMessage.decode(bytes);

        expect(
          message.arguments,
          equals(<OscArgument>[
            OscArgument.array(<OscArgument>[
              OscArgument.int32(1),
              OscArgument.array(<OscArgument>[
                OscArgument.int32(2),
                OscArgument.true_(),
              ]),
            ]),
            OscArgument.int32(3),
            OscArgument.array(<OscArgument>[]),
          ]),
        );
        expect(message.arguments.last.hasData, isFalse);
        expect(message.encode(), equals(bytes));
      });

      test('should throw on unbalanced array brackets', () {
        final unclosed = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x5b, 0x69, 0x00, // ",[i\0"
          0x00, 0x00, 0x00, 0x01, // 1
        ]);
        expect(
          () => OscMessage.decode(unclosed),
          throwsA(isA<OscDecodingException>()),
        );

        final unopened = Uint8List.fromList(<int>[
          0x2f, 0x61, 0x00, 0x00, // "/a\0\0"
          0x2c, 0x69, 0x5d, 0x00, // ",i]\0"
          0x00, 0x00, 0x00, 0x01, // 1
        ]);
        expect(
          () => OscMessage.decode(unopened),
          throwsA(isA<OscDecodingException>()),
        );
      });

      test('should compare array arguments by value', () {
        OscArgument array(double last) => OscArgument.array(<OscArgument>[
              OscArgument.float32(1),
              OscArgument.float32(last),
            ]);

        expect(array(2), equals(array(2)));
        expect(array(2).hashCode, equals(array(2).hashCode));
        expect(array(2), isNot(equals(array(3))));
        expect(
          array(2),
          isNot(
            equals(OscArgument.array(<OscArgument>[OscArgument.float32(1)])),
          ),
        );
      });

      test('should validate message size is multiple of 4', () {
        final message = OscMessage('/test', <OscArgument>[
          OscArgument.float32(440),
        ]);
        final encoded = message.encode();
        expect(encoded.length % 4, equals(0));
      });
    });
  });
}
